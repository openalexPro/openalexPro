.onAttach <- function(libname, pkgname) {
  packageStartupMessage(
    "
      This package is in beta phase.

      The function definitions are likely stable in the
      release on r-universe https://openalexpro.r-universe.dev/openalexPro,
      but nothing can be assumed in the dev version on GitHub!

      As usual, the author(s) do not take any responsibility for the
      correct functioning of the package or any responsibility for
      resulting wrong statements, delays, costs, etc.
    "
  )
}

# Session state, not saved: the filter/select-name caches and the recursion
# guard of the rate-limit check in api_call().
.pro_state <- new.env(parent = emptyenv())
.pro_state$in_ratelimit_check <- FALSE

.onLoad <- function(libname, pkgname) {
  openalexEcosystemCore::eco_register(
    "openalexPro",
    api_key = openalexEcosystemCore::eco_setting(
      "API_openalex",
      openalexEcosystemCore::eco_is_string,
      "Keyring entry of the OpenAlex API key"
    ),
    collection_api_key = openalexEcosystemCore::eco_setting(
      "API_openalex_collection",
      openalexEcosystemCore::eco_is_string,
      "Keyring entry of the OpenAlex API key for collections"
    ),
    ratelimit_check = openalexEcosystemCore::eco_setting(
      FALSE,
      openalexEcosystemCore::eco_is_flag,
      "Print the rate-limit status before every API call"
    ),
    collection_poll = openalexEcosystemCore::eco_setting(
      2,
      function(x) is.numeric(x) && length(x) == 1 && !is.na(x) && x > 0,
      "Seconds between polls of a running collection import"
    ),
    headers = openalexEcosystemCore::eco_setting(
      list(),
      .oa_is_headers,
      "Extra request headers per host: list(host = list(Header = keyring entry))"
    )
  )
}
