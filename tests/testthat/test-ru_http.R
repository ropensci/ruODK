test_that("ru_http_request needs a path for query strings", {
  testthat::expect_error(
    ru_http_request("GET", "http://localhost", query = list(a = 1)),
    "needs a path"
  )
})

test_that("ru_http_request_build builds a request without performing it", {
  req <- ru_http_request_build(
    "GET",
    "https://example.com/",
    path = "v1/projects",
    query = list(a = "1"),
    headers = c("X-Extended-Metadata" = "true"),
    un = "user",
    pw = "pass",
    retries = 2
  )
  testthat::expect_s3_class(req, "httr2_request")
  testthat::expect_equal(req$method, "GET")
  testthat::expect_equal(req$url, "https://example.com/v1/projects?a=1")
  testthat::expect_true("X-Extended-Metadata" %in% names(req$headers))
  testthat::expect_true("Authorization" %in% names(req$headers))
})

# usethis::use_r("ru_http")  # nolint
