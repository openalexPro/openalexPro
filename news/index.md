# Changelog

## openalexPro 0.22.0

- New setting `headers`: extra request headers per host, e.g. the
  `CF-Access-Client-Id` / `CF-Access-Client-Secret` service token of an
  openalexAPI server behind Cloudflare Access. Each header names a
  keyring entry (else an environment variable) that holds its value;
  headers are sent only to their host and redacted when a request is
  printed. See `pro_query(endpoint)`.

## openalexPro 0.21.0

- Agent skill `openalex-pro` in `inst/skills` (STANDARD P11,
  openalexPro/openalexPro_Ecosystem#7); install it with
  `openalexEcosystemCore::skill_install(which = "packages")`.

- **Breaking:** argument names follow STANDARD P10
  (openalexPro/openalexPro_Ecosystem#8): `compatibility_report(output)`
  (was `output_dir`), `compatibility_report(verbose)` (was `quiet`,
  inverted; default `verbose = TRUE` as before `quiet = FALSE`),
  `oapro_example_corpus(output)` (was `out`).

- **Breaking:** OpenAlex IDs are written bare (`W2741809807`), not as
  URLs (`https://openalex.org/W2741809807`), following STANDARD 0.2 I1
  (openalexPro/openalexPro_Ecosystem#8).
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  strips the URL from every OpenAlex entity ID in the pages it saves
  (`id`, `referenced_works`, `related_works`, `ids.openalex`, nested
  author, institution, source, topic IDs, …); path-like IDs
  (`https://openalex.org/domains/2`, keywords, types) stay as returned.
  Collection members are stored bare too. Join old (URL) and new corpora
  with
  [`openalexEcosystemCore::eco_id_key()`](https://rdrr.io/pkg/openalexEcosystemCore/man/eco_id_key.html).

- Requires R \>= 4.5, the ecosystem minimum
  (openalexPro/openalexPro_Ecosystem#8).

- Imports `openalexEcosystemCore` (the renamed `openalexStandard`;
  openalexPro/openalexPro_Ecosystem#8).

- Uses the shared helpers of openalexEcosystemCore
  (openalexPro/openalexPro_Ecosystem#8). `_query.json` records the
  writing package as `writer: "openalexPro <version>"` instead of the
  field `openalexPro: "<version>"`. The OQL HTML pages also escape `"`
  as `&quot;`.

- **Breaking:** settings now go through openalexEcosystemCore
  (openalexPro/openalexPro_Ecosystem#8). The API key is read from the
  keyring entry named by the setting `api_key` (default
  `"API_openalex"`); store the key with
  `keyring::key_set("API_openalex")`, or use another entry with
  `openalexEcosystemCore::eco_set("openalexPro", api_key = "API_openalex_other")`.
  On CI, set `R_KEYRING_BACKEND=env` and the key in the environment
  variable `API_openalex`. Other settings: `collection_api_key` (default
  `"API_openalex_collection"`, the key for collections),
  `ratelimit_check` (replaces the option `openalexPro.ratelimit_check`)
  and `collection_poll` (replaces the option
  `openalexPro.collection_poll`); each can also be set by an environment
  variable such as `OPENALEXPRO_RATELIMIT_CHECK`.

- [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md):
  `api_key` now defaults to the key in the keyring entry
  `API_openalex_collection` (setting `collection_api_key`) and
  `api_key_fetch` to the one in `API_openalex` (setting `api_key`);
  before, `api_key` had no default and `api_key_fetch` defaulted to
  `api_key`.

- **Breaking:** `pro_api_key()` and `opt_api_key()` are removed.
  Defaults `api_key = pro_api_key()` are now
  `api_key = openalexEcosystemCore::eco_key("openalexPro")`.

- **Breaking:** the options `openalexPro` (`api_key`),
  `openalexPro.ratelimit_check`, `openalexPro.collection_poll` and the
  environment variable `openalexPro.api_key` are no longer read. The
  filter-name / select-field cache is kept in a package-internal
  environment instead of `options(openalexPro = ...)`.

- Works whose `abstract_inverted_index` repeats a word as a key
  (OpenAlex writes e.g. `{"the": [0, 3], ..., "the": [4]}` for about
  0.3% of works) no longer fail. With DuckDB \>= 2.0 a single such work
  failed the conversion of its whole page in
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  /
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  (“Map keys must be unique”), and
  [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md)
  failed the whole query; older DuckDB silently dropped the positions of
  one of the repeated keys.

  - [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
    reads the index as JSON and stores it as `MAP(VARCHAR, BIGINT[])` as
    before, with the positions of a repeated key merged into one entry.
  - [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md)
    reads the index with `json_each()` instead of casting it to a `MAP`,
    so it keeps all positions for indexes stored as JSON text too. An
    empty index ([`{}`](https://rdrr.io/r/base/Paren.html)) now gives
    `NULL`, not `""`.

## openalexPro 0.20.0

### Ecosystem standard

The output of
[`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
and
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
follows the openalexPro ecosystem standard
([STANDARD.md](https://github.com/openalexPro/openalexPro_Ecosystem/blob/main/STANDARD.md)
0.1), so openalexAPI and the other ecosystem packages read it without
special handling.

- **Breaking:** a single query (not a list) is written to
  `parquet/query=query/` instead of directly into `parquet/`, with its
  `_query.json`. Code that reads `parquet/*.parquet` must read the
  folder recursively (as
  [`arrow::open_dataset()`](https://arrow.apache.org/docs/r/reference/open_dataset.html),
  [`read_corpus()`](https://openalexpro.github.io/openalexPro/reference/read_corpus.md)
  and openalexAPI do). An interrupted single-query run of an earlier
  version is converted again when resumed.
- **Breaking:** the readable query is `_query.html` (was
  `_query_oql.html`); `_query_oql.txt` and the list summary
  `_queries_oql.*` keep their names.
- The conversion’s progress file in the dataset is `_in.progress` (was
  `00_in.progress`, still recognised by `resume` and
  [`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)),
  so it never looks like data.
- New `_dataset.json` in the dataset folder (works only): writer, id
  format, partition keys and a fingerprint of the data that changes only
  when the data change. Track it instead of the folder in `targets`
  pipelines.
- New link table `links/query=<name>/data.parquet` next to the dataset
  folder (`<project_folder>/links/` for
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)),
  one partition per query, with no rows: citations stay in
  `referenced_works`. `pro_fetch(overwrite = TRUE)` also removes
  `links/`.
- A top partition key other than `query` (from `hive_names` or a
  top-level query name `key=value`) gives a warning; the dataset is
  still written.
- `add_columns` names without the `oapro_` prefix give a warning.
- New
  [`oapro_example_corpus()`](https://openalexpro.github.io/openalexPro/reference/oapro_example_corpus.md):
  a two-work corpus built offline from data shipped with the package,
  checked by the tests with openalexStandard and
  [`openalexAPI::prepare_corpus()`](https://openalexpro.github.io/openalexAPI/reference/prepare_corpus.html).
- Imports openalexStandard (the ecosystem’s checks and writers, from the
  openalexpro r-universe); `Config/openalexPro/standard: 0.1` in
  DESCRIPTION and a compliance check on pull requests.

## openalexPro 0.19.0

- New
  [`pro_translate()`](https://openalexpro.github.io/openalexPro/reference/pro_translate.md):
  exported wrapper around the free `POST /query` endpoint. Takes a list
  with one of `oql`, `oxurl`, `oqo` and returns OpenAlex’s translation
  (`oqo`, `oql`, `oql_oneline`, `oxurl`, `validation`), or stops with
  its validation messages.

- **Breaking:** `pro_collection(api_key)` is required (a personal key;
  the `pro_api_key()` default is gone, since other keys get 401 on
  collections). The new `api_key_fetch` (default `api_key`) runs the
  queries that fill the collection, e.g. with a key that has a larger
  daily budget. Records downloaded through the collection filter use
  `api_key`, because a private collection is visible only to its owner’s
  key (another key gets 404).

- `pro_collection(fetch_first = TRUE)` fills a single query’s collection
  by fetching its IDs with
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  and adding them as members, instead of an import (the route a list
  with `name` always takes).

- The fetch now runs *before* the collection is created: a failing query
  leaves no empty collection, a fetch interrupted before the creation is
  resumed, and a name already used by a collection not recorded in
  `project_folder` stops the run before anything is fetched.

- With changed queries, the members route now deletes the old collection
  only after the new queries are fetched: a failing fetch keeps it. The
  pending replacement is recorded (`replaces` in `_collection.json`) and
  resumed by a rerun.

- Switching `fetch_first` on or off for an unchanged query keeps the
  collection (same ID) instead of deleting and re-creating it.

- A same-name collection of another entity is reported as such, instead
  of suggesting `refresh = TRUE`.

## openalexPro 0.18.1

- DuckDB connections no longer print duckdb 2.0’s “storing downloaded
  extensions and secrets under ~/.duckdb” message (up to 60 times per
  run), and no longer ask to create `~/.duckdb` in interactive sessions.
  openalexPro uses the location duckdb would choose itself (`~/.duckdb`
  if it exists, a temporary directory otherwise); a `duckdb.home` option
  or `DUCKDB_R_HOME` you set is still respected
  ([\#88](https://github.com/openalexPro/openalexPro/issues/88)).

## openalexPro 0.18.0

- `pro_collection(refresh = TRUE)` now makes the members match the
  query: the query’s IDs are fetched with
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  (`select = "id"`, the same credits as an import), new ones are added
  and members that no longer match are removed (free; 10,000 added or
  100 removed per request). The collection keeps its ID. Before,
  `refresh` imported again, which only adds, so works that no longer
  matched stayed in the collection.
- `pro_collection(refresh = TRUE)` takes over a collection of the same
  name (ignoring case) that is not recorded in `project_folder`,
  e.g. after the local folder was deleted or on another machine: same
  ID, members synced, folder written again. Without `refresh` it still
  stops, and the message now mentions `refresh = TRUE`.
- `pro_collection(refresh = TRUE)` with a **changed** query keeps the
  collection and its ID and syncs the members to the new query. Before,
  a changed query always deleted the collection and created a new one
  with a new ID. Without `refresh`, a changed query still re-creates it.
- The list route (a list with `name`) also syncs the members instead of
  only adding: `_collection.json` records `added` and `removed`.

## openalexPro 0.17.0

- [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  gets `access`: `"shared_by_link"` lets anyone with the link or ID view
  the collection and filter by it, `"private"` unshares it. `"public"`
  is passed on, but only OpenAlex can set it for now (HTTP 403, and
  OpenAlex’s message points to `shared_by_link`). `NULL` (default)
  leaves the access as it is.
- [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md):
  the records of a single-query collection (`select` beyond `"id"`) are
  fetched with `corpus = "all"`. A collection filter alone returns only
  the core works, so expansion works (DataCite, Zenodo, repositories)
  were missing from `records/`. The member IDs were always complete. The
  examples and vignettes now set `corpus = "all"` when filtering by a
  collection (OQL: `works (all corpora) where ...`).
- [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  with a list of queries **and** a `name` creates one collection for the
  whole list. The queries are fetched with
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  (`select = "id"`, in parallel with `workers`) and the IDs added as
  members (`member_ids`, 10,000 per request, free). This is for long ID
  or DOI lists: OpenAlex refuses an import of more than 20,000
  characters of OQL (about 600 to 800 DOIs), and with 3,000 DOIs this
  route was about five times faster than one import per chunk, at the
  same credits. The queries are kept in `_parts.parquet`;
  `_collection.json` stays small. An interrupted run resumes the fetch.
  Without `name`, a list still gives one collection per element.
- A single query that is too long for an import now stops before
  anything is created, and says how to split it. Earlier versions failed
  only at the import.
- The documentation no longer says that imports have no length limit.
- Removed a commented-out template line with an emoji from
  `.onAttach()`; in a C/US-ASCII locale R warned that it could not be
  translated to UTF-8.

## openalexPro 0.16.0

- Citation: `citation("openalexPro")` now cites the package with its
  Zenodo DOI and, separately, the openalexPro ecosystem. Added
  `CITATION.cff` (GitHub “Cite this repository”) and `.zenodo.json`
  (Zenodo metadata, linking the related ecosystem packages). The
  author’s ORCID is in `DESCRIPTION`.

## openalexPro 0.15.0

- New
  [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md):
  turns queries from
  [`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
  into OpenAlex collections (server-side ID sets that can be reused as
  filters, `pro_query(collection = "col_...")`). OpenAlex runs the query
  (an import);
  [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  waits for it and records everything in
  `<project_folder>/<name>.collection/`: `_collection.json` (query,
  collection ID, member count, imports, credits), the OQL text, the
  member IDs as parquet (`select = "id"`, the default; the download is
  free) and, with more fields in `select`, the records. Running it again
  keeps the collection for the same query (`refresh = TRUE` imports
  again), re-creates it for a changed query, and brings the downloads in
  line with `select` (removed fields are dropped locally). A list of
  queries gives one collection per element. Collections need a personal
  OpenAlex API key.
- `via = "oqo"`: `sample` and `seed` are now translated by OpenAlex’s
  `/query` with the rest of the query. The workaround that took them out
  and put them back into the OQO is removed, since OpenAlex fixed the
  translator
  ([\#79](https://github.com/openalexPro/openalexPro/issues/79)).

## openalexPro 0.14.1

- License changed from GPL (\>= 2) to MIT.
- [`infer_json_schema()`](https://openalexpro.github.io/openalexPro/reference/infer_json_schema.md)
  (and with it the deprecated
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md))
  unified a column that was text in one file and a number in another to
  the number type (e.g. `VARCHAR` + `BIGINT` -\> `BIGINT`, `BOOLEAN` +
  `BIGINT` -\> `BIGINT`), so the text values could not be read with that
  schema. As documented, numeric widening now applies only when every
  type is numeric, otherwise the column becomes `VARCHAR`. A column that
  is null throughout one file (`JSON` in DuckDB) still takes the numeric
  type.
- [`infer_json_schema()`](https://openalexpro.github.io/openalexPro/reference/infer_json_schema.md)
  with `schema_cache_dir` stopped with “subscript out of bounds” when
  the last file failed, instead of reporting the failure and using the
  other files.

## openalexPro 0.14.0

- [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md),
  and with it the abstract column that
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  /
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  add with `enrich = TRUE`, failed with current DuckDB (“Deprecated
  lambda arrow (-\>) detected”); every conversion of works with
  abstracts stopped. The SQL now uses the `lambda x: ...` syntax.
- A list download no longer fails with “length(milestones) \> 0L is not
  TRUE” when a query’s last page is exactly full: OpenAlex then sends a
  cursor to an empty page, which advanced the progress bar by 0 – an
  error in progressr once the bar is complete
  (e.g. `pro_query(..., chunk_limit = 200)` with chunks of exactly 200
  records).
- With `delete_input = TRUE`,
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  no longer leaves the input JSON behind unnoticed when
  [`unlink()`](https://rdrr.io/r/base/unlink.html) fails silently
  (e.g. a file still held open): it retries once and then warns, naming
  files left behind.
- `via` now defaults to `"oqo"` in
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  and
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md):
  queries are translated once (free) into an OpenAlex Query Object and
  sent via POST – same results, validated before credits are spent, and
  more than 100 values per filter, so
  `pro_query(..., chunk_limit = 200)` works without further arguments.
  `via = "url"` gives the previous behaviour.
- [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  and
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  gain `hive_names`: the Hive partition keys for a list of queries, one
  per nesting level, e.g. `hive_names = c("topic", "year")` writes
  `topic=<name>/year=<name>/`. Default `NULL` keeps `query`, `query_l2`,
  … A query named `key=value` (e.g. `c("year=2020" = oql1)`) supplies
  its own key, so `year=2020/` is written instead of `query=year=2020/`.
- `pro_query(oql = , oqo = )` accept several queries: a character vector
  of OQL strings, or a list of OQOs, returns a named list of URLs (names
  from the input, else `query_1`, `query_2`, …) that
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  /
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  run in parallel, one subdirectory per query. A single query is
  unchanged.

## openalexPro 0.13.0

### `extract_doi()`: fewer truncated and false DOIs, new `lower`

- SICI DOIs ending in the check character `#` (`...>3.0.CO;2-#`) are no
  longer cut before the `#`.
- Percent-encoding is decoded first, also when encoded twice: `%5B` /
  `%5D` and `%255B` / `%255D` become `[` / `]`, and an encoded line
  break (`%0A`) ends the DOI. Such DOIs were cut at the first `%`, so
  the shortened DOI was the one looked up in OpenAlex.
- A DOI followed by an unfilled placeholder (`10.18461/ijfsd.v2i4.%x`,
  `10.37002/biobrasil.v%vi%i.798`) is no longer recognised. Its part
  before the `%` used to be returned as a valid DOI.
- A full stop or semicolon at the end is dropped as punctuation:
  `doi:10.1098/rstb.2016.0173.` gives `10.1098/rstb.2016.0173`.
- New argument `lower` (default `TRUE`): `lower = FALSE` keeps the upper
  and lower case of the input, e.g. to compare the cleaned DOI with the
  field it came from.

### A query with no results no longer fails to convert

[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
/
[`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
stopped with “Cannot extract field from expression”r.\*” because it is
not a struct” when a query matched no works: with `"results": []` DuckDB
has no record to infer the columns from. The columns now come from the
baseline schema of the entity named in the query record (`_query.json`),
and the output is a zero-row dataset with the usual columns, which
[`arrow::open_dataset()`](https://arrow.apache.org/docs/r/reference/open_dataset.html)
reads.

### Fewer, larger Parquet files: `compact_parquet`, `pro_compact_parquet()`

[`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
writes one Parquet file per API page (up to 200 records), so a large
query becomes thousands of small files, which are slow to read. New
argument `compact_parquet`
([`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md),
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md);
default `NULL` keeps one file per page, as before) and new function
[`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)
(for an existing dataset) combine each query’s page files into files of
up to that many records, e.g. `250000`. Records, columns and their order
do not change. For 1.1 million works, compaction took about 20 seconds;
afterwards aggregates and lookups by ID ran 35 to 50 times faster,
reading full records with DuckDB 4 times faster, and the dataset was 40%
smaller.

A compacted file holds whole consecutive pages and is named after them
(`results_pages_1-1250.parquet`). Files are written one at a time
(`.part`, record count checked, renamed, then the pages deleted), so an
interrupted compaction is completed by running it again, and
`resume = TRUE` never converts a compacted page again. A query that
cannot be compacted keeps its page files, with a warning.
[`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)
stops if an `openalexSnapshot` index (which points to files and row
numbers) exists next to the dataset.

### Resume in the middle of a query

`resume = TRUE` no longer fetches an interrupted query again from page
1: it continues after the last saved page. OpenAlex’s cursors are
positions in the sort order that do not expire (a cursor from May still
worked in October), but contain nothing about the query; so after each
page the exact query (the URL, or for `via = "oqo"` the OQO that ran)
and the cursor are written to `_paging.json`, with the time the cursor
was created, which the resume message reports. Anything that cannot be
trusted falls back to fetching the query again from page 1, with the
reason. Samples and semantic search still start again.

New argument
`inconsistency_on_resume = c("error", "warning", "ignore", "oldest", "newest")`
([`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)):
after a resume, duplicates (found exactly, by work ID) and missing
records (only as a net difference to OpenAlex’s current count) stop the
run by default; nothing is lost, and a rerun with another value applies
the choice without downloading again. `"oldest"` / `"newest"` remove the
other copy from its page file. The resume is recorded in `_query.json`.

### Readable query files for papers: `_query_oql.txt`, `_query_oql.html`

Next to `_query.json`, each downloaded query now gets its OQL –
OpenAlex’s readable rendering of the query that ran – as plain text (to
paste into a methods section) and as a self-contained HTML page with
highlighted keywords, OpenAlex IDs linked to their records, and the
exact OQO. Because OpenAlex’s rendering can be lossy in some details,
the OQL is translated back and compared: the files say whether it
reproduces the query exactly. Both use OpenAlex’s free `/query` endpoint
(two calls per query); if it is unreachable the download is unaffected
and the files are marked “not checked”. Both are copied into the Parquet
partition.

For a list of queries, `_queries_oql.txt` and `_queries_oql.html` at the
top of the output summarise all queries in list order – name, records,
whether the OQL is exact, the OQL – with totals, for a paper’s
supplement (queries skipped by `resume` included, failed ones listed as
not downloaded).

### Test recordings refreshed

All recorded API responses were re-recorded from the live API (with the
key sent as a header and masked). The snapshot differences were checked:
only data drift (counts, citations, one record with fewer locations) and
fields OpenAlex has added since spring (`study_designs`, `volume`,
`awards` details, `observed_orcids`, location `doi` / `listed_in`,
`meta.x_query`); no field was removed. The URL / OQO equivalence tests
passed again on the fresh data, and a
[`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md)
comparison was added. `inst/scripts/record_cassettes.R` now records all
tests even when snapshots fail (testthat stopped after 10 failures and
left later cassettes unrecorded, while reporting success) and stops if
any cassette is missing.

### Lossless queries: `via = "oqo"`, query record, cost, key as header

- **`via = "oqo"`**
  ([`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md),
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md);
  default `"url"`, unchanged): each query is translated once (free, with
  validation before any credits are spent) into an OpenAlex Query Object
  and sent via POST. Same results – a new test downloads the same
  queries both ways and compares the complete result sets. No URL length
  limit and more than 100 values per filter, so
  `pro_query(..., chunk_limit = 200)` fetches DOI and OpenAlex ID lists
  in about one request per chunk, still in parallel. Single records stay
  GET.
- **`_query.json`** per query records the URL, how it was sent, the
  query as OpenAlex ran it (OQL, OQO), records, requests, credits, cost
  and time; it is copied into the Parquet partition, so it survives
  `delete_input`.
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  reports the total cost.
- **The API key is sent as an `Authorization: Bearer` header**, never in
  the URL, so it no longer appears in URLs, logs, error messages or
  recorded test responses.
- With `via = "url"`, a filter with more than 100 values now stops
  before sending (OpenAlex rejects it), suggesting `chunk_limit` or
  `via = "oqo"`.

### OQL and OQO queries

[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
gains `oql` and `oqo` (both default `NULL`, behaviour unchanged) for
OpenAlex’s query language and its JSON form, which express what the
classic filter syntax cannot, such as nested `and` / `or` conditions:

``` r

pro_query(oql = "works where year >= (2020) and (title has (coral) or title has (reef))")
pro_query(oqo = list(get_rows = "works",
                     filter_rows = list(list(column_id = "publication_year", value = 2020))))
```

The URL targets the API root and runs through
[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
[`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md)
and
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
unchanged. Entity, conditions, grouping, `sample` and `corpus` belong
inside the query; combining it with `entity`, `id`, `doi`, search
arguments, `group_by` or filters is an error, because OpenAlex would
silently ignore them. `select` and `options` are passed alongside. An
invalid query fails with OpenAlex’s parse error and position.

[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
now detects grouped results from the response (`meta$groups_count`)
instead of looking for `group_by=` in the URL, so grouping inside an OQL
/ OQO query is saved and converted correctly.

### `pro_fetch()` gains `download_workers`

Downloading is limited by the API, converting by CPU and memory, so the
best number of workers differs.
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
used `workers` for both steps. `download_workers` (default `workers`, so
existing calls are unchanged) now sets the download workers separately;
`workers` sets the conversion workers.

### Download robustness: failing queries, paging parameters, semantic search

- **A failing query no longer stops a list download.** With a list of
  queries, an error in one (e.g. HTTP 404 for an ID that does not exist)
  aborted the whole run. Now the other queries complete, and one error
  at the end names each failed query with OpenAlex’s reason. Failed
  queries keep their `00_in.progress` marker, so `resume = TRUE` fetches
  only those again.
- **Semantic search works with
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  /
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md).**
  The download always added `cursor=*`, which OpenAlex rejects for
  semantic search (HTTP 400). Semantic search is now fetched as its
  single page of at most 50 results.
- **Paging parameters are no longer silently overwritten.** A `per_page`
  in the query (1–200) is kept; `page` and `cursor` are replaced by
  cursor paging with a warning (OpenAlex rejects `page` together with
  `cursor`). Without them, paging is unchanged (`per_page = 200`,
  cursor).
- **`pro_request_parquet(workers = NULL)` is sequential, as
  documented.** It ran under whatever `future` plan the user had set, so
  a parallel plan converted in parallel with a single worker’s memory
  budget and all cores per process. `workers` now alone decides; the
  user’s plan is restored.
- **Samples larger than one page are downloaded completely.** OpenAlex
  ends cursor paging of a `sample` after the first page, so
  `options = list(sample = 1000)` silently gave only 200 records. A
  sample is now paged by page number, up to OpenAlex’s maximum of
  10,000. Paging a sample needs a `seed`; if none is given, one is
  chosen and reported in a message so the same sample can be fetched
  again. Samples that fit in one page are unchanged.
- **Grouped and list results in one conversion** stopped with “Mixed
  entity types found”. The error now names the queries of each kind and
  how to convert them separately; the JSON files are kept.

### Filter and select validation per entity

[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
checked filter names and `select` fields against the lists for
**works**, whatever the entity, so valid entity-specific names were
rejected before reaching OpenAlex –
e.g. `pro_query(entity = "institutions", country_code = "US")` or
`select = "orcid"` for authors. Refreshing with `update = TRUE` did not
help, as it fetched the works list again.

[`opt_filter_names()`](https://openalexpro.github.io/openalexPro/reference/opt_filter_names.md)
and
[`opt_select_fields()`](https://openalexpro.github.io/openalexPro/reference/opt_select_fields.md)
gain an `entity` argument (default `"works"`, so existing calls are
unchanged) and cache one list per entity;
[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
validates against the queried entity’s lists. The lists come from
OpenAlex’s error message for an invalid name, which costs no credits. An
entity without a list (the retired `"venues"`) skips validation and lets
OpenAlex answer.

Parsing that message also dropped the first name of every list (e.g. the
`abstract.search` filter, and `id`, which was patched back in by hand)
and left a trailing period on the last select field (`"created_date."`);
both are fixed.

An argument of the functions that send a query, given to
[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
by mistake (e.g. `pro_query(doi = dois, via = "oqo")`), was taken as a
filter and failed with “Invalid filter name(s): via”. It now says where
it belongs: “`via` is an argument of pro_fetch(), pro_request(),
pro_count()”, with an example.

### Documentation brought up to date

- **API key name:** the vignettes, `CLAUDE.md` and the message of
  [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  told users to set `openalexPro.apikey`, which `pro_api_key()` never
  reads – a key set that way was silently ignored. The correct name is
  the environment variable `openalexPro.api_key` (or the option
  `openalexPro$api_key`), as the README already said.
- **Search syntax:** wildcards (`microbio*`) and fuzzy terms work only
  with `search.exact`; the stemmed `search` rejects wildcards with
  HTTP 400. All three search types cost \$0.001 per call (the vignette
  said \$0.0001), and semantic search does not require an API key.
- **Entities:** `sources`, `topics` and `locations` replace `venues` and
  `concepts` in the examples; `topics.id` replaces `concepts.id`.
- **Corpus:** the deprecated `include_xpac` / `is_xpac` controls are
  replaced by the `corpus` parameter (`"core"`, `"all"`, `"expansion"`);
  combining them is an error at OpenAlex.
- **Pipeline:** README, vignettes and diagrams describe
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  instead of the deprecated JSONL pipeline, and
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  no longer appears to write JSONL files. New sections cover OQL / OQO,
  `resume`, error handling and budgets; `inst/errorcodes.qmd` is
  rewritten (the “polite pool” no longer exists).
- Links point to the current OpenAlex documentation at
  `help.openalex.org`.
- The `pro_request` vignette documents
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  (signature, schema inference, failure handling, `resume`) instead of
  the deprecated JSONL functions, which are reduced to a pointer to
  their help pages.
- The snapshot vignettes install `openalexSnapshot` from r-universe (it
  is available there) and no longer claim that error-raising stubs
  exist.
- `DESCRIPTION` has a real `Description`, and `jsonlite` moves from
  Suggests to Imports: `pro_query(oqo = <list>)` and every JSON response
  parse need it, and httr2 does not import it.
- Six Mermaid diagrams in the `pro_query` and `pro_request` vignettes
  showed “Syntax error” (unquoted labels containing `()` or `"`); they
  render again.

### `delete_input` no longer deletes pages that failed to convert

With `on_error = "warn"` or `"ignore"`,
`pro_request_parquet(delete_input = TRUE)` deleted the JSON input even
when some files had failed – the only copy of those pages – so
`resume = TRUE` could not recover them. The input is now kept unless
every file converted.

### Downloads survive network failures and stalls

`api_call()` retried only on HTTP 429/5xx. A dropped connection or curl
error aborted the whole leaf, and a stalled transfer could hang a worker
forever. Network failures are now retried with the same backoff, and a
transfer below 1 byte/s for 120 s is aborted and retried. Requires
`httr2 >= 1.0.0`.

### `resume` works for a single URL, and in `pro_fetch()`

`pro_request(resume = TRUE)` was silently ignored for a single URL and
failed with “Directory exists”. A single URL is now treated as one leaf.
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
gains `resume` (default `FALSE`, behaviour unchanged), which completes
an interrupted download and conversion and returns a finished run
unchanged.

### No count request per query before a parallel download

To size its progress bar,
[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
with a list of queries first sent a count request for every leaf, one
after another, before downloading anything. For a chunked DOI / ID list
(one page per leaf) that doubled the requests and their cost. Progress
now counts leaves, each advancing in fractions as its pages arrive, with
no extra requests.

### Clearer API errors, and no pointless retries on an exhausted budget

A 4xx error now includes OpenAlex’s own explanation (e.g. which filter
name is invalid) instead of only “HTTP 400 Bad Request”. A 429 caused by
the daily budget – used up (`X-RateLimit-Remaining` at zero), or a query
refused as costing more than is left (`"error": "not_enough_credits"`) –
fails immediately and says when the budget resets, instead of backing
off for about 17 minutes before failing. `verbose = TRUE` no longer
prints the API key as part of the URL.

[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
no longer fetches the list of valid `select` fields when no `select` is
given, saving a request per session.

### `pro_query()` knows the current entities

`entity` now also accepts `"sources"`, `"topics"` and `"locations"`.
`"venues"` and `"concepts"` (replaced by sources and topics in OpenAlex)
are kept for compatibility. The default is still `"works"`.

### Better load balancing for parallel downloads

[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
with a list of queries pre-split the leaves into one block per worker,
so a worker that drew the large leaves ran on while the others sat idle.
Each leaf is now dispatched to the next free worker.

## openalexPro 0.12.1

### The startup banner pointed at the old r-universe

`.onAttach()` printed `https://rkrug.r-universe.dev/openalexPro`. The
package has been distributed from `https://openalexpro.r-universe.dev`
since the move to the openalexPro organisation – and `DESCRIPTION`’s
`Additional_repositories` already said so – so the one URL every user
saw on every
[`library(openalexPro)`](https://github.com/openalexPro/openalexPro) was
the one that was wrong.

Also tidies two typos in the same banner (`functions definitions`, and a
space before a comma).

## openalexPro 0.12.0

### Breaking: `pro_request_parquet()` no longer hides conversion failures

A JSON file that failed to convert was caught,
[`message()`](https://rdrr.io/r/base/message.html)d only when `verbose`,
and the run then reported success anyway. The page was simply absent
from the resulting corpus:
[`read_corpus()`](https://openalexpro.github.io/openalexPro/reference/read_corpus.md)
worked, nothing warned, and every downstream count was quietly wrong. On
a large run under memory pressure this is worse than a crash, because a
crash at least announces itself.

Failures are now collected, retried once sequentially with the full
memory budget (per-file peak memory varies with how large and nested a
page is, so sizing the per-worker limit for the worst file would
throttle all of them), and whatever still fails is reported according to
the new `on_error` argument: `"error"` (default) stops and names the
files, `"warn"` warns and returns, `"ignore"` restores the old silence.

**This will stop runs that previously appeared to succeed.** That is the
point. Pass `on_error = "warn"` for the closest thing to the old
behaviour, but visible.

Each file is now written to a `.part` sidecar and renamed on success. A
parquet footer is written last, so a worker killed mid-`COPY` used to
leave a file that looked plausible to
[`file.exists()`](https://rdrr.io/r/base/files.html) but could not be
read.

### DuckDB connections are configured rather than left at their defaults

New internal `.pro_con()` factory, mirroring
`openalexSnapshot:::.oas_con()`. Every connection in the package now
goes through it, including the schema inference pass and
`convert_json_to_parquet()`.

This matters most inside `future` workers. Each worker used to open a
bare `dbConnect(duckdb::duckdb())`, which means:

- a `memory_limit` of ~80% of system RAM **per worker** – so N workers
  promised 0.8 x N of the machine, and
- a `temp_directory` of `.tmp` *relative to the working directory*,
  shared by every worker, which is the colliding-spill-file corruption
  openalexSnapshot documents in `build_citation_index()`.

Workers now get a per-worker memory budget derived from physical RAM and
the worker count, `threads = 1` (the processes already saturate the
machine), and a private spill directory under
[`tempdir()`](https://rdrr.io/r/base/tempfile.html). `memory_limit` and
`retry_memory_limit` are exposed for callers who want to set them
directly.

Physical RAM is derived without a new dependency or platform code: a
bare DuckDB connection’s own `memory_limit` is 80% of it.

### `resume` for both request functions

`pro_request(resume = TRUE)` refetches only the leaf queries that did
not complete, using the `00_in.progress` sentinel each leaf directory
already carried and which nothing previously read.
`pro_request_parquet(resume = TRUE)` converts only the files that are
not already present – trustworthy because of the `.part`-and-rename
change above.

Previously the only options were `overwrite = TRUE` (delete everything
and refetch) or `overwrite = FALSE` (hard error). There was no way to
continue an interrupted download.

## openalexPro 0.11.0

### Breaking changes

- **`build_corpus_index()` and `lookup_by_id()` are removed.** They had
  been left behind as stubs that raised “moved to the openalexSnapshot
  package”. That was actively harmful: an exported stub **masks** the
  real function whenever both packages are attached, so
  [`library(openalexSnapshot); library(openalexPro)`](https://rdrr.io/r/base/library.html)
  made the stub win and the call fail. Use
  `openalexSnapshot::build_corpus_index()` and
  `openalexSnapshot::lookup_by_id()`.

  [`id_block()`](https://openalexpro.github.io/openalexPro/reference/id_block.md)
  and
  [`read_corpus()`](https://openalexpro.github.io/openalexPro/reference/read_corpus.md)
  are unaffected and remain exported.

### Bug fixes

- [`extract_doi()`](https://openalexpro.github.io/openalexPro/reference/extract_doi.md)
  no longer truncates DOIs containing `<`, `>`, `[` or `]`. The
  character class excluded them, so a SICI-style DOI such as
  `10.1175/1520-0450(1963)002<0713:ooasds>2.0.co;2` matched only up to
  the first `<` and returned `10.1175/1520-0450(1963)002`. The truncated
  remainder then *passed* the normalisation whitelist, so the function
  returned a plausible-looking wrong DOI with no warning and no `NA` –
  silent corruption rather than a visible failure. Roughly 0.4% of
  OpenAlex works carry such DOIs (~1.4 million records).

  Both the match pattern and the normalisation whitelist now admit those
  characters. Note the fix required reordering rather than escaping: in
  a POSIX bracket expression a backslash is literal, so `]` must be the
  first character in the class and `-` the last.

  This also fixes `openalexConvert`’s `.normalize_doi()`, which
  delegates here and therefore emitted truncated DOIs into CSL-JSON
  output.

## openalexPro 0.10.4

### Internal / Code Quality

- [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  refactored into small internal helpers (`.prr_prepare_output`,
  `.prr_discover_jsons`, `.prr_infer_schema`, `.prr_apply_baseline`,
  `.prr_fix_json_types`, `.prr_output_paths`, `.prr_convert_one`) to
  drop cyclomatic complexity below the `goodpractice` threshold.
  Behaviour is unchanged.

- Added tests for `find_oas_binary()`, `run_oas()`,
  [`pro_validate_credentials()`](https://openalexpro.github.io/openalexPro/reference/pro_validate_credentials.md),
  `prepare_snapshot()`, and
  [`sample_parquet_n()`](https://openalexpro.github.io/openalexPro/reference/sample_parquet_n.md).
  Package test coverage rose from ~73% to ~80%.

- Tests that intentionally exercise the deprecated
  `pro_request_jsonl_R()` /
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
  pipeline now wrap those calls in
  [`suppressWarnings()`](https://rdrr.io/r/base/warning.html) to keep
  test output clean.

- Added a `.lintr` configuration setting `line_length_linter(100)`
  (modern tidyverse default) and reflowed remaining long lines in
  package code.

### New Features

- [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  gains a `schema` parameter (default `"auto"`) that uses pre-built
  field-type schemas — inferred from the complete OpenAlex snapshot — to
  resolve ambiguous DuckDB type inference on small API pages. This
  eliminates `VARCHAR[] → JSON` type-conflict errors when unioning
  parquet files from separate API calls (e.g. keypaper + cited + citing
  in a snowball search).

- New `oa_cache_schema()` function copies schemas from a snapshot
  metadata directory
  (e.g. `/Volumes/openalex/openalex-snapshot_metadata`) into the
  user-level cache so the correct types are available even when the
  volume is not mounted.

- Factory-default schemas for all 21 OpenAlex entity types are now
  bundled in `inst/extdata/schemata/` and used automatically when
  `schema = "auto"`, so the feature works out-of-the-box without any
  manual cache population.

### Bug Fixes

- [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md)
  now casts `abstract_inverted_index` through JSON
  (`::JSON::MAP(VARCHAR, BIGINT[])`) before calling `map_entries()`.
  This fixes abstract reconstruction when DuckDB infers the column as
  `STRUCT` (which happens when a sampled API page contains no
  duplicate-cased keys) rather than `MAP`. The expression now handles
  `STRUCT`, `MAP`, and `VARCHAR` inputs uniformly (#XXX).

- [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  now overrides the inferred DuckDB type of `abstract_inverted_index` to
  `MAP(VARCHAR, BIGINT[])` when building the paginated `read_json`
  schema, so the fix applies even before the abstract SQL runs.

### Breaking Changes

- `snapshot_to_parquet()`, `build_corpus_index()`, and `lookup_by_id()`
  have moved to the **openalexSnapshot** package. Calling them in
  `openalexPro` now raises an informative error. Their `_R` variants
  have been removed entirely.

- `pro_request_parquet_R()` and `pro_fetch_R()` removed.
  [`pro_request_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_parquet.md)
  and
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  are now the single pure-R/DuckDB implementations.

### Internal Changes

- [`oa_works_abstract_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_abstract_sql.md),
  [`oa_works_citation_sql()`](https://openalexpro.github.io/openalexPro/reference/oa_works_citation_sql.md),
  and
  [`oa_normalize_duckdb_type()`](https://openalexpro.github.io/openalexPro/reference/oa_normalize_duckdb_type.md)
  are now implemented in R (behaviour unchanged).

## openalexPro 0.9.0

### New Features

- **[`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)**
  — query your OpenAlex API rate-limit status (daily budget, used,
  remaining, prepaid balance, reset time, per-endpoint costs). Returns a
  list invisibly; prints a formatted summary when `verbose = TRUE`.

- New debug option `openalexPro.ratelimit_check`: when set to `TRUE` via
  `options(openalexPro.ratelimit_check = TRUE)`, every API call prints
  the current rate-limit status (budget, usage, remaining, reset time)
  as a message before the request is sent. Internally handled in
  `api_call()` using `pro_rate_limit_status(verbose = TRUE)`. A
  recursion guard temporarily disables the option during the nested
  rate-limit request.

## openalexPro 0.8.1

### Bug Fixes

- [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  list method now respects the `overwrite` parameter. Previously, when
  `query_url` was a list, the top-level `output` directory was neither
  checked nor deleted regardless of `overwrite`. It now errors if the
  directory exists and `overwrite = FALSE`, and deletes it upfront if
  `overwrite = TRUE`.

- [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  now deletes all three subdirectories (`json`, `jsonl`, `parquet`)
  upfront before the pipeline starts when `overwrite = TRUE`, rather
  than delegating deletion to each sub-function individually. If any of
  the subdirectories exist and `overwrite = FALSE`, the function now
  errors immediately with a clear message listing which directories
  already exist.

## openalexPro 0.8.0

### New Features

- [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_request_jsonl()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl.md),
  and
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
  now accept **nested lists** of query URLs. Each nesting level is
  preserved as a subdirectory in the output, and the parquet stage
  converts directory depth into hive-style partition keys: depth 1 →
  `query=<name>`, depth 2 → `query_l2=<name>`, depth 3 →
  `query_l3=<name>`, etc. The resulting dataset is readable with
  [`arrow::open_dataset()`](https://arrow.apache.org/docs/r/reference/open_dataset.html)
  and the partition columns appear as regular columns.
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  inherits this behaviour automatically. A new internal helper
  `collect_leaf_queries()` performs the recursive list flattening.

## openalexPro 0.7.0

### Breaking Changes

- `snapshot_to_parquet()` has a new signature. The old `snapshot_dir`
  and `parquet_dir` parameters are replaced by a single `root_dir`
  parameter that matches the directory layout used by the companion
  `openalex-snapshot` binary. The function now delegates to the binary
  rather than performing conversion in R. **Migration:** replace
  `snapshot_to_parquet(snapshot_dir = "...", parquet_dir = "...")` with
  `snapshot_to_parquet(root_dir = "...")`.

- `build_corpus_index()` has a new signature. The old `corpus_dir`
  parameter is replaced by `root_dir`. The function now delegates to the
  `openalex-snapshot` binary. **Migration:** replace
  `build_corpus_index(corpus_dir = "...")` with
  `build_corpus_index(root_dir = "...")`.

- `lookup_by_id()` has a new signature. The old `index_file` and
  `output` parameters are replaced by `root_dir` and `project_dir`
  (consistent with the project-folder convention used by
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  and
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)).
  The function now delegates to the `openalex-snapshot` binary.
  **Migration:** replace
  `lookup_by_id(index_file = "...", output = "...")` with
  `lookup_by_id(root_dir = "...", project_dir = "...")`.

### New Features

- Pure-R / DuckDB fallback variants are now exported as separate
  functions:

  - `snapshot_to_parquet_R()` — original R implementation of snapshot
    conversion (uses DuckDB + arrow, no external binary required)
  - `build_corpus_index_R()` — original R implementation of index
    building
  - `lookup_by_id_R()` — original R implementation of ID-based record
    lookup

  These retain the original parameter names and are useful when the
  `openalex-snapshot` binary is unavailable.

- `find_oas_binary()` and `run_oas()` are exported internal helpers for
  resolving and invoking the `openalex-snapshot` binary. They support:

  1.  Explicit `oas_bin` argument
  2.  `options(openalexPro.oas_bin = "/path/to/binary")`
  3.  PATH search via `Sys.which("openalex-snapshot")`

- `inst/Makefile.snapshot` updated to use the `openalex-snapshot` binary
  directly (replacing `Rscript` invocations of the now-renamed R
  functions).

## openalexPro 0.6.1

### Bug Fixes

- Manual add the `id` field to the `opt_select_names()` as it is missing
  from the returned list from OpenAlex

### Changes

- Normalized `api_key` handling across API-calling functions:
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md),
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md),
  and
  [`pro_download_content()`](https://openalexpro.github.io/openalexPro/reference/pro_download_content.md)
  now accept `api_key = NULL` or `api_key = ""`. In that case, requests
  are sent without an API key (subject to OpenAlex’s unauthenticated
  limits).

- Added explicit `api_key` type validation in API-calling functions.
  Accepted inputs are now limited to `NULL` or a length-1 character
  string.

- Updated
  [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  to handle `api_key = NULL` safely (informational message + `FALSE`
  return), and aligned documentation.

### Testing and Tooling

- Added opt-in live API contract tests
  (`tests/testthat/test-900-live_api_contracts.R`) gated by
  `OPENALEXPRO_LIVE_TESTS=true` and a non-dummy `openalexPro.apikey`.

- Added `inst/scripts/record_cassettes.R` and recording safeguards to
  prevent accidental re-recording with invalid credentials.

- Reduced warning noise in test runs by cleaning up deprecated-search
  warning handling and removing unused cassette hooks.

## openalexPro 0.6.0

### New Features

- Added
  [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  to query the OpenAlex rate-limit endpoint (`GET /rate-limit`). Returns
  the full rate-limit JSON invisibly (daily budget, used, remaining,
  prepaid balance, per-endpoint costs, reset time). Prints a
  human-readable summary via
  [`message()`](https://rdrr.io/r/base/message.html) when
  `verbose = TRUE` (the default). Returns `FALSE` for a missing or
  invalid API key, and `NULL` on a network error, so callers can
  distinguish auth problems from transient failures.

- [`pro_validate_credentials()`](https://openalexpro.github.io/openalexPro/reference/pro_validate_credentials.md)
  refactored to use
  [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  internally instead of making a separate
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md)
  request. Behaviour and return value are unchanged.

- Added
  [`pro_download_content()`](https://openalexpro.github.io/openalexPro/reference/pro_download_content.md)
  to download full-text PDFs (`format = "pdf"`) or TEI XML
  (`format = "grobid-xml"`) from the OpenAlex content endpoint
  (`content.openalex.org`). Accepts a vector of work IDs, supports
  parallel downloads via `workers`, and returns a data frame with
  per-file status (`"ok"` / `"not_found"` / `"error"`). Note: content
  downloads cost \$0.01 per file.

- Added `search.exact` and `search.semantic` parameters to
  [`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md),
  matching the new OpenAlex search API:

  - `search.exact`: searches without stemming or stop-word removal;
    supports boolean operators, quoted phrases, proximity (`~N`), and
    wildcards.
  - `search.semantic`: AI embedding-based search that matches by
    conceptual meaning rather than keywords (max 50 results, max 1
    req/sec).
  - `search`: now documented to support the full boolean/phrase/wildcard
    syntax in addition to its existing stemmed matching.

- Exported
  [`infer_json_schema()`](https://openalexpro.github.io/openalexPro/reference/infer_json_schema.md)
  for direct use. Infers a unified DuckDB columns clause from a set of
  JSON/NDJSON files via per-file `DESCRIBE` queries with type-widening
  and optional two-level disk caching (`schema_cache_dir`).

### Internal Changes

- [`pro_rate_limit_status()`](https://openalexpro.github.io/openalexPro/reference/pro_rate_limit_status.md)
  and
  [`pro_download_content()`](https://openalexpro.github.io/openalexPro/reference/pro_download_content.md)
  now route their HTTP requests through the internal `api_call()`
  helper, unifying retry logic and error handling across all real API
  call sites.
  [`suppressMessages()`](https://rdrr.io/r/base/message.html) is used to
  suppress `api_call()`’s internal logging so each function emits its
  own user-facing messages.
  [`pro_download_content()`](https://openalexpro.github.io/openalexPro/reference/pro_download_content.md)
  now also sends a `User-Agent` header (previously omitted).

### Deprecations

- Filter arguments with a `.search` suffix
  (e.g. `title_and_abstract.search = "..."`) are deprecated by the
  OpenAlex API. They still work but now emit a warning. Use the `search`
  parameter of
  [`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
  instead: `pro_query(entity = "works", search = "your terms")`. See
  <https://developers.openalex.org/guides/searching> for details.

### Bug Fixes

- Fixed Windows path-normalization failures in `snapshot_to_parquet()`,
  `build_corpus_index()`, `lookup_by_id()`, and
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md).
  On Windows,
  [`normalizePath()`](https://rdrr.io/r/base/normalizePath.html) can
  return 8.3 short names (e.g. `RUNNER~1`) for
  [`tempdir()`](https://rdrr.io/r/base/tempfile.html)-derived paths
  while [`list.files()`](https://rdrr.io/r/base/list.files.html) and
  DuckDB resolve to long names (`runneradmin`). Resume detection in
  `snapshot_to_parquet()` used `%in%` on paths with mixed separators
  (`\` vs `/`), causing already-converted files to be reconverted.
  `build_corpus_index()` embedded `snapshot_dir` (with `\`) inside a
  DuckDB `regexp_replace` pattern, which never matched — so the full
  absolute path was stored in the index and later doubled by
  `lookup_by_id()`.
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
  used `normalizePath` string comparison to detect subdirectories, which
  always failed, placing every output file in a spurious
  `query=<dirname>` subdirectory.

  Fixes: (1) normalize separators to `/` with `gsub("\\\\", "/", ...)`
  on both sides of `%in%` comparisons; (2) compute relative paths in R
  using path-depth counting (`strsplit(path, "/")` then indexed
  extraction) rather than string-matching absolute paths — immune to 8.3
  vs long-name differences;

  3.  pass the relative path as a SQL literal in `build_corpus_index()`
      instead of computing it inside DuckDB with a regex.

### Changes

- Schema cache per-file CSVs renamed from `%06d_<basename>.schema.csv`
  to `<update_date>_<part_name>.csv` (e.g. `2024-01-15_part_001.csv`),
  making each cache file directly traceable to its source `.gz`.

### Breaking Changes

- Removed `mailto` parameter from all API functions
  ([`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md),
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md),
  [`pro_validate_credentials()`](https://openalexpro.github.io/openalexPro/reference/pro_validate_credentials.md)).
  OpenAlex no longer uses email addresses for polite-pool access.
- `api_key` handling was tightened in 0.6.0 for
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md),
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md),
  and
  [`pro_count()`](https://openalexpro.github.io/openalexPro/reference/pro_count.md).  
  Note: this was later relaxed again in development; current development
  allows `api_key = NULL` / `""` and runs in unauthenticated mode.
- Simplified User-Agent string from
  `openalexPro v[VERSION] (mailto:[EMAIL])` to `openalexPro/[VERSION]`.

## openalexPro 0.5.0

### New Features

#### Snapshot Handling

- Added `prepare_snapshot()` function for setting up a directory with
  Makefile and documentation for managing OpenAlex snapshots.
- Added `Makefile.snapshot` in `inst/` for automating snapshot download,
  conversion, and indexing. Includes targets for `snapshot`, `parquet`,
  `parquet_index`, and automatic renaming of existing data with release
  dates.
- Added `snapshot_to_parquet()` function for converting OpenAlex
  snapshot NDJSON files to Parquet format using DuckDB. Processes each
  `.gz` file individually with per-file resume support. Supports
  parallel processing via `workers` (using `future_lapply()`) and
  unified schema inference via `sample_size`.
- Added `build_corpus_index()` function for creating memory-efficient
  Parquet indexes for fast ID lookups. Handles 300M+ records by
  processing parquet files individually, with optional parallelization
  via `workers` and progress reporting via `progressr`. The index file
  is auto-named and placed alongside the corpus directory.
- Added `lookup_by_id()` function for fast record retrieval from a
  parquet corpus using pre-built indexes. Uses Arrow for index filtering
  with automatic ID normalization. Supports parallel reads via `workers`
  and streaming to parquet via `output` for millions of IDs without
  loading into memory.
- Added `snapshot_filter_ids()` function for filtering snapshot data by
  ID lists.
- Added
  [`id_block()`](https://openalexpro.github.io/openalexPro/reference/id_block.md)
  helper function for computing ID block partitions.

### Documentation

- Added `snapshot.qmd` vignette with comprehensive guide on downloading,
  converting, and querying OpenAlex snapshots locally.

### Changes

- Refactored `snapshot_to_parquet()` to process each `.gz` file
  individually instead of all at once. This reduces memory usage,
  enables per-file resume on interruption, and shows progress with ETA.
  The `workers` parameter now controls parallel `future` workers instead
  of DuckDB threads. Added `sample_size` parameter for schema inference.
- Extracted
  [`infer_json_schema()`](https://openalexpro.github.io/openalexPro/reference/infer_json_schema.md)
  and `convert_json_to_parquet()` internal helpers, shared by both
  `snapshot_to_parquet()` and
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md).
- Refactored
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
  to per-file conversion with `future_lapply()` parallelization. Removes
  hive partitioning by `page`; subfolder structure is preserved
  directly. Added `workers` parameter. Removed `progress` parameter
  (replaced by `progressr`).

### Bug Fixes

- Fixed vignette parse errors in `pro_query.qmd` (malformed code block
  closings).
- Fixed out-of-memory crash in `snapshot_to_parquet()` when
  `sample_size` exceeded the number of available files
  (e.g. `sample_size = 10000` with 1981 works files). Schema inference
  now processes one file at a time instead of a single bulk DuckDB
  query.
- Fixed `duplicate key "as"` crash when converting the `works` dataset.
  `abstract_inverted_index` is now stored as `VARCHAR` (raw JSON string)
  rather than a `STRUCT`. DuckDB folds struct field names to lowercase,
  causing a collision between the valid JSON keys `"as"` and `"As"` in
  this field. Storing as `VARCHAR` avoids struct parsing entirely and
  preserves the data. Parse individual values with
  [`jsonlite::fromJSON()`](https://rdrr.io/pkg/jsonlite/man/fromJSON.html)
  when needed.
- Fixed DuckDB temp file IO errors during `snapshot_to_parquet()` by
  exposing a `TEMP_DIR` variable in `Makefile.snapshot` (default
  `/tmp`).

### Changes

- `snapshot_to_parquet()` schema inference now runs one DuckDB
  `DESCRIBE` per file instead of a single query across all sampled
  files. Results are cached in `<parquet_ds>/.schema_cache/`: per-file
  CSVs (`<update_date>_<part_name>.csv`) enable mid-run resume; a
  unified `unified_schema.csv` is loaded on subsequent runs to skip
  inference entirely. Delete `unified_schema.csv` to force re-inference.

### Tests

- Added comprehensive tests for `snapshot_to_parquet()`,
  `build_corpus_index()`, and `lookup_by_id()`.
- Added tests for schema caching, unified schema reuse, and works
  `abstract_inverted_index` VARCHAR round-trip.

## openalexPro v0.4.2

### Breaking Changes

- removal of `load_sql_file()` function as not needed anymore

### Documentation

- Update from vignettes and adding of new ones
- Update of README.md

### Tests

- Remove need in tests for openalexR

## openalexPro 0.4.1

- Standardised progressbar handling
- Changed default pages from 1,000 to 10,000
- Refactored `pro_query` and removed `multiple_ids` argument using
  Claude and expanded tests and added vignette.
- Added creation of `00_completed` in output directory of `json`,
  `jsonl` and `parquet` folders upon successful completion
- Changed api key and email handling. Removed oap_mail()\_ and
  oap_apikey() and simplified handling of api key and email to only use
  environmental variables `openalexPro.email` and `openalexPro.apikey`
- Added unified schema inference to
  [`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
  to prevent schema conflicts when reading combined Parquet datasets.
  New `sample_size` parameter controls schema inference sampling. This
  fixes “Unsupported cast from string to struct” errors when fields have
  different types across JSONL files (e.g., `apc_paid` being `null` in
  some files and a struct in others).
- Removed `harmonize_parquet_schemata()` as it is no longer needed with
  the new unified schema inference.
- Increased default n umber of pages to be read by `request_json()` from
  1000 to 10000 to allow the initially planned 2,000,000 work download.

## openalexPro 0.4.0

- CI and coverage tweaks for CRAN readiness.

- splitting snowball functionality into openalexSnowball

## openalexPro 0.3.1

- Added
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  with `project_folder` support for structured outputs.
- Added progress reporting and parallelization for
  [`pro_request_jsonl()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl.md).
- Added
  [`sample_parquet_n()`](https://openalexpro.github.io/openalexPro/reference/sample_parquet_n.md)
  random sampling utilities with `select` support.
- Improved `count_only` output to return a data frame with an error
  column.

## openalexPro 0.3.0

- Added `count_only` support for
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
  and related helpers.
- Added DOI handling improvements and API call fixes.

## openalexPro 0.2.0

- Introduced
  [`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
  as the package-native query builder with chunking.
- Added snowball search utilities and citation edge extraction workflow.
- Expanded conversion pipeline tests and VCR-based API fixtures.
- Added
  [`extract_doi()`](https://openalexpro.github.io/openalexPro/reference/extract_doi.md)
  helpers and compatibility reporting artifacts.
