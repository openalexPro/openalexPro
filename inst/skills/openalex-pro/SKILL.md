---
name: openalex-pro
description: Search the OpenAlex API from R with openalexPro and download the results as a Parquet corpus — build queries with pro_query() (filters, search, search.exact, search.semantic, DOI or ID lists, OQL/OQO), check the size with pro_count(), download and convert with pro_fetch() (resume, parallel workers, compact Parquet), read with read_corpus(), keep large result sets as OpenAlex collections with pro_collection(), and download full-text PDFs with pro_download_content(). Use when the user writes or debugs openalexPro code, asks about pro_query/pro_fetch arguments, the project folder layout, _query.json, rate limits and credits, resuming an interrupted download, or OpenAlex collections.
---

# openalexPro: OpenAlex API to Parquet

openalexPro turns an OpenAlex API query into a Parquet corpus in the ecosystem's
standard layout. Build the query, count it, fetch it, read it.

## Main workflow

```r
library(openalexPro)
url <- pro_query(entity = "works",
                 search = "climate change adaptation",
                 from_publication_date = "2023-01-01",
                 type = c("article", "review"),          # a vector means OR
                 select = c("ids", "title", "publication_year", "authorships"))
pro_count(url)$count                                     # size first (data.frame)
pro_fetch(url, project_folder = "climate", compact_parquet = 250000)
works <- read_corpus("climate/parquet", return_data = TRUE)  # FALSE: Arrow dataset
```

## Building queries: `pro_query()`

- Filters are named arguments in `...`, validated against `opt_filter_names(entity)`;
  `select` against `opt_select_fields(entity)`. Backtick dotted names:
  `` `author.id` = "A2208157607" ``.
- `search` (stemmed; `AND`/`OR`/`NOT`, `"phrases"`, `"a b"~5`), `search.exact`
  (no stemming, wildcards `microbio*`, fuzzy `biodiversty~1`), `search.semantic`
  (natural language, at most 50 results, 1 request/s).
- `doi =` / `id =` lists are split into chunks of `chunk_limit` (default 50) and give a
  named list of URLs; `pro_fetch()` takes the list. With the default `via = "oqo"`,
  `chunk_limit = 200` works.
- `oql =` or `oqo =` for nested and/or conditions; they cannot be combined with
  `entity`, `id`, `doi`, the search arguments, `group_by` or filters. `pro_translate()`
  converts between OQL, OQO and URL for free.
- `options = list(sort = "cited_by_count:desc", sample = 100, seed = 42)`; `page` and
  `cursor` are replaced, paging is done for you.
- `endpoint =` points to another OpenAlex-compatible server (e.g. a local openalexAPI).
  A server that needs headers (e.g. behind Cloudflare Access) gets them from the
  setting `headers`: `eco_set("openalexPro", headers = list(host = list(Header = "KEYRING_ENTRY")))`;
  values come from the keyring, else the environment variable of that name, and go only to that host.
- A named list of queries (e.g. one per topic) is fetched into one dataset, one
  partition per name.

## Fetching: `pro_fetch()`

Important arguments: `project_folder` (`NULL` = temporary folder), `pages` (max pages
of 200 records per query, default 10000; `NULL` = all), `overwrite = FALSE` (stops if
`json/` or `parquet/` exist), `resume = TRUE` (finish an interrupted run, only missing
queries and files), `workers` (conversion and download) and `download_workers`
(downloads of a list; 2–4 is enough), `compact_parquet` (records per file),
`enrich = TRUE` (adds `abstract` and `citation` columns), `delete_input = TRUE`
(removes `json/` after conversion), `via = c("oqo", "url")`, `error_log`,
`inconsistency_on_resume` (`"error"` default; rerun with `resume = TRUE` and
`"oldest"`/`"newest"`/`"warning"`/`"ignore"` without downloading again), `hive_names`
(partition keys per list level; the first must stay `query` for the standard).

The lower-level steps are `pro_request()` (download to JSON, `output =`) and
`pro_request_parquet()` (JSON to Parquet, `output =`); `pro_compact_parquet()`
compacts an existing dataset.

## Output layout

```
<project_folder>/
  parquet/                    # the corpus
    _dataset.json             # writer, id format, data fingerprint
    query=query/              # single query; list: query=<name>/ (query_l2=… below)
      _query.json  _query.html  _query_oql.txt   # the exact query, credits, time
      *.parquet
  links/query=<name>/data.parquet   # link table (empty: citations stay in referenced_works)
```

OpenAlex IDs are bare (`W2741809807`), not URLs (since STANDARD 0.2). Join with older
corpora on `openalexEcosystemCore::eco_id_key()`. `oapro_example_corpus(output)` writes a
small example corpus in this layout.

## Collections: `pro_collection()`

```r
q <- pro_query(search = "coral bleaching", publication_year = 2024)
f <- pro_collection(q, name = "coral bleaching 2024", project_folder = "proj")
id <- jsonlite::read_json(file.path(f, "_collection.json"))$collection_id
pro_fetch(pro_query(collection = id, is_oa = TRUE, options = list(corpus = "all")),
          project_folder = "oa",
          api_key = openalexEcosystemCore::eco_key("openalexPro", "collection_api_key"))
```

Writes `<project_folder>/<name>.collection/` (`_collection.json`, `members/parquet/`,
`records/` when `select` is more than `"id"`). Options: `select` (`"id"`, `NULL`,
`"all"` or fields), `refresh = TRUE` (sync members, keep the ID), `access`
(`"private"`, `"shared_by_link"`), `fetch_first`. Long DOI lists: pass
`pro_query(doi = dois, chunk_limit = 200)` with one `name`. Limits: 1,000,000 members,
filterable only up to 300,000; no `group_by` or `sample`. See `vignette("collections")`.

## Keys and settings

Via openalexEcosystemCore (see `openalex-ecosystemcore`):

```r
keyring::key_set("API_openalex")                  # setting api_key
keyring::key_set("API_openalex_collection")       # setting collection_api_key (personal key)
openalexEcosystemCore::eco_set("openalexPro", ratelimit_check = TRUE)
pro_validate_credentials(); pro_rate_limit_status()
```

Settings: `api_key`, `collection_api_key` (keyring entry names), `ratelimit_check`
(print the budget before each call), `collection_poll` (seconds). Every function takes
`api_key =` to override; `NULL` or `""` sends no key (low limits).

## Other functions

`pro_download_content(ids, format = c("pdf", "grobid-xml"), output = ".")` full texts;
`extract_doi()`, `id_block()`, `sample_parquet_n()`, `compatibility_report(output)`,
`oa_works_abstract_sql()` / `oa_works_citation_sql()` (DuckDB SQL for the computed columns).

## Pitfalls

- Count first; downloads cost credits (one list request per 200 records).
- A rerun into an existing folder needs `resume = TRUE` or `overwrite = TRUE`.
- `search` rejects wildcards (HTTP 400): use `search.exact`.
- Arguments like `via` or `workers` go to `pro_fetch()`/`pro_count()`, not `pro_query()`.
- `"venues"` and `"concepts"` are deprecated: use `"sources"` and `"topics"`.
- Filters ending in `.search` are deprecated (warning): use `search`.
- Collections need a personal key; filtering by a works collection needs
  `options = list(corpus = "all")` to include expansion works.
- More than about 20 million records: use a snapshot instead.

## Related skills

- `openalex-build-corpus` (the problem-oriented walkthrough), `openalex-start`.
- Next steps: `openalex-snowball-search`, `openalex-screen-relevance`,
  `openalex-export-references`, `openalex-serve-corpus`, `openalex-add-other-sources`.
- Keys, settings, installing skills: `openalex-ecosystemcore`.
