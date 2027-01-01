# Session cache for immutable derived data, such as the schema of a published
# Form version. Published versions never change, so entries stay valid for the
# life of the R session.
.ru_cache <- new.env(parent = emptyenv())

cache_get <- function(key) {
  if (exists(key, envir = .ru_cache, inherits = FALSE)) {
    return(get(key, envir = .ru_cache, inherits = FALSE))
  }
  NULL
}

cache_set <- function(key, value) {
  assign(key, value, envir = .ru_cache)
  invisible(value)
}

cache_clear <- function() {
  rm(list = ls(.ru_cache, all.names = TRUE), envir = .ru_cache)
  invisible(NULL)
}
