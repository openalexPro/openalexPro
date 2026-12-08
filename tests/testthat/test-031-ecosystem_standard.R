test_that("the example corpus follows the ecosystem standard", {
  skip_if_not_installed("openalexEcosystemCore")
  corpus <- oapro_example_corpus(withr::local_tempdir())
  openalexEcosystemCore::expect_compliant_corpus(corpus, api = FALSE)
  expect_true(file.exists(file.path(corpus, "query=example", "_query.html")))
  expect_true(file.exists(file.path(
    dirname(corpus),
    "links",
    "query=example",
    "data.parquet"
  )))
})

test_that("openalexAPI can serve the example corpus", {
  skip_if_not_installed("openalexAPI")
  corpus <- oapro_example_corpus(withr::local_tempdir())
  expect_no_error(openalexAPI::prepare_corpus(
    corpus,
    cache_dir = withr::local_tempdir()
  ))
})

test_that("_dataset.json is unchanged when an unchanged corpus is rewritten", {
  a <- oapro_example_corpus(withr::local_tempdir())
  b <- oapro_example_corpus(withr::local_tempdir())
  expect_identical(
    readLines(file.path(a, "_dataset.json")),
    readLines(file.path(b, "_dataset.json"))
  )
  ds <- jsonlite::read_json(file.path(a, "_dataset.json"))
  expect_equal(ds$writer$package, "openalexPro")
  expect_equal(unlist(ds$partition_keys), "query")
})

test_that("a single query is written to query=query/", {
  out <- withr::local_tempdir()
  json <- file.path(out, "json")
  dir.create(json)
  src <- system.file(
    "extdata",
    "example",
    "json",
    "example",
    package = "openalexPro"
  )
  file.copy(
    list.files(src, full.names = TRUE, all.files = TRUE, no.. = TRUE),
    json
  )
  pq <- pro_request_parquet(
    json,
    file.path(out, "parquet"),
    verbose = FALSE,
    progress = FALSE
  )
  expect_true(file.exists(file.path(
    pq,
    "query=query",
    "results_page_1.parquet"
  )))
  expect_true(file.exists(file.path(pq, "query=query", "_query.json")))
  expect_false(any(grepl("\\.parquet$", list.files(pq))))
  expect_false(any(file.exists(file.path(
    pq,
    c("_in.progress", "00_in.progress")
  ))))
})

test_that("a top partition key other than query warns, but is written", {
  out <- withr::local_tempdir()
  json <- file.path(out, "json")
  file.copy(
    system.file("extdata", "example", "json", package = "openalexPro"),
    out,
    recursive = TRUE
  )
  expect_warning(
    pq <- pro_request_parquet(
      json,
      file.path(out, "parquet"),
      hive_names = "topic",
      verbose = FALSE,
      progress = FALSE
    ),
    "not `query`"
  )
  expect_true(dir.exists(file.path(pq, "topic=example")))
  expect_equal(
    unlist(jsonlite::read_json(file.path(pq, "_dataset.json"))$partition_keys),
    "topic"
  )
})

test_that("add_columns without the oapro_ prefix warn", {
  out <- withr::local_tempdir()
  file.copy(
    system.file("extdata", "example", "json", package = "openalexPro"),
    out,
    recursive = TRUE
  )
  expect_warning(
    pro_request_parquet(
      file.path(out, "json"),
      file.path(out, "parquet"),
      add_columns = list(topic = "x", oapro_ok = "y"),
      verbose = FALSE,
      progress = FALSE
    ),
    "without the `oapro_` prefix: topic\\."
  )
})

test_that("resume and compaction recognise the progress file of earlier versions", {
  out <- withr::local_tempdir()
  dir.create(file.path(out, "parquet"))
  file.create(file.path(out, "parquet", "00_in.progress"))
  expect_error(
    pro_compact_parquet(file.path(out, "parquet"), rows = 10),
    "not complete"
  )
})
