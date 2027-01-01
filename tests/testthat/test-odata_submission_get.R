test_that("odata_submission_get ignores unresolvable versions", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  # The drift check skips NA versions and versions without schemas,
  # then the download proceeds all the same
  testthat::local_mocked_bindings(
    form_version_list = function(...) {
      tibble::tibble(version = c(NA_character_, "no-such-version"))
    }
  )

  t <- withr::local_tempdir()

  fresh_raw <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE,
    local_dir = t,
    verbose = FALSE
  )

  testthat::expect_length(t |> fs::dir_ls(), 0)
  testthat::expect_true(nrow(fresh_raw) >= 1)
})

test_that("odata_submission_get skips download", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  # A guaranteed empty download directory
  t <- withr::local_tempdir()

  # Get submissions, do not download attachments
  fresh_raw <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE,
    local_dir = t,
    verbose = TRUE
  )

  # There should be no files in the download dir
  testthat::expect_length(t |> fs::dir_ls(), 0)
})

test_that("odata_submission_get works with one known dataset", {
  # This test downloads files

  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  t <- tempdir()
  fresh_raw <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = FALSE
  )
  fresh_raw_parsed <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    verbose = TRUE,
    local_dir = t,
    download = TRUE
  )
  fresh_parsed <- fresh_raw |> odata_submission_rectangle()
  testthat::expect_gte(nrow(fresh_parsed), length(fresh_raw$value))
  testthat::expect_gte(nrow(fresh_parsed), nrow(fresh_raw_parsed))

  testthat::expect_equal(
    class(fresh_raw_parsed$encounter_start_datetime),
    c("POSIXct", "POSIXt")
  )

  local_files <- fresh_raw_parsed |>
    dplyr::filter(!is.null(location_quadrat_photo)) |>
    magrittr::extract2("location_quadrat_photo") |>
    as.character()
  purrr::map(local_files, ~ testthat::expect_true(fs::file_exists(.)))
})


test_that("odata_submission_get skip omits number of results", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  skip_on_travis()
  skip_on_appveyor()

  fq_svc <- odata_service_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw()
  )

  fresh_parsed <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE,
    table = fq_svc$name[2] # brittle: depends on form used
  )

  skip_parsed <- odata_submission_get(
    skip = 1,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE,
    table = fq_svc$name[2] # brittle: depends on form used
  )

  testthat::expect_true(nrow(fresh_parsed) == nrow(skip_parsed) + 1)
})

test_that("odata_submission_get top limits number of results", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  top_parsed <- odata_submission_get(
    top = 1,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE
  )

  # https://github.com/ropensci/ruODK/issues/65
  skip_on_travis()
  skip_on_appveyor()
  testthat::expect_true(nrow(top_parsed) == 1)
})


test_that("odata_submission_get count returns total number or rows", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  x_raw <- odata_submission_get(
    count = TRUE,
    top = 1,
    wkt = TRUE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = FALSE,
    download = FALSE
  )
  x_parsed <- x_raw |> odata_submission_rectangle()

  # https://github.com/ropensci/ruODK/issues/65
  skip_on_travis()
  skip_on_appveyor()

  # Returned: one row
  testthat::expect_true(nrow(x_parsed) == 1)

  # Count: shows all records
  testthat::expect_true("@odata.count" %in% names(x_raw))
  testthat::expect_gte(x_raw$`@odata.count`, nrow(x_parsed))
})

test_that("odata_submission_get handles encrypted forms gracefully", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  t <- withr::local_tempdir()
  se <- odata_submission_get(
    local_dir = t,
    pid = Sys.getenv("ODKC_TEST_PID_ENC"),
    fid = Sys.getenv("ODKC_TEST_FID_ENC"),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    # pp = get_test_pp(),
    verbose = TRUE
  )

  # se is not decrypted
  testthat::expect_s3_class(se, "tbl_df")
  testthat::expect_true("system_status" %in% names(se))
  testthat::expect_equal(
    stringr::str_to_lower(se$system_status[[1]]), # TODO fix NA
    stringr::str_to_lower("NotDecrypted")
  )
})

test_that("odata_submission_get filter works", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  x_all <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE
  )
  x_all_filter_null <- odata_submission_get(
    filter = NULL, # the default
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE
  )
  x_all_filter_emptystring <- odata_submission_get(
    filter = "", # the default
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE
  )
  # Some submissions in 2020 - TODO update assumptions
  x_2020 <- odata_submission_get(
    filter = "year(__system/submissionDate) eq 2020", # the default
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE
  )
  # No submissions in 2019 - TODO update assumptions
  x_2019 <- odata_submission_get(
    filter = "year(__system/submissionDate) eq 2019", # the default
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = TRUE,
    download = FALSE
  )

  testthat::expect_equal(
    x_all,
    x_all_filter_emptystring,
    label = "filter=\"\" should return unfiltered submissions"
  )
  testthat::expect_equal(
    x_all,
    x_all_filter_null,
    label = "filter=NULL should return unfiltered submissions"
  )

  testthat::expect_equal(
    nrow(x_2020),
    0,
    label = "Filter for submissions in year 2020 should return one record"
  )

  if (nrow(x_2019) > 0) {
    ru_msg_warn(glue::glue(
      "Debug: 2019 data has {as.character(nrow(x_2019))} records ",
      "with columns {cat(names(x_2019))}."
    ))
  }
  # nolint start
  # TODO: this works locally but not on GHA.
  testthat::expect_equal(
    nrow(x_2019),
    0,
    label = "Filter for submissions in year 2019 should return no records"
  )
  # nolint end
})

test_that("odata_submission_get expand works", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  x_expanded <- odata_submission_get(
    expand = TRUE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE
  )

  x <- odata_submission_get(
    expand = FALSE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE
  )

  purrr::map(
    names(x),
    ~ testthat::expect_true(
      . %in% names(x_expanded),
      label = glue::glue(
        "Column {.} from unexpanded submissions",
        " missing from expanded submissions"
      )
    )
  )
})

test_that("odata_submission_get can exclude group names", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  x_groups <- odata_submission_get(
    expand = TRUE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE,
    names_sep = "_"
  )
  testthat::expect_contains(names(x_groups), "location_area_name")

  x_groups_double <- odata_submission_get(
    expand = TRUE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE,
    names_sep = "__",
    clean_names = FALSE
  )
  testthat::expect_contains(names(x_groups_double), "_location__area_name")

  x_plain <- odata_submission_get(
    expand = TRUE,
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    download = FALSE,
    parse = TRUE,
    names_sep = NULL,
    clean_names = TRUE
  )
  testthat::expect_contains(names(x_plain), "area_name")
})

test_that("odata_submission_get warns on fields moved out of groups (#161)", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  s <- setup_moved_field_form(submit = TRUE)

  # The OData feed uses only the current Form definition, so the value
  # entered under v1 at /mygroup/myfield does not appear in the download.
  # ruODK warns about the drift (even with verbose = FALSE) and points at
  # the docs-compliant export.
  testthat::expect_warning(
    parsed <- odata_submission_get(
      pid = get_test_pid(),
      fid = s$fid,
      url = get_test_url(),
      un = get_test_un(),
      pw = get_test_pw(),
      odkc_version = get_test_odkc_version(),
      parse = TRUE,
      download = FALSE,
      verbose = FALSE
    ),
    "previous versions"
  )
  testthat::expect_true(s$val_v2 %in% flatten_test_chars(parsed))

  # The stored Submission XML keeps both values.
  x1 <- submission_get(
    pid = get_test_pid(),
    fid = s$fid,
    iid = s$iid1,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw()
  )
  testthat::expect_true(s$val_v1 %in% flatten_test_chars(x1))

  # The CSV export with deleted fields restores the v1 value.
  t <- withr::local_tempdir()
  se <- submission_export(
    local_dir = t,
    pid = get_test_pid(),
    fid = s$fid,
    deleted_fields = TRUE,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    pp = get_test_pp()
  )
  f <- unzip(se, exdir = t)
  root_csv <- fs::path(t, glue::glue("{s$fid}.csv"))
  testthat::expect_true(fs::file_exists(root_csv))
  csv_lines <- readLines(root_csv, warn = FALSE)
  testthat::expect_true(any(grepl(s$val_v1, csv_lines, fixed = TRUE)))
  testthat::expect_true(any(grepl(s$val_v2, csv_lines, fixed = TRUE)))
})

test_that("odata_submission_get warns when a page has @odata.nextLink", {
  next_link <- "https://example.com/Submissions?$top=1&$skip=1"
  fake_response <- httr2::response(
    200,
    headers = list(`Content-Type` = "application/json"),
    body = charToRaw(paste0(
      '{"value":[{"id":"a"}],',
      '"@odata.nextLink":"',
      next_link,
      '"}'
    ))
  )
  testthat::local_mocked_bindings(
    ru_http_request = function(...) fake_response
  )

  testthat::expect_warning(
    out <- odata_submission_get(
      pid = 1,
      fid = "f",
      url = "http://example.com",
      un = "u",
      pw = "p",
      odkc_version = "2023.5.1",
      top = 1,
      parse = FALSE,
      verbose = FALSE
    ),
    "nextLink"
  )
  testthat::expect_equal(out[["@odata.nextLink"]], next_link)
})

test_that("odata_submission_get does not warn without @odata.nextLink", {
  fake_response <- httr2::response(
    200,
    headers = list(`Content-Type` = "application/json"),
    body = charToRaw('{"value":[{"id":"a"}]}')
  )
  testthat::local_mocked_bindings(
    ru_http_request = function(...) fake_response
  )

  testthat::expect_no_warning(
    out <- odata_submission_get(
      pid = 1,
      fid = "f",
      url = "http://example.com",
      un = "u",
      pw = "p",
      odkc_version = "2023.5.1",
      top = 1,
      parse = FALSE,
      verbose = FALSE
    )
  )
  testthat::expect_null(out[["@odata.nextLink"]])
})

# usethis::use_r("odata_submission_get") # nolint
