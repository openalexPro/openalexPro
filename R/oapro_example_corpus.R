#' Write a small example corpus (openalexPro ecosystem standard, P7)
#'
#' Converts two OpenAlex works shipped with the package
#' (`inst/extdata/example/json/`, downloaded with [pro_request()]; see
#' `data-raw/example_corpus.R`) with [pro_request_parquet()], offline: the
#' corpus in `out/parquet/` (partition `query=example/`, with its
#' `_query.json` and `_query.html`, and `_dataset.json`) and the link table in
#' `out/links/`, as [pro_fetch()] writes them.
#'
#' Used by the package's tests and by the ecosystem's compliance checks.
#' @param out Project folder to write into.
#' @return The path of the corpus folder (`out/parquet`).
#' @export
#' @examples
#' corpus <- oapro_example_corpus(tempfile())
#' list.files(corpus, recursive = TRUE, all.files = TRUE)
oapro_example_corpus <- function(out = tempfile()) {
  json <- file.path(out, "json")
  dir.create(json, recursive = TRUE, showWarnings = FALSE)
  src <- system.file("extdata", "example", "json", package = "openalexPro", mustWork = TRUE)
  file.copy(list.files(src, full.names = TRUE, all.files = TRUE, no.. = TRUE), json, recursive = TRUE)
  pro_request_parquet(json, file.path(out, "parquet"), overwrite = TRUE, verbose = FALSE,
                      progress = FALSE, delete_input = TRUE)
}
