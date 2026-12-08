library(testthat)

# Normal Search `biodiversity AND finance`-------------------------------------

output_dir <- file.path(tempdir(), "project_folder")

unlink(output_dir, recursive = TRUE, force = TRUE)

test_that("pro_fetch search `biodiversity AND fiance`", {
  vcr::local_cassette("pro_fetch_search_biodiversity_AND_finance")
  # Define the API request
  output_json <- suppressWarnings(
    pro_query(
      entity = "works",
      title_and_abstract.search = "biodiversity AND finance",
      to_publication_date = "2010-01-01"
    )
  ) |>
    pro_fetch(
      via = "url",
      pages = 1,
      project_folder = output_dir,
      delete_input = FALSE,
      verbose = FALSE,
      progress = TRUE
    )

  # JSON file written by pro_request() is still present (delete_input = FALSE
  # is passed explicitly so the file survives for snapshot comparison).
  expect_true(
    file.exists(file.path(output_dir, "json", "results_page_1.json"))
  )

  # Check JSON content matches snapshot
  expect_snapshot_file(
    path = file.path(output_dir, "json", "results_page_1.json"),
    name = "json",
    compare = compare_json
  )

  # No jsonl subdirectory — pro_fetch() now goes JSON -> Parquet directly.
  expect_false(dir.exists(file.path(output_dir, "jsonl")))

  # At least one parquet file produced
  expect_true(
    length(
      list.files(
        file.path(output_dir, "parquet"),
        "*.parquet",
        recursive = TRUE
      )
    ) >=
      1
  )
})

# unlink(output_dir, recursive = TRUE, force = TRUE)

test_that("pro_fetch(resume = TRUE) returns a finished run without any request", {
  tmp <- withr::local_tempdir()
  parquet <- file.path(tmp, "parquet")
  dir.create(parquet)
  file.create(file.path(parquet, "results_page_1.parquet"))
  # An unroutable URL: reaching the network would error.
  expect_equal(
    pro_fetch(
      via = "url",
      "http://invalid.invalid/works",
      project_folder = tmp,
      resume = TRUE,
      progress = FALSE
    ),
    normalizePath(parquet)
  )
})

test_that("pro_fetch passes download_workers to the download and workers to the conversion", {
  seen <- new.env()
  local_mocked_bindings(
    pro_request = function(..., workers) {
      seen$download <- workers
      "json"
    },
    pro_request_parquet = function(input_json, ..., workers) {
      force(input_json) # the download, piped in (lazy otherwise)
      seen$convert <- workers
      invisible("parquet")
    }
  )
  tmp <- withr::local_tempdir()

  # default: both steps use `workers`, as before
  pro_fetch(
    via = "url",
    "https://api.openalex.org/works",
    project_folder = tmp,
    workers = 3,
    progress = FALSE
  )
  expect_equal(c(seen$download, seen$convert), c(3, 3))

  # separate counts
  pro_fetch(
    via = "url",
    "https://api.openalex.org/works",
    project_folder = tmp,
    workers = 6,
    download_workers = 2,
    progress = FALSE
  )
  expect_equal(c(seen$download, seen$convert), c(2, 6))

  # unchanged default when neither is given
  pro_fetch(
    via = "url",
    "https://api.openalex.org/works",
    project_folder = tmp,
    progress = FALSE
  )
  expect_equal(c(seen$download, seen$convert), c(1, 1))
})
