# Convert JSON files from pro_request() directly to Apache Parquet

Single-step replacement for the two-step
[`pro_request_jsonl()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl.md) +
[`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
pipeline. Reads the JSON files written by
[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
and converts each one to a Parquet file using DuckDB, with no
intermediate JSONL on disk.

## Usage

``` r
pro_request_parquet(
  input_json = NULL,
  output = NULL,
  add_columns = list(),
  overwrite = FALSE,
  verbose = TRUE,
  progress = TRUE,
  delete_input = FALSE,
  sample_size = 1000,
  workers = NULL,
  enrich = TRUE,
  schema = "auto",
  resume = FALSE,
  on_error = c("error", "warn", "ignore"),
  memory_limit = NULL,
  retry_memory_limit = NULL,
  compact_parquet = NULL,
  hive_names = NULL
)
```

## Arguments

- input_json:

  Directory of JSON files returned by
  [`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md).

- output:

  Output directory for the Parquet dataset.

- add_columns:

  Named list of scalar constant columns to embed in every output record
  (e.g. `list(oapro_topic = "coral reefs")`). Values are embedded as SQL
  string literals; only character scalars are supported. Names should
  start with `oapro_`, the registered prefix of openalexPro for extra
  columns; other names give a warning (and break the ecosystem standard,
  which also reserves `query`, `query_l2`, ... for the partitions).

- overwrite:

  Logical. Overwrite `output` if it already exists. Default `FALSE`.

- verbose:

  Logical. Show progress messages. Default `TRUE`.

- progress:

  Logical. Show a progress bar. Default `TRUE`.

- delete_input:

  Logical. Delete `input_json` after a successful conversion. If any
  file failed to convert, `input_json` is kept so the run can be
  completed with `resume = TRUE`. Default `FALSE`.

- sample_size:

  Integer. Number of records per file passed to DuckDB's `sample_size`
  option during schema inference. Use `-1` to read all records (accurate
  but slow for large files). Default `1000`.

- workers:

  Integer. Number of parallel workers. `NULL` or `1` runs sequentially.
  Default `NULL`.

- enrich:

  Logical. When `TRUE` (the default) and the inferred schema contains
  `abstract_inverted_index` / `authorships` / `publication_year`, add
  `abstract` and `citation` computed columns.

- schema:

  Controls use of a pre-built baseline schema for type resolution.
  Possible values:

  `"auto"` (default)

  :   Auto-detect the OpenAlex entity type from the inferred columns,
      then load the matching schema from the user cache (populated by
      [`oa_schema`](https://openalexpro.github.io/openalexPro/reference/oa_schema.md)`(update = TRUE)`)
      or the schemas bundled with the package. For each column where
      DuckDB runtime inference produced the ambiguous `JSON` fallback
      type, the baseline type is used instead. Falls back silently to
      runtime-only inference when the entity cannot be detected or no
      schema is found.

  `"none"` or `NULL`

  :   Skip the baseline entirely; behaviour is identical to package
      versions before this feature was added.

  A file path

  :   Path to a CSV with columns `col_name` / `col_type`. Used directly
      as the baseline.

  A directory path

  :   Auto-detect entity, then look for `<entity>.csv` inside that
      directory.

- resume:

  Logical. When `TRUE`, keep an existing `output` and convert only the
  files that are not already there. Safe because each file is written to
  a `.part` sidecar and renamed only on success, so a present file is
  always complete. Default `FALSE`.

- on_error:

  How to handle files that still fail after the sequential retry:
  `"error"` (the default) stops and names them, `"warn"` warns and
  returns, `"ignore"` is silent.

  Before 0.12.0 failures were only
  [`message()`](https://rdrr.io/r/base/message.html)d when `verbose`,
  and the run reported success regardless – so a page that failed to
  convert went silently missing from the corpus. `"warn"` is the closest
  to that old behaviour, but visible.

- memory_limit:

  DuckDB `memory_limit` for each conversion worker. `NULL` (default)
  derives one from physical RAM and `workers`, rather than letting every
  worker claim DuckDB's default of 80% of the machine.

- retry_memory_limit:

  `memory_limit` for the sequential retry pass, where no workers
  compete. `NULL` (default) uses the whole budget.

- compact_parquet:

  `NULL` (default) keeps one Parquet file per API page. A number, e.g.
  `250000`, combines each query's page files into files of up to that
  many records once every file has converted – much faster to read. See
  [`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md).

- hive_names:

  Character vector of Hive partition keys, one per nesting level of a
  list of queries: `c("topic", "year")` writes
  `topic=<name>/year=<name>/`. `NULL` (default) uses `query` for the
  first level and `query_l2`, `query_l3`, ... below it; `NA` keeps the
  default of that level. A query named `key=value` (e.g. `"year=2020"`)
  supplies its own key, unless `hive_names` names one for that level.
  Keys must be unique and made of letters, digits and `_`. Use the same
  value when resuming, or the files are converted again. The ecosystem
  standard requires `query` as the first key: another first key (from
  `hive_names` or a top-level name `key=value`) gives a warning, and the
  dataset is written but not compliant.

## Value

Output directory path (invisibly).

## Details

For works entities the function detects the presence of
`abstract_inverted_index`, `authorships`, and `publication_year` in the
inferred schema and, when `enrich = TRUE` (the default), adds two
computed columns:

- **`abstract`** - plain text reconstructed from
  `abstract_inverted_index`.

- **`citation`** - `"Author (year)"` / `"A & B (year)"` /
  `"A et al. (year)"`.

## File format

[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
writes one JSON file per API page. For paginated queries each file has
the structure `{"results": [...], "meta": {...}}`. For group-by queries
the array field is `"group_by"`. For single-record lookups the file is a
bare JSON object. All three formats are handled automatically.

## Output layout

The output follows the openalexPro ecosystem standard
([STANDARD.md](https://github.com/openalexPro/openalexPro_Ecosystem/blob/main/STANDARD.md)).
The subdirectory structure of `input_json` is preserved, with
hive-partition naming (`query=<name>/`, `query_l2=<name>/`, ...) so that
Arrow/DuckDB can read the result as a partitioned dataset. A single
query (not a list) is written to `query=query/`. A `page` column is
added to each record with a value derived from the source filename (or
subdirectory for multi-query inputs).

For works, a successful conversion also writes

- `_dataset.json` in `output`: the writer, the id format and a
  fingerprint of the data, which changes only when the data change
  (track this file, not the folder, e.g. in `targets` pipelines);

- the link table `links/query=<name>/data.parquet` next to `output` (a
  sibling folder, `<project_folder>/links/` for
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)),
  one partition per query. It has no rows: citations stay in
  `referenced_works`.

While the conversion runs, `output` holds a file `_in.progress` (before
0.20.0: `00_in.progress`), removed when it completes.

With `compact_parquet`, the page files of each query are combined into
files of up to that many records after the conversion (see
[`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)).

## See also

[`pro_request()`](https://openalexpro.github.io/openalexPro/reference/pro_request.md)
to download the JSON files,
[`pro_compact_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_compact_parquet.md)
to compact an existing dataset,
[`pro_request_jsonl()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl.md)
and
[`pro_request_jsonl_parquet()`](https://openalexpro.github.io/openalexPro/reference/pro_request_jsonl_parquet.md)
for the older two-step pipeline (now deprecated).

## Examples

``` r
if (FALSE) { # \dontrun{
pro_request_parquet("my_project/json", "my_project/parquet",
                    compact_parquet = 250000)
} # }
```
