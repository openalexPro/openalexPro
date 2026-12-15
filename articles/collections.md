# Collections with `pro_collection()`

## What a collection is

An OpenAlex [collection](https://help.openalex.org/api/collections) is a
set of IDs (works, authors, sources, …) saved on OpenAlex’s servers
under your account. Once it exists, you can:

- filter by it in any later query:
  `pro_query(collection = "col_...", options = list(corpus = "all"))`.
  Other filters still apply, so you can ask for the open-access members,
  or for those published after a date. Without `corpus = "all"` only the
  *core* works of a works collection are returned (see [Core and
  expansion works](#core-and-expansion-works)).
- combine it with other collections through OQL, using AND, OR and NOT
  (see [Combining collections](#combining-collections) below).
- share it by link (`access = "shared_by_link"`, see
  [Sharing](#sharing)), and reuse it later without running the original
  query again.

[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
turns a query from
[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
into a collection. OpenAlex runs the query on its own servers (an
*import*), and
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
waits for the import and then downloads what `select` asks for. With the
default, that is only the member IDs.

## API keys

Collections need a **personal** OpenAlex API key. Organisation keys and
some older keys are refused with HTTP 401 on every collection call, even
when they work for queries.
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
then stops with a message saying so. Pass the personal key as `api_key`
(required).

The queries that fill a collection can run with another key,
`api_key_fetch`, for example one with a larger daily budget. By default
`api_key` comes from the keyring entry `API_openalex_collection` and
`api_key_fetch` from `API_openalex` (settings `collection_api_key` and
`api_key` of openalexEcosystemCore). Only the queries cost credits; the
collection calls are free. A private collection is visible only to its
owner’s key: a query that *filters* by it with another key gets HTTP
404. So records downloaded through the collection filter use `api_key`,
and so must your own later queries of a private collection.

``` r

key <- openalexEcosystemCore::eco_key("openalexPro", "collection_api_key") # the default
```

## Creating a collection

``` r

library(openalexPro)

q <- pro_query(search = "coral bleaching", publication_year = 2024)

f <- pro_collection(
  q,
  name = "coral bleaching 2024",
  project_folder = "proj",
  api_key = key
)
```

The progress shows each step:

    ✔ [coral bleaching 2024] validating query
    ✔ [coral bleaching 2024] creating collection
    ✔ [coral bleaching 2024] importing query
    ✔ [coral bleaching 2024] downloading member IDs
    ✔ [coral bleaching 2024] converting IDs to parquet

What happens, step by step:

1.  The query is checked first with OpenAlex’s free `/query`
    translation, so an invalid query stops before anything is created.
    Queries with `group_by` or `sample` cannot be imported and stop here
    too.
2.  The collection is created under `name`. A name can be up to 100
    characters and must be unique in your account.
3.  OpenAlex imports the query, and the progress bar follows it.
4.  The member IDs are downloaded as CSV and converted to parquet.

[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
returns the path of the collection folder.

## The collection folder

Each query gets its own folder, `<project_folder>/<name>.collection/`:

    proj/coral bleaching 2024.collection/
    ├── _collection.json        query, collection ID, members, imports, credits, select
    ├── _query_oql.txt          the query in readable OQL
    ├── _query.html
    ├── members/parquet/members.parquet   id, added_at
    └── records/                only when select asks for more than "id" (pro_fetch layout)

`_collection.json` records the same query information as
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
does (URL, OQL, OQO, record count, times and package version). It adds
the collection itself:

``` r

rec <- jsonlite::read_json(file.path(f, "_collection.json"))
rec$collection_id   # "col_..."
rec$member_count
rec$credits_import  # credits used by the import(s)
```

Read the member IDs as you would any parquet dataset:

``` r

ids <- arrow::read_parquet(file.path(f, "members/parquet/members.parquet"))
```

## What to download: `select`

| `select` | Downloaded |
|----|----|
| `"id"` (default) | the member IDs only (free) |
| `NULL` | nothing: only the collection and `_collection.json` |
| `c("id", "title", "doi")` | member IDs, and records with these fields in `records/` |
| `"all"` | member IDs, and full records in `records/` |

Records are fetched with
`pro_fetch(pro_query(collection = id, select = ..., options = list(corpus = "all")))`,
so expansion works are included (for a list of queries with `name`, they
come from the queries themselves). Arguments in `...` (e.g. `workers`,
`compact_parquet`) are passed on to
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md).

## Running it again

Run
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
again with the same `project_folder` and `name`, and it compares the
query with the one in `_collection.json`:

- **Same query.** The collection is kept, with the same ID. If an import
  is still running (e.g. after an interruption),
  [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  waits for it. The local downloads are then made to match `select`:
  - removed fields are dropped from the local records, with no requests;
  - added fields re-download the records. Credits are charged per
    request, not per field, so fetching only the new fields would cost
    the same;
  - `select = NULL` deletes the local downloads and keeps the
    collection.
- **`refresh = TRUE`, same or changed query.** The collection keeps its
  ID, and its members are made to match the query now. The query’s IDs
  are fetched with
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  (`select = "id"`, the same credits as an import), new IDs are added
  and members that no longer match are removed. Adding (10,000 per
  request) and removing (100 per request) are free. Everything is then
  downloaded again. An import could only add, so it is not used here.
- **Changed query without `refresh`.** The old collection is deleted,
  and a new one is created under the same name. It gets a new ID.

So with `refresh = TRUE` the ID always stays, and links and saved
searches keep working. A new collection is created only when the old one
is gone on OpenAlex or holds another entity.

``` r

# add titles and DOIs (re-downloads the records)
pro_collection(q, name = "coral bleaching 2024", project_folder = "proj",
               api_key = key, select = c("id", "title", "doi"))

# drop the DOIs again (local only, no requests)
pro_collection(q, name = "coral bleaching 2024", project_folder = "proj",
               api_key = key, select = c("id", "title"))
```

### When the local folder is gone

A collection with the same name that already exists in your account but
is not recorded in `project_folder` is never deleted. Without `refresh`,
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
stops. With `refresh = TRUE`, it takes that collection over: the ID
stays (so links and saved searches keep working), its members are synced
to the query as described above, and the folder is written again.

``` r

# a new machine, or the project folder was deleted
pro_collection(q, name = "coral bleaching 2024", project_folder = "proj",
               api_key = key, refresh = TRUE)
```

The name is matched ignoring case, as OpenAlex does, and the collection
must hold the same entity (works, authors, …).

## Several queries

Without `name`, a named list of queries gives one collection per
element, named after it. Nested names are joined with `_`:

``` r

pro_collection(
  list(
    bleaching = pro_query(search = "coral bleaching"),
    reef = list(
      fish = pro_query(search = "reef fish"),
      algae = pro_query(search = "reef algae")
    )
  ),
  project_folder = "proj",
  api_key = key
)
# collections and folders: bleaching, reef_fish, reef_algae
```

### Long ID and DOI lists: several queries in one collection

OpenAlex imports a query of at most 20,000 characters of OQL, which is
about 600 to 800 DOIs.
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
checks this before it creates anything, and stops for a single query
that is too long.

To put a longer list into one collection, split it into chunks with
[`pro_query()`](https://openalexpro.github.io/openalexPro/reference/pro_query.md)
and pass the list of chunks **with `name`**. With a name, a list is not
one collection per element but one collection. Its queries are not
imported. Instead,
[`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
fetches them with
[`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
(only the `id` field, in parallel with `workers`) and only then creates
the collection and adds the IDs to it, 10,000 per request (free):

``` r

q <- pro_query(doi = dois, chunk_limit = 200) # chunk_1, chunk_2, ...

pro_collection(q, name = "my dois", project_folder = "proj",
               api_key = key, workers = 8)
```

    ✔ [my dois] checking 15 queries
    ✔ [my dois] fetching IDs
    ✔ [my dois] creating collection
    ✔ [my dois] adding 3000 members
    ✔ [my dois] downloading member IDs
    ✔ [my dois] converting IDs to parquet

- **Speed and cost.** Measured in November 2026 with 3,000 DOIs, the
  same credits (18) either way:

  | Route | Time |
  |----|----|
  | one import per 600 DOIs | 45 to 55 s |
  | [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md) with `workers = 1`, then adding the IDs | 44 s |
  | [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md) with `workers = 8`, then adding the IDs | 8.5 s |

  Imports run one at a time per collection, and each holds only a few
  hundred DOIs, so their fixed cost dominates.
  [`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)
  runs the queries in parallel; adding 3,000 IDs took under a second.

- **Fetched first.** A query that fails leaves no empty collection
  behind, and a name already used by a collection that is not recorded
  in `project_folder` stops the run before anything is fetched. The
  queries can use another key than the collection (`api_key_fetch`, see
  [API keys](#api-keys)).

- **Single queries.** `fetch_first = TRUE` fills a single query’s
  collection (or each collection of a list without `name`) the same way
  instead of with an import.

- **Records.** Fields in `select` beyond `"id"` are fetched in the same
  pass, from the queries themselves, into `records/`. They therefore
  also work for collections above the 300,000-member filter limit.

- **Interruptions.** Running
  [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  again resumes the fetch (`pro_fetch(resume = TRUE)`), also when it was
  interrupted before the collection was created, and syncs the members
  again: IDs already in the collection are left alone.

- **Changes.** A changed chunk counts as a changed query. Without
  `refresh`, the collection is re-created (new ID). With
  `refresh = TRUE`, it is kept: everything is fetched again and the
  members are synced (new IDs added, those no longer found removed; the
  ID stays).

- **On disk.** The queries are in `_parts.parquet` (name and URL of each
  chunk), not in `_collection.json`, which stays small however long the
  list is. Re-runs compare the queries locally, without requests.

## Using a collection in queries

``` r

id <- rec$collection_id

pro_count(pro_query(collection = id, is_oa = TRUE,
                    options = list(corpus = "all")), api_key = key)
pro_fetch(pro_query(collection = id, from_publication_date = "2024-06-01",
                    options = list(corpus = "all")),
          project_folder = "recent", api_key = key)
```

### Core and expansion works

A collection holds all its members: the members CSV, `member_count` and
`members/parquet/members.parquet` include *expansion* works (DataCite,
Zenodo and repository records) as well as *core* works. A **filter** by
a works collection, however, follows the usual default of `/works` and
returns only the core works. Add `options = list(corpus = "all")` (OQL:
`works (all corpora) where ...`) to get every member.

Measured on a collection of 565 Zenodo records (November 2026): the
members CSV and `corpus = "all"` gave 565, the filter alone 132.

Whether expansion works get into a collection depends on the query that
fills it: `pro_query(doi = dois, options = list(corpus = "all"))` finds
them, the same query without `corpus` only the core works.

A collection of one entity type can also filter a related field: a
source collection works with `primary_location.source.id`, an author
collection with `authorships.author.id`. See the OpenAlex documentation.

### Combining collections

A classic query URL accepts only **one** `collection` filter. To combine
collections, use OQL, where `and`, `or` and `not` work between
collections. `(all corpora)` includes the expansion works:

``` r

a <- "col_..."; b <- "col_..."

# in both
pro_query(oql = sprintf(
  "works (all corpora) where work is in the collection (%s) and work is in the collection (%s)", a, b))

# in either
pro_query(oql = sprintf(
  "works (all corpora) where work is in the collection (%s) or work is in the collection (%s)", a, b))

# in a but not in b
pro_query(oql = sprintf(
  "works (all corpora) where work is in the collection (%s) and work is not in the collection (%s)", a, b))
```

One request can use up to 5 collections, with up to 300,000 members
combined. The AND and OR results were checked against the intersection
and union of the member IDs.

## Sharing

A new collection is private: only you can see it and filter by it. Set
`access` to change that; `NULL` (the default) leaves it as it is.

``` r

pro_collection(q, name = "coral bleaching 2024", project_folder = "proj",
               api_key = key, access = "shared_by_link")
```

| `access` | Who can view it and filter by it |
|----|----|
| `"private"` | only you |
| `"shared_by_link"` | anyone with its link or ID, logged in or not; it is not listed or searchable |
| `"public"` | anyone, and listed. Only OpenAlex can set this for now: it is refused (HTTP 403) |

`"private"` unshares it at once, for every link and saved search that
uses it. A collection that is re-created (changed query without
`refresh`) gets a new ID, so links to the old one stop working. Use
`refresh = TRUE` to keep the ID when the query changes.

## Costs, time and limits

- **Free:** creating, reading and deleting collections, and downloading
  the member IDs.
- **Import:** costs the same credits as paging through the results
  yourself, i.e. one list request per 200 results. It runs at about 200
  results per second (measured November 2026): about 75 seconds for
  15,000 works, and over an hour for the maximum of 1,000,000 members.
  Interrupting
  [`pro_collection()`](https://openalexpro.github.io/openalexPro/reference/pro_collection.md)
  does not stop the import on OpenAlex; running it again waits for the
  import to finish.
- **Records:** downloaded like any other query
  ([`pro_fetch()`](https://openalexpro.github.io/openalexPro/reference/pro_fetch.md)).
- **Limits:**
  - 1,000,000 members per collection, and 500 collections per account.
  - At most 20,000 characters of OQL per import. Longer ID or DOI lists
    go into one collection in chunks (see [Long ID and DOI
    lists](#long-id-and-doi-lists-several-queries-in-one-collection)).
  - A collection with more than 300,000 members (100,000 for authors)
    cannot be used as a filter. Its member IDs can still be downloaded,
    but its records cannot (`select` beyond `"id"`).
