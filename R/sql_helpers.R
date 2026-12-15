# sql_helpers -------------------------------------------------------------------
#
# Pure-R implementations of DuckDB SQL expression helpers.

#' Return the DuckDB SQL expression that reconstructs a plain-text abstract
#' from the \code{abstract_inverted_index} column in OpenAlex works data.
#'
#' The expression reads the (word, positions) pairs with
#' \code{json_each()}, sorts the words by position ascending, and joins them
#' with single spaces.  Returns NULL when \code{abstract_inverted_index} is
#' NULL or empty.
#'
#' \code{abstract_inverted_index} is cast to \code{JSON} first, so the
#' expression works whether DuckDB inferred the column as \code{MAP},
#' \code{STRUCT}, or \code{VARCHAR} (raw JSON text).  \code{json_each()}
#' keeps repeated keys: OpenAlex sometimes writes the same word twice
#' (\code{{"the": [0, 3], ..., "the": [4]}}), and the positions of both are
#' kept.  (A cast to \code{MAP} fails on such keys in DuckDB >= 2.0 and
#' dropped one of them before.)
#'
#' The expression is a correlated subquery (already in parentheses); it works
#' in a \code{SELECT}, in \code{COPY ... TO} and in views.
#'
#' @return A character scalar containing the SQL expression.
#' @export
oa_works_abstract_sql <- function() {
  paste0(
    "(SELECT string_agg(word, ' ' ORDER BY pos) ",
    "FROM (SELECT e.key AS word, unnest(e.value::BIGINT[]) AS pos ",
    "FROM json_each(abstract_inverted_index::JSON) e))"
  )
}

#' SQL expression: \code{abstract_inverted_index} as \code{MAP(VARCHAR,
#' BIGINT[])}, with the positions of a repeated key merged
#'
#' OpenAlex sometimes repeats a word as a key
#' (\code{{"the": [0, 3], ..., "the": [4]}}). \code{json_each()} keeps both,
#' so their positions are merged (sorted) into one entry; the words are in the
#' order of their first position. NULL for a NULL or empty index.
#' @keywords internal
#' @noRd
.oa_aii_merge_sql <- function() {
  paste0(
    "(SELECT map_from_entries(list({key: k, value: p} ORDER BY p[1])) ",
    "FROM (SELECT e.key AS k, list_sort(flatten(list(e.value::BIGINT[]))) AS p ",
    "FROM json_each(abstract_inverted_index::JSON) e GROUP BY e.key))"
  )
}

#' Return the DuckDB SQL expression that builds a short citation string from
#' the \code{authorships} and \code{publication_year} columns in OpenAlex
#' works data.
#'
#' Format: \code{"Author (year)"} / \code{"A & B (year)"} /
#' \code{"A et al. (year)"}.
#' Null year renders as \code{"(n.d.)"}.
#' Null or empty \code{authorships} yields NULL.
#'
#' @return A character scalar containing the SQL expression.
#' @export
oa_works_citation_sql <- function() {
  year <- "COALESCE(publication_year::VARCHAR, 'n.d.')"
  paste0(
    "CASE ",
    "WHEN authorships IS NULL OR len(authorships) = 0 THEN NULL ",
    "WHEN len(authorships) = 1 THEN ",
    "authorships[1].author.display_name || ' (' || ",
    year,
    " || ')' ",
    "WHEN len(authorships) = 2 THEN ",
    "authorships[1].author.display_name || ' & ' || ",
    "authorships[2].author.display_name || ' (' || ",
    year,
    " || ')' ",
    "ELSE ",
    "authorships[1].author.display_name || ' et al. (' || ",
    year,
    " || ')' ",
    "END"
  )
}

#' Canonicalise a DuckDB type string.
#'
#' Uppercases SQL type keywords (\code{BIGINT}, \code{VARCHAR},
#' \code{STRUCT}, \ldots) while preserving the case of struct field
#' identifiers.
#'
#' @param t A character scalar: a raw DuckDB type string, e.g.
#'   \code{"struct(author struct(display_name varchar))"}.
#' @return A character scalar with normalised type keywords.
#' @export
oa_normalize_duckdb_type <- function(t) {
  keywords <- c(
    "ARRAY",
    "BIGINT",
    "BLOB",
    "BOOLEAN",
    "DATE",
    "DOUBLE",
    "ENUM",
    "FLOAT",
    "HUGEINT",
    "INTEGER",
    "INTERVAL",
    "JSON",
    "LIST",
    "MAP",
    "SMALLINT",
    "STRUCT",
    "TIME",
    "TIMESTAMP",
    "TINYINT",
    "UBIGINT",
    "UINTEGER",
    "UNION",
    "USMALLINT",
    "UTINYINT",
    "VARCHAR"
  )
  pattern <- paste0("(?i)\\b(", paste(keywords, collapse = "|"), ")\\b")
  gsub(pattern, "\\U\\1", t, perl = TRUE)
}
