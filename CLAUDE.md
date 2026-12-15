# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working
with code in this repository.

## What This Package Does

**openalexPro** is an R package for large-scale, on-disk bibliographic
data retrieval from the [OpenAlex](https://openalex.org) API. Unlike the
simpler `openalexR`, it processes data page-by-page rather than loading
everything into RAM, enabling retrieval of millions of records without
memory exhaustion.

## Common Commands

``` r

devtools::load_all()      # Load package
devtools::document()      # Regenerate roxygen2 docs and NAMESPACE
devtools::test()          # Run all tests
devtools::check()         # Full R CMD CHECK
```

### Live API Tests

``` r

Sys.setenv(OPENALEXPRO_LIVE_TESTS = "true")
keyring::key_set("API_openalex") # once; or R_KEYRING_BACKEND=env + env var API_openalex
devtools::test(filter = "900")
```

### Re-recording VCR Cassettes

``` r

Sys.setenv(OPENALEXPRO_RECORD_CASSETTES = "true")
source("inst/scripts/record_cassettes.R")
```

## Architecture

The package has one functional area: **OpenAlex API access**.

Snapshot conversion, corpus indexing, and ID-based record lookup have
moved to the **`openalexSnapshot`** package. `snapshot_to_parquet()`,
`build_corpus_index()` and `lookup_by_id()` are not in `openalexPro` at
all – not even as error-raising stubs, because an exported stub masks
the real function when both packages are attached.

### OpenAlex API (cloud)

Functions that query the live OpenAlex REST API:

- [`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
  — builds query URLs with filters, search, entity selection, ID
  chunking; or, with `oql` / `oqo`, a root-endpoint URL
  (`https://api.openalex.org/?oql=...`) for OpenAlex’s query language.
  Classic arguments next to `oql`/`oqo` are an error (OpenAlex would
  silently ignore them). Filter and select names are validated against
  the lists for the queried entity
- [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  — paginates through API results, writes JSON; accepts nested lists of
  URLs (each nesting level becomes a subdirectory). `resume = TRUE`
  refetches only the leaf queries that did not complete, using the
  `00_in.progress` sentinel each leaf carries while it is being written
  (a single URL is one leaf). Leaves are dispatched one future each
  (`future.scheduling = Inf`); progress counts leaves, with no count
  request up front. Grouped results are detected from the response
  (`meta$groups_count`), not the URL. In list mode each leaf’s error is
  caught and all failures are reported at the end (failed leaves keep
  `00_in.progress` for `resume`). Mid-query resume (`R/paging_state.R`):
  after each saved page with a `next_cursor` (cursor paging only),
  `_paging.json` holds the exact query (URL or OQO), position and
  `cursor_created`; `.ps_read()` never errors and returns NULL (restart
  from page 1, with a reason) for anything untrustworthy; after a resume
  `.ps_check()` (DuckDB ID scan) applies `inconsistency_on_resume`
  (`error` keeps state `check_pending` so a rerun needs no download). A
  `per_page` in the URL is kept; `page`/`cursor` are replaced (warning);
  `search.semantic` is fetched without cursor (OpenAlex rejects it), as
  one page of up to 50; a `sample` is paged by page number (cursor
  paging of a sample stops after page 1), adding and reporting a `seed`
  when it spans several pages
- [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  — converts JSON files from
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  directly to Parquet (schema inference + per-file DuckDB COPY, parallel
  via `future`; `workers` alone decides, `NULL`/1 forces sequential and
  the user’s plan is restored). `resume = TRUE` converts only what is
  missing; `on_error` controls what happens to files that fail (see
  *Failure handling* below)
- [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  — all-in-one: query → paginate → convert to Parquet (project folder);
  `resume = TRUE` completes an interrupted download and conversion;
  `download_workers` (default `workers`) for the download, `workers` for
  the conversion
- [`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)
  (`R/pro_compact_parquet.R`) — combines the one-file-per-page Parquet
  output into files of up to `rows` records, per partition; also run by
  `compact_parquet` (default `NULL` = no compaction) in
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  /
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  after a complete conversion (before `delete_input`). Whole consecutive
  pages per file, named by page range (`results_pages_1-1250.parquet`),
  rows in download order (explicit ORDER BY page number +
  `file_row_number`, `preserve_order = TRUE`),
  `hive_partitioning = false` so no `query` column is written into the
  files. Committed file by file (`.part`, count check, rename, delete
  pages); the names are the commit: `.pc_covered()` lets a rerun delete
  pages already in a compacted file, and
  `pro_request_parquet(resume = TRUE)` skip them. Failures warn and keep
  the pages. Stops if an openalexSnapshot index (`<dir>_id_idx`,
  `<dir>_doi_idx.parquet`) exists, since it points to files and row
  numbers
- [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  (`R/pro_collection.R`) — one OpenAlex collection per query (a named
  list gives one per element, named after it): validate with
  `.oa_to_oqo()` (free), `POST /collections`,
  `POST …/imports {"oql": …}` and poll (OpenAlex runs the query, ~200
  results/s, same credits as paging), then the free members CSV →
  `members/parquet/members.parquet`, and records via
  `pro_fetch(pro_query(collection = id, select = …))` into `records/`
  when `select` has more than `id`. Everything in
  `<project_folder>/<name>.collection/_collection.json`. A list **with**
  `name`, or any query with `fetch_first = TRUE`, takes the members
  route (`.col_members()`): fetch first, then create the collection (a
  failing fetch leaves no empty collection; `_parts.parquet` is written
  before the fetch so an interrupted one resumes; a same-name collection
  not in `project_folder` is looked up with
  `.col_take_over(take = refresh)` *before* the fetch and stops without
  `refresh`; changed queries delete the old collection only after the
  fetch, `replaces` in the record marks a pending replacement for a
  rerun; switching `fetch_first` for an unchanged query keeps the
  collection on both routes); no imports (OpenAlex caps an import at
  20,000 chars of OQL, a `query` URL at 8,000, and takes no `oqo`; one
  import per ~600 DOIs measured ~5x slower than this route), but
  `pro_fetch(parts, select = id[+fields])` into `_ids/` (deleted) or
  `records/`, then `POST …/members {member_ids}` in batches of 10,000
  (free, idempotent); `members_added` in the record marks completion, so
  a rerun resumes the fetch (`resume = TRUE`) and syncs again. The parts
  (name, URL) are in `_parts.parquet`, compared locally on re-run (no
  `/query` calls); `_collection.json` holds no queries. A single
  over-long query stops in `.col_check()` before anything is created.
  Re-issue: same OQO (`.oqo_equivalent()`) keeps the collection (waits
  for a running import; `refresh` syncs the members), a changed one
  deletes and re-creates it, unless `refresh = TRUE`: then `.col_keep()`
  keeps the collection (same ID, same entity) and its members are
  synced; `select` changes drop columns locally or re-download. All
  calls go through `.col_req()` (`api_call()` with explicit status
  check). Needs a *personal* key: other keys get 401 on `/collections`
  even when they work for queries. Two keys: `api_key` (required; all
  `/collections` calls, and record downloads via the `collection:`
  filter, since a private collection is 404 for any other key) and
  `api_key_fetch` (default the same; `/query` translation and
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  of the queries). Internally passed as
  `keys = list(collection, fetch)`; credits are summed over both
  (`.col_credits_keys()`). Collections combine only via OQO (AND rows,
  `join: "or"`, `is_negated`); a URL allows one `collection:` filter. A
  collection *filter* on works returns only core works unless
  `corpus = "all"` (OQL `works (all corpora) where …`); the members CSV
  / `member_count` always include expansion works, so the import route
  fetches records with `options = list(corpus = "all")`. Members are
  synced, not only added (`.col_sync_members()`: members CSV vs fetched
  IDs; add 10,000/request, `DELETE …/members?member_ids=` 100/request,
  both free): the list route always, the single-query route on `refresh`
  (`.col_fetch_and_sync()` instead of an import, which only adds). With
  `refresh = TRUE` and no local record, `.col_take_over()` finds an own
  collection by name (`GET /collections?filter=can_edit:true&search=`,
  exact match ignoring case, same entity) and keeps its ID. `access`
  (NULL = leave) is PATCHed via `.col_set_access()`; `public` gets 403
  `public_needs_review` (users can only set `shared_by_link`)
- [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md)
  — counts matching records (`via` as for
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md))
- [`pro_download_content()`](https://openalexpro.github.io/openalexPro/reference/pro_download_content.md)
  — downloads PDFs / TEI XML from `content.openalex.org`
- [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  — queries the `/rate-limit` endpoint
- [`pro_validate_credentials()`](https://openalexpro.github.io/openalexPro/reference/pro_validate_credentials.md)
  — checks API key validity

`via = "oqo"` (the default since 0.14.0; `via = "url"` sends GET URLs as
before): `.oa_to_oqo()` (`R/oqo.R`) translates each query once with the
free `POST /query` (validating it before any credits are spent; paging
params are taken out first; `sample`/`seed` are translated with the
rest), and `fetch_query_pages()`’s `make_req()` sends every page as
`POST /` with the OQO in the body. Single records stay GET.
`tests/testthat/test-021-url_oqo_equivalence.R` asserts identical
complete result sets for url vs oqo (semantic search only
near-identical: OpenAlex varies at rank 50 between identical requests).
Every query writes `_query.json` (URL, via, OQL/OQO, records, requests,
credits, cost, times) and, via `.pr_write_query_text()`
(`R/query_text.R`, best effort, two free `/query` calls: render the OQO
that ran, translate the OQL back, compare with `.oqo_equivalent()`),
`_query_oql.txt` / `_query_oql.html` (self-contained, escaped, no
scripts); list downloads also get `_queries_oql.txt` /
`_queries_oql.html` at the top (`.pr_write_queries_summary()`, built
from the per-query files on disk); page discovery reads only
`results_page_N` / `group_by_page_N` / `single_N` files, and
[`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
copies the record into the partition.

All HTTP calls route through `api_call()` (`R/api_call.R`), which
handles retries, error inspection, and `httr2` plumbing: retries on
429/5xx and network failures, aborts stalled transfers (\< 1 byte/s for
120 s), does not retry a 429 caused by the daily budget
(`X-RateLimit-Remaining` 0 or `not_enough_credits`), and adds OpenAlex’s
`message` (or OQL `validation$errors`) to the error. The API key is
added by `.oa_auth()` as `Authorization: Bearer`, never in the URL
(`api_key` in a POST body is rejected by OpenAlex). Tests use VCR
cassettes in `tests/fixtures/vcr/`.

### SQL helpers

- [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md)
  — DuckDB SQL expression reconstructing plain-text abstract from
  `abstract_inverted_index` (MAP, STRUCT or JSON text; `json_each()`, so
  repeated keys are kept)
- [`oa_works_citation_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_citation_sql.md)
  — DuckDB SQL expression building `"Author (year)"` citation string
- [`oa_normalize_duckdb_type()`](https://openalexpro.github.io/openalexPro/reference/oa_normalize_duckdb_type.md)
  — canonicalises a DuckDB type string (uppercases keywords)

### Supporting functions

- [`id_block()`](https://openalexpro.github.io/openalexPro/reference/id_block.md)
  — converts an OpenAlex ID to its block number
  (`floor(numeric_id / 10000)`); a wrapper of
  [`openalexEcosystemCore::eco_id_block()`](https://rdrr.io/pkg/openalexEcosystemCore/man/eco_id_block.html)
- [`infer_json_schema()`](https://openalexpro.github.io/openalexPro/reference/infer_json_schema.md)
  — per-file schema inference with two-level caching
- [`opt_select_fields()`](https://openalexpro.github.io/openalexPro/reference/opt_select_fields.md),
  [`opt_filter_names()`](https://openalexpro.github.io/openalexPro/reference/opt_filter_names.md)
  — accepted select fields / filter names per `entity` (default
  `"works"`), parsed from OpenAlex’s error message for an invalid name
  (free) and cached per entity for the session; `update = TRUE`
  refetches
- [`oa_schema()`](https://openalexpro.github.io/openalexPro/reference/oa_schema.md)
  — get or refresh the baseline entity schema used by
  `pro_request_parquet(schema = "auto")`
- `.pro_worker_memory()` / `.pro_temp_dir()` (internal,
  `R/utils_duckdb.R`) — the per-worker memory budget and spill directory
  for `eco_con()`. The DuckDB driver, connection factory, byte sizes,
  SQL literals, HTML escaping and the `_query.json` writer are the
  shared `eco_*` helpers of openalexEcosystemCore (imported in
  `R/utils_duckdb.R`)

## Branching

- Work on `claude/<description>` branches from `dev`
- Merge into `dev` (never commit directly to `main`)
- `main` receives only release commits

## Debug Options

- `openalexEcosystemCore::eco_set("openalexPro", ratelimit_check = TRUE)`
  — print rate-limit status before every API call (via `api_call()`)

## Key Conventions

- Argument names follow STANDARD P10: `project_folder` (the folder a
  function downloads into and builds from,
  e.g. [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)),
  `output` (the folder or file a function writes,
  e.g. [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)),
  `corpus`, `verbose`, `progress`, `overwrite`, `workers`,
  `memory_limit`, `temp_dir`, `api_key`
- OpenAlex IDs accepted in both short form (`W2741809807`) and long form
  (`https://openalex.org/W2741809807`); written bare (STANDARD 0.2 I1,
  `.pr_bare_ids()` in
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md))
- Nested query lists produce hive-partitioned parquet: depth 1 →
  `query=<name>`, depth N → `query_lN=<name>`
- VCR cassettes record/replay API calls; `api_key` is filtered to
  `<api-key>` in cassettes
- `OPENALEXPRO_LIVE_TESTS=true` + a real API key enables live API tests
  in `test-900`

### DuckDB connections

All DuckDB connections go through `eco_con()` (openalexEcosystemCore),
which sets `preserve_insertion_order`, `memory_limit`, `threads` and
`temp_directory`, and loads extensions (`extensions = "json"`). A bare
driver, where a connection is passed on, is `eco_duckdb()`.

Do not open a bare `dbConnect(duckdb::duckdb())` in a worker. DuckDB’s
defaults are a `memory_limit` of ~80% of system RAM **per instance** —
so N workers promise 0.8 × N of the machine — and a `temp_directory` of
`.tmp` *relative to the working directory*, which every worker inherits
and then corrupts by writing colliding `duckdb_temp_storage_*.tmp`
files.
[`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
gives each worker a derived budget, `threads = 1`, and a private spill
directory under [`tempdir()`](https://rdrr.io/r/base/tempfile.html).

Physical RAM is derived from DuckDB itself — a bare connection’s
`memory_limit` is 80% of it — so there is no new dependency and no
platform-specific code.

Note also that `INSTALL json; LOAD json;` is explicit rather than left
to autoloading: `autoinstall_known_extensions` defaults to **FALSE**, so
autoloading can only load an extension that is already installed, never
fetch one. That works on a developer machine and fails on a fresh CI
runner.

### Failure handling in `pro_request_parquet()`

Per-file conversion failures are collected, retried once sequentially at
the full memory budget (per-file peak memory varies with how large and
nested a page is, so sizing the per-worker limit for the worst file
would throttle all of them), and then dispatched on `on_error`:
`"error"` (default), `"warn"`, `"ignore"`. `delete_input = TRUE` deletes
the JSON input only when every file converted — with `"warn"`/`"ignore"`
the input is the only copy of the failed pages, and `resume` needs it.

This was a silent-data-loss bug before 0.12.0: failures were
[`message()`](https://rdrr.io/r/base/message.html)d only when `verbose`
and the run reported success regardless, so a page that failed to
convert was simply absent from the corpus and every downstream count was
quietly wrong. Each file is written to a `.part` sidecar and renamed on
success, because a parquet footer is written last — a killed worker used
to leave a file that passed
[`file.exists()`](https://rdrr.io/r/base/files.html) but could not be
read.

### Key Design Decisions

- **On-disk processing**: Each pipeline stage writes to disk before the
  next begins. This enables resume after crashes and avoids OOM for
  large datasets.
- **One parquet file per JSON input file**: Enables parallelism, resume,
  and preserves hive partition structure.
- **`abstract_inverted_index` is read as JSON**: OpenAlex sometimes
  repeats a word as a key, and DuckDB \>= 2.0 fails the whole file when
  such an object is read as a MAP or STRUCT. `.prr_infer_schema()`
  forces the column to `JSON` (for single records via a `columns` spec
  in `list_type`), and the COPY rebuilds it as `MAP(VARCHAR, BIGINT[])`
  with `.oa_aii_merge_sql()`, merging the positions of repeated keys.

## Test Infrastructure

- **VCR cassettes** in `tests/fixtures/vcr/`: Mock HTTP responses,
  matched on method, URI and body (POST). The `Authorization` header is
  masked when recording; `helper_vcr.R` injects `"test-api-key"` on CI.
  `helper_vcr.R` fills the per-session caches of
  [`opt_filter_names()`](https://openalexpro.github.io/openalexPro/reference/opt_filter_names.md)
  /
  [`opt_select_fields()`](https://openalexpro.github.io/openalexPro/reference/opt_select_fields.md)
  (works) from their own cassettes before any test, so test files are
  independent of each other: each file passes alone and in any order
  without touching other cassettes. Run a single file with
  `NOT_CRAN=true` (as `devtools::test()` does), otherwise
  `skip_on_cran()` skips the cassette tests.
- **Snapshot tests**: Custom comparators `compare_json()`,
  `compare_jsonl()`, `compare_json_ignore()` handle platform
  differences.
- **Test numbering**: `test-000-*.R` through `test-900-*.R`;
  `test-900-*` are live API tests.
