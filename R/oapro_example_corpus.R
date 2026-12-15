#' Write a small example corpus (openalexPro ecosystem standard, P7)
#'
#' Converts two OpenAlex works shipped with the package
#' (`inst/extdata/example/json/`, downloaded with [pro_request()]; see
#' `data-raw/example_corpus.R`) with [pro_request_parquet()], offline: the
#' corpus in `output/parquet/` (partition `query=example/`, with its
#' `_query.json` and `_query.html`, and `_dataset.json`) and the link table in
#' `output/links/`, as [pro_fetch()] writes them.
#'
#' Used by the package's tests and by the ecosystem's compliance checks.
#' @param output Project folder to write into.
#' @return The path of the corpus folder (`output/parquet`).
#' @export
#' @examples
#' corpus <- oapro_example_corpus(tempfile())
#' list.files(corpus, recursive = TRUE, all.files = TRUE)
oapro_example_corpus <- function(output = tempfile()) {
  json <- file.path(output, "json")
  dir.create(json, recursive = TRUE, showWarnings = FALSE)
  src <- system.file(
    "extdata",
    "example",
    "json",
    package = "openalexPro",
    mustWork = TRUE
  )
  file.copy(
    list.files(src, full.names = TRUE, all.files = TRUE, no.. = TRUE),
    json,
    recursive = TRUE
  )
  pro_request_parquet(
    json,
    file.path(output, "parquet"),
    overwrite = TRUE,
    verbose = FALSE,
    progress = FALSE,
    delete_input = TRUE
  )
}
