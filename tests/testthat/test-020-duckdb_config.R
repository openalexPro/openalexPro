# DuckDB connection configuration and per-file conversion failure handling.
#
# The failure-handling tests are the important ones: until 0.12.0 a JSON file
# that failed to convert was only message()d when `verbose`, and the run still
# reported success -- so the page was silently missing from the corpus and
# every downstream count was quietly wrong.

# -- memory budget (the shared helpers are tested in openalexEcosystemCore) --

test_that(".pro_fmt_bytes returns NULL rather than guessing", {
  # NULL means "emit no SET", so an undetectable RAM size degrades to DuckDB's
  # own default instead of to an arbitrary number.
  expect_null(.pro_fmt_bytes(NULL))
  expect_null(.pro_fmt_bytes(NA_real_))
  expect_null(.pro_fmt_bytes(0))
  expect_null(.pro_fmt_bytes(-1))
  expect_match(.pro_fmt_bytes(2 * 1024^3), "^2048MB$")
})

test_that(".pro_worker_memory divides the budget between workers", {
  skip_if(is.na(eco_total_ram_bytes()), "could not determine RAM")
  one <- eco_parse_bytes(.pro_worker_memory(1L))
  four <- eco_parse_bytes(.pro_worker_memory(4L))

  # The budget divides by the worker count but never drops below the 1 GB
  # floor, and on a small machine the floor is what you get: a CI runner with
  # 7 GB gives 3.5 GB for one worker and 875 MB -> 1 GB for four. Asserting
  # plain proportionality passes on a 36 GB laptop and fails there.
  expect_equal(four, max(1024^3, one / 4), tolerance = 0.02)
  expect_gte(one, four)
  expect_gte(eco_parse_bytes(.pro_worker_memory(10000L)), 1024^3)
})

# -- spill directory ---------------------------------------------------------

test_that(".pro_temp_dir is private per task and never the relative .tmp", {
  a <- .pro_temp_dir("file_a.parquet")
  b <- .pro_temp_dir("file_b.parquet")
  expect_false(identical(a, b))
  expect_true(startsWith(a, tempdir()))
  expect_false(basename(dirname(a)) == ".tmp")
})

# -- conversion failure handling ---------------------------------------------

make_json_dir <- function(dir, n_good = 2L, n_bad = 1L) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  for (i in seq_len(n_good)) {
    writeLines(
      sprintf(
        '{"results":[{"id":"W%d","title":"t%d"}],"meta":{"count":1}}',
        i,
        i
      ),
      file.path(dir, sprintf("results_page_%d.json", i))
    )
  }
  for (i in seq_len(n_bad)) {
    # Truncated JSON: read_json cannot parse it, so the COPY errors.
    writeLines(
      '{"results":[{"id":"Wbad","title":',
      file.path(dir, sprintf("results_page_%d.json", 100L + i))
    )
  }
  dir
}

test_that("a failing file errors by default and names the file", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"))
  out <- file.path(tmp, "parquet")
  expect_error(
    pro_request_parquet(
      input_json = input,
      output = out,
      verbose = FALSE,
      progress = FALSE,
      enrich = FALSE
    ),
    "failed to convert"
  )
})

test_that("on_error = 'warn' completes, and the good files are still there", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 2L, n_bad = 1L)
  out <- file.path(tmp, "parquet")
  expect_warning(
    pro_request_parquet(
      input_json = input,
      output = out,
      on_error = "warn",
      verbose = FALSE,
      progress = FALSE,
      enrich = FALSE
    ),
    "failed to convert"
  )
  written <- list.files(out, pattern = "\\.parquet$", recursive = TRUE)
  expect_length(written, 2L)
})

test_that("on_error = 'ignore' is silent", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"))
  out <- file.path(tmp, "parquet")
  expect_no_warning(
    expect_no_error(
      pro_request_parquet(
        input_json = input,
        output = out,
        on_error = "ignore",
        verbose = FALSE,
        progress = FALSE,
        enrich = FALSE
      )
    )
  )
})

test_that("a failed file leaves no .part behind and no truncated parquet", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"))
  out <- file.path(tmp, "parquet")
  suppressWarnings(pro_request_parquet(
    input_json = input,
    output = out,
    on_error = "warn",
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  ))
  expect_length(list.files(out, pattern = "\\.part$", recursive = TRUE), 0L)
  # every parquet that does exist must be readable
  for (f in list.files(
    out,
    pattern = "\\.parquet$",
    recursive = TRUE,
    full.names = TRUE
  )) {
    expect_s3_class(arrow::read_parquet(f), "data.frame")
  }
})

test_that("the _in.progress sentinel survives a partial run", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"))
  out <- file.path(tmp, "parquet")
  suppressWarnings(pro_request_parquet(
    input_json = input,
    output = out,
    on_error = "warn",
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  ))
  expect_true(file.exists(file.path(out, "_in.progress")))
})

test_that("a fully successful run clears the sentinel", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 2L, n_bad = 0L)
  out <- file.path(tmp, "parquet")
  pro_request_parquet(
    input_json = input,
    output = out,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  expect_false(file.exists(file.path(out, "00_in.progress")))
})

test_that("resume converts only what is missing", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 3L, n_bad = 0L)
  out <- file.path(tmp, "parquet")
  pro_request_parquet(
    input_json = input,
    output = out,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  written <- list.files(
    out,
    pattern = "\\.parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  expect_length(written, 3L)

  # Remove one and mark the rest by mtime; a resume must rewrite only the
  # missing file.
  unlink(written[[1L]])
  Sys.setFileTime(written[[2L]], Sys.time() - 600)
  before <- file.mtime(written[[2L]])

  pro_request_parquet(
    input_json = input,
    output = out,
    resume = TRUE,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  expect_true(file.exists(written[[1L]]))
  expect_equal(file.mtime(written[[2L]]), before)
})

test_that("an existing output without resume or overwrite still errors", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 1L, n_bad = 0L)
  out <- file.path(tmp, "parquet")
  pro_request_parquet(
    input_json = input,
    output = out,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  expect_error(
    pro_request_parquet(
      input_json = input,
      output = out,
      verbose = FALSE,
      progress = FALSE,
      enrich = FALSE
    ),
    "exists"
  )
})

test_that("delete_input keeps the input when a file failed", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 2L, n_bad = 1L)
  out <- file.path(tmp, "parquet")
  suppressWarnings(pro_request_parquet(
    input_json = input,
    output = out,
    on_error = "warn",
    delete_input = TRUE,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  ))
  expect_true(dir.exists(input))
})

test_that("delete_input removes the input after a clean run", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 2L, n_bad = 0L)
  out <- file.path(tmp, "parquet")
  pro_request_parquet(
    input_json = input,
    output = out,
    delete_input = TRUE,
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  expect_false(dir.exists(input))
})

test_that("workers = NULL converts sequentially even under a parallel user plan", {
  tmp <- withr::local_tempdir()
  input <- make_json_dir(file.path(tmp, "json"), n_good = 3L, n_bad = 0L)
  pids <- file.path(tmp, "pids.txt")
  orig <- .prr_convert_one
  # The mock only exists in this process: files converted in a worker
  # process would not be recorded.
  local_mocked_bindings(.prr_convert_one = function(...) {
    cat(Sys.getpid(), "\n", file = pids, append = TRUE)
    orig(...)
  })
  old <- future::plan(future::multisession, workers = 2)
  on.exit(future::plan(old), add = TRUE)

  pro_request_parquet(
    input_json = input,
    output = file.path(tmp, "parquet"),
    verbose = FALSE,
    progress = FALSE,
    enrich = FALSE
  )
  expect_equal(as.integer(readLines(pids)), rep(Sys.getpid(), 3L))
  # the user's plan is restored
  expect_true(inherits(future::plan(), "multisession"))
})

test_that("mixing grouped and list results names the queries of each kind", {
  tmp <- withr::local_tempdir()
  json <- file.path(tmp, "json")
  dir.create(file.path(json, "papers"), recursive = TRUE)
  dir.create(file.path(json, "by_type"), recursive = TRUE)
  writeLines(
    '{"results":[{"id":"W1"}],"meta":{"count":1}}',
    file.path(json, "papers", "results_page_1.json")
  )
  writeLines(
    '{"group_by":[{"key":"article","count":3}],"meta":{"count":3,"groups_count":1}}',
    file.path(json, "by_type", "group_by_page_1.json")
  )
  err <- expect_error(
    pro_request_parquet(
      input_json = json,
      output = file.path(tmp, "parquet"),
      verbose = FALSE,
      progress = FALSE
    ),
    "mixes query results of different kinds"
  )
  expect_match(conditionMessage(err), "lists of records: papers")
  expect_match(conditionMessage(err), "grouped results \\(group_by\\): by_type")
  expect_true(dir.exists(json))
})
