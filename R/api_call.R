#' Perform an API call to the OpenAlex API with retry logic
#'
#' This function performs a request to the OpenAlex API and handles different
#' HTTP status codes with retry for transient errors. Optionally, specific
#' non-200 status codes (e.g. 400) can return the raw HTML response instead
#' of aborting.
#'
#' @param req A request object created by \code{\link[httr2]{request}}.
#' @param max_retries Maximum number of retry attempts (default: 10).
#' @param transient_responses Integer vector of HTTP statuses considered transient
#'   (default: 500, 502, 503, 504, 429).
#' @param error_log File path for error logging (default: `NULL` (none)).
#' @param get_html_response Integer or \code{NULL} controlling when to return a
#'   non-200 response instead of aborting:
#'   \itemize{
#'     \item \emph{Missing:} default behaviour (abort on all non-200 statuses).
#'     \item \code{NULL:} return the response object for all non-200 statuses.
#'     \item integer (e.g. \code{400}): return the response object only if the
#'       HTTP status equals this value \emph{and} the response has an HTML
#'       \code{Content-Type}.
#'   }
#'
#' @return An \code{httr2} response object (on success, or per get_html_response rules), or aborts.
#'
#' @section Debug option:
#' When the setting \code{ratelimit_check} is \code{TRUE}
#' (\code{openalexEcosystemCore::eco_set("openalexPro", ratelimit_check = TRUE)}),
#' \code{api_call()}
#' calls \code{pro_rate_limit_status(verbose = TRUE)} before every request,
#' printing the current API budget and usage as a message. A package-internal
#' flag skips the check during the nested rate-limit call to prevent infinite
#' recursion.
#'
#' @section Extra headers:
#' Headers from the setting \code{headers} are added for the request's host,
#' see \code{.oa_req_headers()}.
#'
#' @importFrom httr2 req_retry req_error req_perform resp_status resp_header req_options
#' @importFrom rlang caller_env abort
#' @noRd
api_call <- function(
  req,
  max_retries = 10,
  transient_responses = c(500, 502, 503, 504, 429),
  error_log = NULL,
  get_html_response
) {
  # Rate-limit debug check: print status before each call when the setting is
  # on. Skipped during the nested pro_rate_limit_status() call to prevent
  # infinite recursion (pro_rate_limit_status -> api_call -> ...).
  if (
    !.pro_state$in_ratelimit_check &&
      isTRUE(openalexEcosystemCore::eco_get("openalexPro", "ratelimit_check"))
  ) {
    .pro_state$in_ratelimit_check <- TRUE
    on.exit(.pro_state$in_ratelimit_check <- FALSE, add = TRUE)
    pro_rate_limit_status(verbose = TRUE)
  }

  req <- .oa_req_headers(req)

  # simple logger
  log_fun <- function(msg, log_file) {
    timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    full_msg <- paste0("[", timestamp, "] ", msg, "\n")
    if (!is.null(log_file)) {
      cat(full_msg, file = log_file, append = TRUE)
    } else {
      message(full_msg)
    }
  }

  # Retry logic for transient statuses and network failures (dropped
  # connection, curl timeout). A transfer that stalls (< 1 byte/s for 120 s)
  # is aborted and so retried, instead of hanging the worker forever.
  req <- req |>
    httr2::req_options(low_speed_limit = 1L, low_speed_time = 120L) |>
    httr2::req_retry(
      max_tries = max_retries,
      retry_on_failure = TRUE,
      backoff = ~ 2^.x,
      # An exhausted daily budget also returns 429, but retrying cannot help
      # before it resets at midnight UTC -- fail at once instead of backing off.
      is_transient = function(resp) {
        status <- httr2::resp_status(resp)
        status %in% transient_responses && !.oa_budget_exhausted(resp)
      }
    )

  # IMPORTANT: control when httr2 should throw vs return the response.
  # NULL keeps httr2's default (throw on 4xx/5xx).
  is_error <- NULL
  if (!missing(get_html_response) && is.null(get_html_response)) {
    # Return ALL non-200 responses (never auto-throw)
    is_error <- function(resp) FALSE
  } else if (!missing(get_html_response) && is.numeric(get_html_response)) {
    # Return only when status matches the integer AND content is HTML
    is_error <- function(resp) {
      status <- httr2::resp_status(resp)
      if (status == get_html_response) {
        ct <- httr2::resp_header(resp, "content-type")
        is_html <- !is.na(ct) &&
          grepl("text/html|application/xhtml\\+xml", ct, ignore.case = TRUE)
        return(!is_html) # don't throw if HTML; throw otherwise
      }
      # default: throw on other 4xx/5xx
      return(status >= 400)
    }
  }
  req <- httr2::req_error(req, is_error = is_error, body = .oa_error_body)

  # Perform the request
  resp <- tryCatch(
    httr2::req_perform(req, error_call = rlang::caller_env()),
    error = function(e) {
      log_fun(
        paste0("\u274C API call failed: ", conditionMessage(e)),
        error_log
      )
      rlang::abort(message = e$message, class = "api_call_error", parent = e)
    }
  )

  status <- httr2::resp_status(resp)
  if (status == 200) {
    return(resp)
  }

  # Non-200 handling
  if (missing(get_html_response)) {
    # unchanged: abort
    log_fun(paste0("\u26A0 Unexpected HTTP status ", status), error_log)
    rlang::abort(
      paste0("Unexpected HTTP status ", status, "\n  Aborting!"),
      class = "unexpected_http_status"
    )
  } else if (is.null(get_html_response)) {
    return(resp)
  } else if (is.numeric(get_html_response) && status == get_html_response) {
    ct <- httr2::resp_header(resp, "content-type")
    is_html <- !is.na(ct) &&
      grepl("text/html|application/xhtml\\+xml", ct, ignore.case = TRUE)
    if (is_html) {
      log_fun(
        paste0(
          "\u26A0 HTTP ",
          status,
          " (HTML) - returning response for caller inspection"
        ),
        error_log
      )
      return(resp)
    }
    # matched status but not HTML \u2192 abort
    log_fun(
      paste0("\u26A0 Unexpected HTTP status ", status, " (non-HTML)"),
      error_log
    )
    rlang::abort(
      paste0("Unexpected HTTP status ", status, " (non-HTML)\n  Aborting!"),
      class = "unexpected_http_status"
    )
  } else {
    # integer provided, but status didn't match \u2192 abort
    log_fun(paste0("\u26A0 Unexpected HTTP status ", status), error_log)
    rlang::abort(
      paste0("Unexpected HTTP status ", status, "\n  Aborting!"),
      class = "unexpected_http_status"
    )
  }
}


#' Error details for a failed OpenAlex response
#'
#' Passed to `httr2::req_error(body = )`: adds OpenAlex's own explanation
#' (e.g. which filter name is invalid) to the "HTTP 400 Bad Request" error, and
#' for an exhausted daily budget when it resets.
#'
#' @keywords internal
#' @noRd
.oa_error_body <- function(resp) {
  body <- tryCatch(httr2::resp_body_json(resp), error = function(e) NULL)
  msg <- if (is.list(body)) body$message %||% body$error else NULL
  # OQL / OQO errors come as {"validation": {"errors": [{type, message}]}}
  errors <- if (is.list(body) && is.list(body$validation)) {
    body$validation$errors
  }
  if (length(errors) > 0L) {
    msg <- vapply(
      errors,
      function(e) paste0(e$type %||% "error", ": ", e$message %||% ""),
      character(1)
    )
  }
  if (is.character(msg) && length(msg) == 1L && nchar(msg) > 500L) {
    msg <- paste0(substr(msg, 1L, 500L), " [...]")
  }
  if (.oa_budget_exhausted(resp)) {
    reset <- suppressWarnings(
      as.numeric(httr2::resp_header(resp, "x-ratelimit-reset", NA))
    )
    msg <- c(
      msg,
      paste0(
        "Not enough OpenAlex credits left today",
        if (!is.na(reset)) {
          sprintf("; it resets in %.1f h (midnight UTC)", reset / 3600)
        },
        "."
      )
    )
  }
  msg
}

#' Is this a 429 caused by the daily budget?
#'
#' OpenAlex returns 429 both for > 100 requests/s and for the daily budget:
#' either it is used up (`X-RateLimit-Remaining` at zero), or the query costs
#' more than what is left (`"error": "not_enough_credits"`). Retrying helps
#' only in the first case.
#'
#' @keywords internal
#' @noRd
.oa_budget_exhausted <- function(resp) {
  if (httr2::resp_status(resp) != 429L) {
    return(FALSE)
  }
  remaining <- suppressWarnings(
    as.numeric(httr2::resp_header(resp, "x-ratelimit-remaining", NA))
  )
  body <- tryCatch(httr2::resp_body_json(resp), error = function(e) NULL)
  isTRUE(remaining <= 0) || identical(body$error, "not_enough_credits")
}


#' Add the API key to a request as a Bearer header
#'
#' The key goes into `Authorization: Bearer` rather than the URL, so it does not
#' appear in URLs, logs, error messages or recorded test responses (httr2
#' redacts the header when printing). OpenAlex accepts it on GET and POST
#' (`api_key` in a POST body is rejected), on `/rate-limit` and on
#' `content.openalex.org`.
#'
#' @param req An httr2 request.
#' @param api_key API key, or `NULL` / `""` for none.
#' @return The request.
#' @keywords internal
#' @noRd
.oa_auth <- function(req, api_key) {
  if (is.null(api_key) || !nzchar(api_key)) {
    return(req)
  }
  httr2::req_auth_bearer_token(req, api_key)
}

#' Add the extra headers of the setting `headers` for the request's host
#'
#' The setting is a named list: host -> named list of header -> name of the
#' keyring entry that holds the value, e.g. for a server behind Cloudflare
#' Access:
#' `list("corpus.example.org" = list("CF-Access-Client-Id" = "CF_ACCESS_ID",
#' "CF-Access-Client-Secret" = "CF_ACCESS_SECRET"))`.
#' The value is read from the keyring, else from the environment variable of
#' the same name. Headers are only sent to their host, so secrets never reach
#' api.openalex.org, and they are redacted in printed requests.
#'
#' @param req An httr2 request.
#' @return `req`, with the headers for its host added.
#' @noRd
.oa_req_headers <- function(req) {
  hdrs <- openalexEcosystemCore::eco_get("openalexPro", "headers")
  hdrs <- unlist(hdrs[[httr2::url_parse(req$url)$hostname]])
  if (!length(hdrs)) {
    return(req)
  }
  vals <- vapply(
    hdrs,
    function(entry) {
      v <- if (requireNamespace("keyring", quietly = TRUE)) {
        tryCatch(keyring::key_get(entry), error = function(e) "")
      } else {
        ""
      }
      if (!nzchar(v)) {
        v <- Sys.getenv(entry)
      }
      if (!nzchar(v)) {
        rlang::abort(paste0(
          "No value for header in keyring entry or environment variable `",
          entry,
          "`: set it with `keyring::key_set(\"",
          entry,
          "\")`."
        ))
      }
      v
    },
    ""
  )
  httr2::req_headers(req, !!!as.list(vals), .redact = names(vals))
}

# Valid value of the setting `headers`: named list of named lists/vectors of
# single strings.
.oa_is_headers <- function(x) {
  is.list(x) &&
    (!length(x) || (!is.null(names(x)) && all(nzchar(names(x))))) &&
    all(vapply(
      x,
      function(h) {
        v <- unlist(h)
        is.character(v) &&
          length(v) == length(h) &&
          !is.null(names(v)) &&
          all(nzchar(names(v)))
      },
      TRUE
    ))
}
