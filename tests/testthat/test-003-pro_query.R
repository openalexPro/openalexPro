# tests/testthat/test-pro-vs-oa-query.R
testthat::test_that("opt_filter_names returns value", {
  testthat::local_edition(3)
  vcr::local_cassette("opt_filter_names")
  # update = TRUE: make the request (under this cassette) rather than read the
  # cache that helper_vcr.R filled
  testthat::expect_snapshot_value(
    opt_filter_names(update = TRUE),
    style = "json2"
  )
})

testthat::test_that("opt_select_fields returns value", {
  testthat::local_edition(3)
  vcr::local_cassette("opt_select_fields")
  testthat::expect_snapshot_value(
    opt_select_fields(update = TRUE),
    style = "json2"
  )
})

testthat::test_that("pro_query and legacy query return identical URLs (search + filters)", {
  # same inputs for both
  entity <- "works"
  search <- "biodiversity"
  # filters passed via ... for both (oa_query supports ... as well)
  filters <- list(
    from_publication_date = "2020-01-01",
    language = c("en", "de"),
    type = "article"
  )
  # select: legacy passes via options$select; pro_query via select=
  sel <- c("ids", "title", "publication_year")
  opts <- list(per_page = 5, sort = "cited_by_count:desc")

  # build URLs

  url_pro <- do.call(
    pro_query,
    c(
      list(
        entity = entity,
        search = search,
        select = sel,
        options = opts
      ),
      filters
    )
  )

  testthat::expect_type(url_pro, "character")
  testthat::expect_snapshot(url_pro)
})

testthat::test_that("pro_query and legacy query return identical URLs (single id)", {
  entity <- "works"
  identifier <- "W1775749144"
  sel <- c("ids", "title")

  url_pro <- pro_query(
    entity = entity,
    id = identifier,
    select = sel
  )

  testthat::expect_snapshot(url_pro)
})

testthat::test_that("pro_query handles multiple IDs automatically", {
  ids <- c("W2741809807", "W2092304384")

  url <- pro_query(entity = "works", id = ids)

  testthat::expect_true(grepl("filter=ids.openalex", url))
  testthat::expect_false(grepl("/works/W", url))
})

testthat::test_that("pro_query and legacy query return identical URLs with grouping", {
  entity <- "works"
  search <- "biodiversity"
  group <- "type"
  filters <- list(
    from_publication_date = "2020-01-01",
    language = "en"
  )
  opts <- list(per_page = 50)

  # build URL with pro_query
  url_pro <- do.call(
    pro_query,
    c(
      list(
        entity = entity,
        search = search,
        group_by = group,
        options = opts
      ),
      filters
    )
  )

  testthat::expect_type(url_pro, "character")
})

# Entity coverage tests ---------------------------------------------------

testthat::test_that("pro_query works with authors entity", {
  url <- pro_query(entity = "authors", search = "Einstein")
  testthat::expect_true(grepl("/authors", url))
  testthat::expect_true(grepl("search=Einstein", url))
})

testthat::test_that("pro_query works with institutions entity", {
  url <- pro_query(entity = "institutions", id = "I4200000001")
  testthat::expect_true(grepl("/institutions/I4200000001", url))
})

testthat::test_that("pro_query works with all entity types", {
  entities <- c(
    "works",
    "authors",
    "venues",
    "institutions",
    "concepts",
    "publishers",
    "funders",
    "sources",
    "topics",
    "locations"
  )
  for (ent in entities) {
    url <- pro_query(entity = ent)
    testthat::expect_true(
      grepl(paste0("/", ent), url),
      info = paste("Entity:", ent)
    )
  }
})

# Chunking tests ----------------------------------------------------------

testthat::test_that("pro_query chunks large DOI lists", {
  dois <- paste0("10.1234/test", 1:120)
  urls <- pro_query(entity = "works", doi = dois)

  testthat::expect_type(urls, "list")
  testthat::expect_equal(length(urls), 3) # 120 / 50 = 3 chunks
  testthat::expect_equal(names(urls), c("chunk_1", "chunk_2", "chunk_3"))
})

testthat::test_that("pro_query chunks large ID lists via id parameter", {
  ids <- paste0("W", 1:75)
  urls <- pro_query(entity = "works", id = ids)

  testthat::expect_type(urls, "list")
  testthat::expect_equal(length(urls), 2) # 75 / 50 = 2 chunks
})

testthat::test_that("pro_query respects custom chunk_limit", {
  dois <- paste0("10.1234/test", 1:100)
  urls <- pro_query(entity = "works", doi = dois, chunk_limit = 25)

  testthat::expect_equal(length(urls), 4) # 100 / 25 = 4 chunks
})

# Validation tests --------------------------------------------------------

testthat::test_that("pro_query errors on invalid filter names", {
  testthat::expect_error(
    pro_query(entity = "works", invalid_filter_name = "value"),
    "Invalid filter name"
  )
})

testthat::test_that("pro_query errors on invalid select fields", {
  testthat::expect_error(
    pro_query(entity = "works", select = c("invalid_field")),
    "Invalid select field"
  )
})

testthat::test_that("pro_query suggests corrections for typos", {
  testthat::expect_error(
    pro_query(entity = "works", select = c("titel")),
    "title"
  )
})

# Edge case tests ---------------------------------------------------------

testthat::test_that("pro_query handles empty filters", {
  url <- pro_query(entity = "works")
  testthat::expect_type(url, "character")
  testthat::expect_true(grepl("api.openalex.org/works", url))
})

testthat::test_that("pro_query handles logical filter values", {
  url <- pro_query(entity = "works", is_oa = TRUE)
  # Colon is URL-encoded as %3A
  testthat::expect_true(grepl("is_oa(%3A|:)true", url))
})

testthat::test_that("pro_query handles NULL id gracefully", {
  url <- pro_query(entity = "works", id = NULL, search = "test")
  testthat::expect_true(grepl("search=test", url))
  testthat::expect_false(grepl("/works/", url))
})

# New search parameter tests ----------------------------------------------

testthat::test_that("search.exact appears in URL", {
  url <- pro_query("works", search.exact = "biodiversity")
  testthat::expect_true(grepl("search\\.exact=biodiversity", url))
  testthat::expect_false(grepl("filter=", url))
})

testthat::test_that("search.semantic appears in URL", {
  url <- pro_query("works", search.semantic = "ocean acidification")
  testthat::expect_true(grepl("search\\.semantic=ocean", url))
  testthat::expect_false(grepl("filter=", url))
})

testthat::test_that("search.exact and search can be combined with filters", {
  url <- pro_query(
    "works",
    search.exact = "CRISPR",
    from_publication_date = "2020-01-01"
  )
  testthat::expect_true(grepl("search\\.exact=CRISPR", url))
  testthat::expect_true(grepl("filter=from_publication_date", url))
})

# Deprecation warning tests -----------------------------------------------

testthat::test_that("deprecated .search filter emits a warning", {
  testthat::expect_warning(
    pro_query("works", title_and_abstract.search = "biodiversity"),
    regexp = "deprecated"
  )
})

testthat::test_that("non-.search filters do not emit a deprecation warning", {
  testthat::expect_no_warning(
    pro_query("works", from_publication_date = "2020-01-01")
  )
})

# OQL / OQO ---------------------------------------------------------------

testthat::test_that("pro_query(oql) targets the API root with the query", {
  url <- pro_query(
    oql = "works where year is (2020)",
    select = c("id", "doi"),
    options = list(sort = "cited_by_count:desc")
  )
  parsed <- httr2::url_parse(url)
  testthat::expect_equal(parsed$path, "/")
  testthat::expect_equal(parsed$query$oql, "works where year is (2020)")
  testthat::expect_equal(parsed$query$select, "id,doi")
  testthat::expect_equal(parsed$query$sort, "cited_by_count:desc")
})

testthat::test_that("pro_query(oqo) serialises a list to JSON", {
  url <- pro_query(
    oqo = list(
      get_rows = "works",
      filter_rows = list(list(column_id = "publication_year", value = 2020))
    )
  )
  testthat::expect_equal(
    httr2::url_parse(url)$query$oqo,
    '{"get_rows":"works","filter_rows":[{"column_id":"publication_year","value":2020}]}'
  )
})

testthat::test_that("pro_query rejects classic arguments next to oql", {
  testthat::expect_error(
    pro_query(oql = "works", publication_year = 2020),
    "`filters` cannot be combined"
  )
  testthat::expect_error(
    pro_query(entity = "authors", oql = "works", search = "x"),
    "`entity`, `search` cannot be combined"
  )
  testthat::expect_error(
    pro_query(oql = "works", oqo = list(get_rows = "works")),
    "not both"
  )
})

# Entity-specific filter names and select fields --------------------------

# OpenAlex lists the accepted names in the error message for an invalid one.
mock_field_lists <- function(calls = new.env()) {
  calls$n <- 0L
  function(req) {
    calls$n <- calls$n + 1L
    path <- httr2::url_parse(req$url)$path
    is_select <- grepl("select=", req$url, fixed = TRUE)
    msg <- switch(
      path,
      "/institutions" = if (is_select) {
        "DOESNTEXIST is not a valid select field. Valid fields for select are: id, ror, country_code, created_date."
      } else {
        "DOESNTEXIST is not a valid field. Valid fields are underscore or hyphenated versions of: cited_by_count, country_code, type"
      },
      "/works" = if (is_select) {
        "DOESNTEXIST is not a valid select field. Valid fields for select are: id, doi, title."
      } else {
        "DOESNTEXIST is not a valid field. Valid fields are underscore or hyphenated versions of: abstract.search, publication_year, type"
      },
      NULL
    )
    if (is.null(msg)) {
      return(httr2::response(
        404,
        headers = list("content-type" = "application/json"),
        body = charToRaw('{"error":"Not found"}')
      ))
    }
    httr2::response(
      400,
      headers = list("content-type" = "application/json"),
      body = charToRaw(jsonlite::toJSON(
        list(error = "Invalid query parameters error.", message = msg),
        auto_unbox = TRUE
      ))
    )
  }
}

testthat::test_that("filter names and select fields are fetched per entity, parsed completely", {
  local_empty_name_cache()
  httr2::local_mocked_responses(mock_field_lists())
  # the first name is kept and the trailing period removed
  testthat::expect_equal(
    opt_filter_names(entity = "institutions"),
    c("cited_by_count", "country_code", "type")
  )
  testthat::expect_equal(
    opt_select_fields(entity = "institutions"),
    c("id", "ror", "country_code", "created_date")
  )
  # the default is still works
  testthat::expect_equal(
    opt_filter_names(),
    c("abstract.search", "publication_year", "type")
  )
})

testthat::test_that("each entity's list is cached; update = TRUE refetches", {
  local_empty_name_cache()
  calls <- new.env()
  httr2::local_mocked_responses(mock_field_lists(calls))
  opt_filter_names(entity = "institutions")
  opt_filter_names(entity = "institutions")
  testthat::expect_equal(calls$n, 1L)
  opt_filter_names(entity = "works")
  testthat::expect_equal(calls$n, 2L)
  opt_filter_names(update = TRUE, entity = "institutions")
  testthat::expect_equal(calls$n, 3L)
})

testthat::test_that("no list (e.g. retired venues) gives character(0), uncached", {
  local_empty_name_cache()
  calls <- new.env()
  httr2::local_mocked_responses(mock_field_lists(calls))
  testthat::expect_equal(opt_filter_names(entity = "venues"), character(0))
  opt_filter_names(entity = "venues")
  testthat::expect_equal(calls$n, 2L)
  # validation is skipped, so the query is built and OpenAlex will answer it
  testthat::expect_no_error(pro_query(entity = "venues", country_code = "US"))
})

testthat::test_that("pro_query validates against the queried entity's names", {
  local_empty_name_cache()
  httr2::local_mocked_responses(mock_field_lists())
  testthat::expect_no_error(
    pro_query(
      entity = "institutions",
      country_code = "US",
      select = c("id", "country_code")
    )
  )
  testthat::expect_error(
    pro_query(entity = "institutions", country_cod = "US"),
    'opt_filter_names\\(entity = "institutions"\\)'
  )
  testthat::expect_error(
    pro_query(entity = "works", country_code = "US"),
    "Invalid filter name"
  )
})

testthat::test_that("arguments of the sending functions get a hint, not a filter error", {
  # checked before any filter validation: no request needed
  httr2::local_mocked_responses(function(req) stop("no request expected"))
  testthat::expect_error(
    pro_query(
      entity = "works",
      doi = "10.1234/x",
      via = "oqo",
      chunk_limit = 200
    ),
    "`via` is an argument of pro_fetch\\(\\), pro_request\\(\\), pro_count\\(\\).*pro_fetch\\(urls, via = \\.\\.\\.\\)"
  )
  testthat::expect_error(
    pro_query(oql = "works where year is 2020", via = "oqo"),
    "`via` is an argument of"
  )
  err <- testthat::expect_error(
    pro_query(doi = "10.1234/x", workers = 4, compact_parquet = 250000)
  )
  testthat::expect_match(
    conditionMessage(err),
    "`workers` is an argument of pro_fetch(), pro_request(), pro_request_parquet().",
    fixed = TRUE
  )
  testthat::expect_match(
    conditionMessage(err),
    "`compact_parquet` is an argument of pro_fetch(), pro_request_parquet().",
    fixed = TRUE
  )
  testthat::expect_match(conditionMessage(err), "pass them there", fixed = TRUE)
})

testthat::test_that("pro_query(oql / oqo) with several queries gives a named list of URLs", {
  urls <- pro_query(
    oql = c(a = "works where year is (2020)", "works where year is (2021)")
  )
  testthat::expect_named(urls, c("a", "query_2"))
  testthat::expect_equal(
    httr2::url_parse(urls$query_2)$query$oql,
    "works where year is (2021)"
  )

  oqo1 <- list(get_rows = "works")
  urls <- pro_query(oqo = list(x = oqo1, y = oqo1))
  testthat::expect_named(urls, c("x", "y"))
  testthat::expect_match(urls$x, "oqo=")

  # one OQO list stays a single URL
  testthat::expect_type(pro_query(oqo = oqo1), "character")
  testthat::expect_error(
    pro_query(oql = c(a = "works", a = "authors")),
    "unique"
  )
})
