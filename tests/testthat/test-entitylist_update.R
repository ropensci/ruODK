test_that("entitylist_update works", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )
  ru_setup(
    pid = get_test_pid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version()
  )

  ds <- entitylist_list()

  ds1 <- entitylist_detail(did = ds$name[1])

  did <- ds$name[1]

  # Update dataset with opposite approval_required
  # convert = TRUE acknowledges the pending Submissions that ODK Central
  # counts whenever approval_required is set to FALSE (HTTP 400 code 400.29).
  ds2 <- entitylist_update(
    did = did,
    approval_required = !ds1$approval_required,
    convert = TRUE
  )
  testthat::expect_false(ds1$approval_required == ds2$approval_required)

  # Update dataset with opposite approval_required again
  ds3 <- entitylist_update(
    did = did,
    approval_required = !ds2$approval_required,
    convert = TRUE
  )
  testthat::expect_false(ds2$approval_required == ds3$approval_required)
  testthat::expect_true(ds1$approval_required == ds3$approval_required)
})

test_that("entitylist_update errors if did is missing", {
  testthat::expect_error(
    entitylist_update()
  )
})

test_that("entitylist_update warns if odkc_version too low", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )
  ru_setup(
    pid = get_test_pid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version()
  )

  ds <- entitylist_list()
  did <- ds$name[1]

  ds1 <- entitylist_update(did = did, convert = TRUE)

  testthat::expect_warning(
    ds1 <- entitylist_update(
      did = did,
      odkc_version = "1.5.3",
      convert = TRUE
    )
  )
})

test_that("entitylist_update sends convert only when given", {
  seen <- NULL
  fake <- function(...) {
    seen <<- list(...)$query
    httr2::response(
      200,
      headers = list(`Content-Type` = "application/json"),
      body = charToRaw('{"name":"d","approvalRequired":false}')
    )
  }
  testthat::local_mocked_bindings(ru_http_request = fake)

  entitylist_update(
    pid = 1,
    did = "d",
    url = "http://example.com",
    un = "u",
    pw = "p"
  )
  testthat::expect_equal(seen, list())

  entitylist_update(
    pid = 1,
    did = "d",
    url = "http://example.com",
    un = "u",
    pw = "p",
    convert = TRUE
  )
  testthat::expect_equal(seen, list(convert = "true"))

  entitylist_update(
    pid = 1,
    did = "d",
    url = "http://example.com",
    un = "u",
    pw = "p",
    convert = FALSE
  )
  testthat::expect_equal(seen, list(convert = "false"))

  testthat::expect_error(
    entitylist_update(
      pid = 1,
      did = "d",
      url = "http://example.com",
      un = "u",
      pw = "p",
      convert = NA
    ),
    "convert must be TRUE, FALSE, or NULL"
  )
})

# usethis::use_r("entitylist_update") # nolint
