# Raw data for oapro_example_corpus() (STANDARD.md P7): inst/extdata/example/json/.
#
# Two OpenAlex works (CC0, https://openalex.org/about#data), downloaded once with
# pro_request() so the pages, `_query.json` and `_query.html` are what a real run writes.
# Needs the network and an OpenAlex API key. Run from the package root to regenerate.
pkgload::load_all()
out <- file.path("inst", "extdata", "example", "json")
unlink(out, recursive = TRUE)
pro_request(
  list(example = pro_query(id = c("W2755950973", "W2741809807"))),
  output = out,
  progress = FALSE
)
list.files(out, recursive = TRUE, all.files = TRUE)
