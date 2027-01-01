test_that("form_schema v8 returns a tibble and ignores flatten and parse", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  fs0 <- form_schema(
    flatten = FALSE,
    parse = FALSE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version()
  )
  testthat::expect_true(tibble::is_tibble(fs0))
})

test_that("form_schema works with unpublished draft forms", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )
  testthat::expect_message(
    form_schema(
      pid = get_test_pid(),
      fid = "Locations_draft",
      draft = TRUE,
      url = get_test_url(),
      un = get_test_un(),
      pw = get_test_pw(),
      odkc_version = get_test_odkc_version(),
      verbose = TRUE
    )
  )

  fs1 <- form_schema(
    flatten = FALSE,
    parse = FALSE,
    pid = get_test_pid(),
    fid = "Locations_draft",
    draft = TRUE,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    verbose = TRUE
  )
  testthat::expect_true(tibble::is_tibble(fs1))
  testthat::expect_true(nrow(fs1) > 0)
  testthat::expect_equal(ncol(fs1), 6)
})

# nolint start
# Tests for form schema v0.7
#   fs1 <- form_schema(
#     pid = get_test_pid(),
#     fid = get_test_fid(),
#     url = get_test_url(),
#     un = get_test_un(),
#     pw = get_test_pw(),
#     odkc_version = get_test_odkc_version()
#   )
#
#   # form_schema returns a nested list. There's nothing to change about that.
#   testthat::expect_equal(class(fs_nested), "list")
#   testthat::expect_equal(class(fs_flattened), "list")
#
#   # This assumes knowledge of that exact form being tested.
#   # First node: type "structure" (a field group) named "meta".
#   testthat::expect_equal(fs_nested[[1]]$type, "structure")
#   testthat::expect_equal(fs_nested[[1]]$name, "meta")
#   # The fact it contains children confirms that this is a field group.
#   testthat::expect_true("children" %in% names(fs_nested[[1]]))
#
#   # Next node: a "meta" field of type "string" capturing the  "instanceId".
#   # First child node of "meta": type "string", name "instanceId".
#   testthat::expect_equal(fs_nested[[1]]$children[[1]]$type, "string")
#   testthat::expect_equal(fs_nested[[1]]$children[[1]]$name, "instanceID")
#
#   # In the flattened version, the field's and it's ancestors' names are the
#   # components of "path".
#   testthat::expect_equal(fs_flattened[[1]]$path[[1]], "meta")
#   testthat::expect_equal(fs_flattened[[1]]$path[[2]], "instanceID")
#   testthat::expect_equal(fs_flattened[[1]]$type, "string")
#
#   # Last node: a "meta" field capturing the datetime of form completion
# testthat::expect_equal(fs_flattened[[length(fs_flattened)]]$type, "dateTime")
# testthat::expect_equal(fs_nested[[length(fs_nested)]]$type, "dateTime")
# })

# test_that("form_schema_parse works through form_schema", {
#   fsp <- form_schema(
#     parse = TRUE,
#     pid = get_test_pid(),
#     fid = get_test_fid(),
#     url = get_test_url(),
#     un = get_test_un(),
#     pw = get_test_pw(),
#     odkc_version = get_test_odkc_version()
#   )
#
#   testthat::expect_equal(class(fsp), c("tbl_df", "tbl", "data.frame"))
#   testthat::expect_true("encounter_start_datetime" %in% fsp$name)
#   testthat::expect_true("quadrat_photo" %in% fsp$name)
# })

# test_that("form_schema_parse warns on flatten and parsed", {
#   testthat::expect_warning(
#     fsp <- form_schema(
#       parse = TRUE,
#       flatten = TRUE,
#       pid = get_test_pid(),
#       fid = get_test_fid(),
#       url = get_test_url(),
#       un = get_test_un(),
#       pw = get_test_pw(),
#       odkc_version = get_test_odkc_version()
#     )
#   )
# })

test_that("form_schema reads fields of a published version", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  fid <- glue::glue(
    "ruodk_schemav_{format(Sys.time(), '%Y%m%d%H%M%S')}"
  ) |>
    as.character()
  form_create(
    xml = ru_test_form_xml(fid),
    publish = TRUE,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw()
  )

  withr::defer(
    httr::DELETE(
      paste0(get_test_url(), "/v1/projects/", get_test_pid(), "/forms/", fid),
      httr::authenticate(get_test_un(), get_test_pw())
    )
  )

  fs <- form_schema(
    fid = fid,
    version = "1",
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version()
  )
  testthat::expect_true(tibble::is_tibble(fs))
  testthat::expect_true("name" %in% fs$name)

  testthat::expect_error(
    form_schema(
      fid = fid,
      version = "",
      url = get_test_url(),
      un = get_test_un(),
      pw = get_test_pw()
    ),
    "single non-empty"
  )
})

test_that("form_schema falls back to drafts for empty schemas", {
  local_offline_settings()
  empty_fields <- function(...) {
    httr2::response(
      200,
      headers = list(`Content-Type` = "application/json"),
      body = charToRaw("[]")
    )
  }
  testthat::local_mocked_bindings(ru_http_request = empty_fields)

  # A draft without fields warns and returns NULL
  testthat::expect_warning(
    fs_draft <- form_schema(
      pid = 1,
      fid = "draft-without-fields",
      draft = TRUE,
      url = "http://example.com",
      un = "u",
      pw = "p",
      verbose = TRUE
    ),
    "draft without any fields"
  )
  testthat::expect_null(fs_draft)

  # A published form without fields falls back to the draft path
  testthat::expect_warning(
    fs_pub <- form_schema(
      pid = 1,
      fid = "unpublished-draft",
      url = "http://example.com",
      un = "u",
      pw = "p",
      verbose = TRUE
    ),
    "draft without any fields"
  )
  testthat::expect_null(fs_pub)
})

test_that("form_schema caches version-pinned schemas", {
  cache_clear()
  on.exit(cache_clear(), add = TRUE)
  calls <- 0L
  testthat::local_mocked_bindings(
    ru_http_request = function(...) {
      calls <<- calls + 1L
      httr2::response(
        200,
        headers = list(`Content-Type` = "application/json"),
        body = charToRaw('[{"path":"/a","name":"a","type":"string"}]')
      )
    }
  )

  args <- list(
    version = "1",
    pid = 1,
    fid = unique_test_id("cache"),
    url = "http://example.com",
    un = "u",
    pw = "p",
    odkc_version = "2023.5.1",
    verbose = FALSE
  )
  first <- do.call(form_schema, args)
  second <- do.call(form_schema, args)
  testthat::expect_equal(first, second)
  testthat::expect_equal(calls, 1L)

  args$version <- "2"
  invisible(do.call(form_schema, args))
  testthat::expect_equal(calls, 2L)
})

test_that("warn_on_schema_drift reuses cached version schemas", {
  cache_clear()
  on.exit(cache_clear(), add = TRUE)
  paths <- character(0)
  testthat::local_mocked_bindings(
    ru_http_request = function(verb, url, path = NULL, ...) {
      paths <<- c(paths, path)
      body <- if (grepl("/versions$", path)) {
        paste0(
          '[{"version":"1","xmlFormId":"f",',
          '"publishedAt":"2024-01-01T00:00:00.000Z"},',
          '{"version":"2","xmlFormId":"f",',
          '"publishedAt":"2024-02-01T00:00:00.000Z"}]'
        )
      } else {
        '[{"path":"/a","name":"a","type":"string"}]'
      }
      httr2::response(
        200,
        headers = list(`Content-Type` = "application/json"),
        body = charToRaw(body)
      )
    }
  )

  args <- list(
    current_schema = tibble::tibble(path = "/a"),
    pid = 1,
    fid = unique_test_id("drift"),
    url = "http://example.com",
    un = "u",
    pw = "p",
    odkc_version = "2023.5.1",
    retries = 1
  )
  do.call(warn_on_schema_drift, args)
  testthat::expect_length(paths, 3L)

  do.call(warn_on_schema_drift, args)
  testthat::expect_length(paths, 4L)
  testthat::expect_match(paths[[4]], "/versions$")
})

# usethis::use_r("form_schema")
# nolint end
