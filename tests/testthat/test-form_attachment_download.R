test_that("form_attachment_download fails without uploaded bytes", {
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

  # XML-created Forms hold no bytes: Central answers 404.
  # Full download round-trips are covered once Draft uploads land.
  testthat::expect_error(
    form_attachment_download(
      fid = get_test_fid(),
      filename = "no-such-file.csv",
      url = get_test_url(),
      un = get_test_un(),
      pw = get_test_pw()
    )
  )
})

test_that("form_attachment_download downloads published bytes", {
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

  ts <- format(Sys.time(), "%Y%m%d%H%M%S")
  fid <- glue::glue("ruodk_fatt_{ts}") |> as.character()
  csv <- glue::glue("cities_{ts}.csv") |> as.character()
  form_create(xml = ru_test_form_xml(fid, itemset = csv), publish = TRUE)

  withr::defer(
    httr::DELETE(
      paste0(get_test_url(), "/v1/projects/", get_test_pid(), "/forms/", fid),
      httr::authenticate(get_test_un(), get_test_pw())
    )
  )

  form_draft_create(
    fid = fid,
    xml = ru_test_form_xml(fid, version = "2", itemset = csv)
  )

  path <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("name,label", "a,Alice"), path)
  form_draft_attachment_upload(
    fid = fid,
    filename = csv,
    file = path,
    content_type = "text/csv"
  )
  publish_draft_retry(fid = fid)

  dest <- withr::local_tempfile(fileext = ".csv")
  out <- form_attachment_download(fid = fid, filename = csv, dest = dest)
  testthat::expect_equal(out, dest)
  testthat::expect_true(fs::file_exists(out))
  content <- readLines(out, warn = FALSE)
  testthat::expect_true(any(grepl("Alice", content)))
})

test_that("form_attachment_download rejects missing input", {
  local_offline_settings()
  url <- "http://localhost"
  un <- "user"
  pw <- "password"
  testthat::expect_error(
    form_attachment_download(fid = "f", url = url, un = un, pw = pw),
    "single non-empty"
  )
  testthat::expect_error(
    form_attachment_download(
      fid = "f",
      filename = "a.csv",
      dest = 123,
      url = url,
      un = un,
      pw = pw
    ),
    "single file path"
  )
})

# usethis::use_r("form_attachment_download")  # nolint
