# DuckDB connection helpers.
#
# Every DuckDB connection in this package used to be a bare
# `dbConnect(duckdb::duckdb())`, which means DuckDB's defaults apply: a
# `memory_limit` of ~80% of system RAM, all cores, and a `temp_directory` of
# `.tmp` *relative to the working directory*. That is wrong in two ways when
# the connection is opened inside a parallel worker:
#
#   * N workers each believe they may use 80% of the machine, so the promise
#     is 0.8 * N of available RAM.
#   * All N share one spill directory and write colliding
#     duckdb_temp_storage_*.tmp files, which corrupts each other's spill.
#
# The factory is `openalexEcosystemCore::eco_con()`; this file keeps the
# per-worker budget and spill-path helpers of openalexPro.

#' @importFrom openalexEcosystemCore eco_con eco_duckdb eco_sql_str eco_sql_list
#'   eco_parse_bytes eco_total_ram_bytes eco_html_escape eco_write_query_json
#'   eco_oql_format eco_oql_render_html eco_oql_render_text
#'   eco_id_block
NULL

#' Format bytes as a DuckDB memory-limit string
#'
#' @param bytes Numeric.
#' @return e.g. `"4.0GB"`, or `NULL` when `bytes` is not usable -- `NULL`
#'   meaning "emit no SET", so an undetectable RAM size degrades to DuckDB's
#'   own default rather than to an arbitrary number.
#' @keywords internal
#' @noRd
.pro_fmt_bytes <- function(bytes) {
  if (is.null(bytes) || !is.finite(bytes) || bytes <= 0) {
    return(NULL)
  }
  sprintf("%.0fMB", max(1024, bytes / 1024^2))
}

#' Per-worker memory budget
#'
#' Splits a fraction of physical RAM between the workers of one call. The
#' fraction is deliberately below DuckDB's own 80%: that default assumes sole
#' tenancy of the machine, which is false whenever several conversions -- or
#' several snowballs -- run at once.
#'
#' @param workers Number of concurrent workers (`NULL` or `1` = sequential).
#' @param fraction Fraction of physical RAM this call may use in total.
#' @return A memory-limit string, or `NULL` to leave DuckDB's default.
#' @keywords internal
#' @noRd
.pro_worker_memory <- function(workers = NULL, fraction = 0.5) {
  total <- eco_total_ram_bytes()
  if (!is.finite(total)) {
    return(NULL)
  }
  n <- if (is.null(workers) || workers < 1L) 1L else as.integer(workers)
  .pro_fmt_bytes(total * fraction / n)
}

#' A private DuckDB spill directory
#'
#' `tempdir()` is evaluated inside the future worker and is therefore already
#' per-process; it is DuckDB's *relative* `.tmp` default that is shared. Adding
#' a per-task leaf makes two connections in the same process safe too.
#'
#' @param tag A short unique-per-task string.
#' @return Path (not yet created; `eco_con()` creates it).
#' @keywords internal
#' @noRd
.pro_temp_dir <- function(tag) {
  file.path(tempdir(), "openalexPro_duckdb", gsub("[^A-Za-z0-9._-]", "_", tag))
}
