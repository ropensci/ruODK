test_that("attachment_get works", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )
  # nolint start
  # This is needed to run the tests for this file only
  # if (is.null(vcr::vcr_configuration()$write_disk_path)) {
  #   vcr::vcr_configure(write_disk_path = "../files")
  # }

  # wdp <- vcr::vcr_configuration()$write_disk_path
  # testthat::expect_true(
  #   fs::is_dir(wdp),
  #   label = glue::glue("VCR write_disk_path must exist: {wdp}")
  # )

  # t <- fs::path(wdp, "attachment_get")
  # fs::dir_create(t)
  # fs::dir_ls(t) %>% fs::file_delete()
  # nolint end
  t <- tempdir()

  # vcr::use_cassette("test_attachment_get0", {  # nolint
  fresh_raw <- odata_submission_get(
    pid = get_test_pid(),
    fid = get_test_fid(),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    parse = FALSE,
    verbose = TRUE
  )
  # })

  # vcr::use_cassette("test_attachment_get1", {  # nolint
  fresh_parsed <- fresh_raw |>
    odata_submission_rectangle() |>
    dplyr::mutate(
      # HTTPS request downloads a file  # nolint
      quadrat_photo = attachment_get(
        id,
        location_quadrat_photo,
        local_dir = t,
        pid = get_test_pid(),
        fid = get_test_fid(),
        url = get_test_url(),
        un = get_test_un(),
        pw = get_test_pw(),
        verbose = TRUE
      )
    )
  # }) # nolint

  # vcr::use_cassette("test_attachment_get2", {  # nolint
  fresh_parsed_sep <- fresh_raw |>
    odata_submission_rectangle() |>
    dplyr::mutate(
      quadrat_photo = attachment_get(
        id,
        location_quadrat_photo,
        local_dir = t,
        separate = TRUE,
        pid = get_test_pid(),
        fid = get_test_fid(),
        url = get_test_url(),
        un = get_test_un(),
        pw = get_test_pw(),
        verbose = TRUE
      )
    )
  # })  # nolint

  # Attachment paths should be character, not e.g. list (pmap outputs lists)
  testthat::expect_equal(class(fresh_parsed$quadrat_photo), "character")

  # submissions at the time of writing
  testthat::expect_gte(nrow(fresh_parsed), length(fresh_raw$value))
  testthat::expect_true(fs::file_exists(fresh_parsed$quadrat_photo[[1]]))
  testthat::expect_true(fs::file_exists(fresh_parsed_sep$quadrat_photo[[1]]))
})

test_that("attachment_url works", {
  uuid <- "uuid:c0f9ce58-4388-4e7b-98d7-feac459d2e12"
  fn <- "1558579592153.jpg"
  url <- get_test_url()
  pid <- get_test_pid()
  fid <- get_test_fid()

  expected_url <- paste0(
    url,
    "/v1/projects/",
    pid,
    "/forms/",
    URLencode(fid, reserved = TRUE),
    "/submissions/",
    URLencode(uuid, reserved = TRUE),
    "/attachments/",
    URLencode(fn, reserved = TRUE)
  )

  calculated_url <- ruODK:::attachment_url(
    uuid,
    fn,
    pid = pid,
    fid = fid,
    url = url
  )

  testthat::expect_equal(calculated_url, expected_url)
})

test_that("attachment_url encodes reserved characters in filename and uuid", {
  # Filenames come from ODK form submissions and may contain spaces and
  # reserved characters. Unencoded, these corrupt the URL (issue #66).
  url <- "https://example.com"
  pid <- 1
  fid <- "my form"
  uuid <- "uuid:abc"
  fn <- "my photo #1 (final).jpg"

  calculated <- ruODK:::attachment_url(
    uuid,
    fn,
    pid = pid,
    fid = fid,
    url = url
  )

  testthat::expect_equal(
    calculated,
    paste0(
      "https://example.com/v1/projects/1/",
      "forms/my%20form/submissions/uuid%3Aabc/",
      "attachments/my%20photo%20%231%20%28final%29.jpg"
    )
  )
})

test_that("get_one_attachment handles repeat download and NA filenames", {
  # This test checks behaviour upon multiple downloads of the same file.
  # Uncached, real-life behaviour is preferred here.
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  t <- withr::local_tempdir()
  testthat::expect_true(fs::dir_exists(t))

  url <- get_test_url()
  un <- get_test_un()
  pw <- get_test_pw()
  pid <- get_test_pid()
  fid <- get_test_fid()
  ruODK::ru_setup(url = url, un = un, pw = pw)
  iid <- ruODK::submission_list(pid = pid, fid = fid)$instance_id
  att_list <- ruODK::attachment_list(pid = pid, fid = fid, iid = iid)
  fn <- att_list$name[1]
  pth <- fs::path(t, fn)

  src <- ruODK:::attachment_url(
    iid,
    fn,
    pid = pid,
    fid = fid,
    url = url
  )

  # Happy path: get one attachment should work
  fn_local <- get_one_attachment(
    pth,
    fn,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )
  testthat::expect_true(fs::file_exists(pth))
  first_dl_time <- fs::file_info(fn_local)$modification_time
  testthat::expect_equal(fn_local, as.character(pth))

  # Happy, but faster: keep existing download
  fn_retained <- get_one_attachment(
    pth,
    fn,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )

  testthat::expect_true(fs::file_exists(pth))
  testthat::expect_equal(fn_retained, as.character(pth))
  testthat::expect_equal(first_dl_time, fs::file_info(pth)$modification_time)

  # Not happy, but tolerant: keep file at pth if exists
  get_one_attachment(
    pth,
    fn,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )

  gg <- get_one_attachment(
    pth,
    fn,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )

  testthat::expect_equal(gg, as.character(pth))
  testthat::expect_equal(first_dl_time, fs::file_info(pth)$modification_time)

  # Now make sure pth doesn't exist
  pth2 <- fs::path(t, NA) |> as.character()
  get_one_attachment(
    pth2,
    NA,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )

  gg <- get_one_attachment(
    pth2,
    NA,
    src,
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    verbose = TRUE
  )
  testthat::expect_true(is.na(gg))
})


test_that("attachment_get follows redirects", {
  tmp <- tempfile(fileext = ".txt")

  # httpbin returns "GET" as text after following redirect
  src <- "https://httpbin.org/redirect-to?url=https://httpbin.org/get"

  out <- get_one_attachment(
    pth = tmp,
    fn = "test.txt",
    src = src,
    url = "https://httpbin.org",
    un = "user", # dummy
    pw = "pass", # dummy
    retries = 1,
    verbose = FALSE
  )

  expect_true(fs::file_exists(out))
  content <- readLines(out, warn = FALSE)
  expect_true(any(grepl("https://httpbin.org/get", content)))
})


test_that("attachment_get warns on failed downloads", {
  tmp <- tempfile(fileext = ".txt")

  # httpbin answers 404 with an empty body
  src <- "https://httpbin.org/status/404"

  testthat::expect_warning(
    get_one_attachment(
      pth = tmp,
      fn = "test.txt",
      src = src,
      url = "https://httpbin.org",
      un = "user", # dummy
      pw = "pass", # dummy
      retries = 1,
      verbose = FALSE
    ),
    "Troubleshooting tips"
  )
})

test_that("get_one_attachment leaves no file behind on failed download", {
  local_offline_settings()
  t <- withr::local_tempdir()
  pth <- fs::path(t, "photo.jpg")
  src <- "http://example.com/photo.jpg"

  testthat::local_mocked_bindings(
    ru_http_request = function(..., dest = NULL) {
      if (!is.null(dest)) {
        writeBin(charToRaw("error-body"), dest)
      }
      httr2::response(404, body = charToRaw("{}"))
    }
  )

  testthat::expect_warning(
    out <- get_one_attachment(
      pth,
      "photo.jpg",
      src,
      url = "http://example.com",
      un = "u",
      pw = "p",
      verbose = FALSE
    ),
    "Troubleshooting tips"
  )
  testthat::expect_true(is.na(out))
  testthat::expect_false(fs::file_exists(pth))
  testthat::expect_length(fs::dir_ls(t), 0L)
})

test_that("get_one_attachment replaces a stale error file on success", {
  local_offline_settings()
  t <- withr::local_tempdir()
  pth <- fs::path(t, "photo.jpg")
  writeBin(raw(76), pth)
  src <- "http://example.com/photo.jpg"

  testthat::local_mocked_bindings(
    ru_http_request = function(..., dest = NULL) {
      writeBin(charToRaw("fresh-bytes"), dest)
      httr2::response(200)
    }
  )

  out <- get_one_attachment(
    pth,
    "photo.jpg",
    src,
    url = "http://example.com",
    un = "u",
    pw = "p",
    verbose = FALSE
  )
  testthat::expect_equal(out, as.character(pth))
  testthat::expect_equal(
    readBin(pth, "raw", file.info(pth)$size),
    charToRaw("fresh-bytes")
  )
  files <- fs::dir_ls(t)
  testthat::expect_length(files, 1L)
  testthat::expect_equal(fs::path_file(files), "photo.jpg")
})

test_that("get_one_attachment keeps an existing complete file", {
  local_offline_settings()
  t <- withr::local_tempdir()
  pth <- fs::path(t, "photo.jpg")
  writeBin(charToRaw("existing"), pth)

  testthat::local_mocked_bindings(
    ru_http_request = function(...) stop("download must not run")
  )

  out <- get_one_attachment(
    pth,
    "photo.jpg",
    "http://example.com/photo.jpg",
    url = "http://example.com",
    un = "u",
    pw = "p",
    verbose = FALSE
  )
  testthat::expect_equal(out, as.character(pth))
  testthat::expect_equal(
    readBin(pth, "raw", file.info(pth)$size),
    charToRaw("existing")
  )
})

test_that("attachment_get downloads pending files and keeps existing", {
  local_offline_settings()
  t <- withr::local_tempdir()
  existing <- fs::path(t, "existing.jpg")
  writeBin(charToRaw("old"), existing)
  seen <- new.env(parent = emptyenv())
  seen$n <- 0L
  seen$max_active <- 0L

  testthat::local_mocked_bindings(
    ru_perform_parallel = function(reqs, paths, max_active = 4L) {
      seen$n <- length(reqs)
      seen$max_active <- max_active
      lapply(seq_along(reqs), function(k) {
        writeBin(charToRaw("new"), paths[[k]])
        httr2::response(200)
      })
    }
  )

  out <- attachment_get(
    sid = c("uuid:1", "uuid:2", "uuid:3"),
    fn = c("existing.jpg", "a.jpg", "b.jpg"),
    local_dir = t,
    pid = 1,
    fid = "f",
    url = "http://example.com",
    un = "u",
    pw = "p",
    retries = 1,
    verbose = FALSE
  )

  testthat::expect_equal(seen$n, 2L)
  testthat::expect_lte(seen$max_active, 4L)
  testthat::expect_equal(
    out,
    as.character(fs::path(t, c("existing.jpg", "a.jpg", "b.jpg")))
  )
  testthat::expect_equal(
    readBin(existing, "raw", file.info(existing)$size),
    charToRaw("old")
  )
  testthat::expect_equal(
    readBin(fs::path(t, "a.jpg"), "raw", file.info(fs::path(t, "a.jpg"))$size),
    charToRaw("new")
  )
  testthat::expect_length(fs::dir_ls(t, all = TRUE), 3L)
})

test_that("attachment_get warns and returns NA for a failed file in a batch", {
  local_offline_settings()
  t <- withr::local_tempdir()

  testthat::local_mocked_bindings(
    ru_perform_parallel = function(reqs, paths, max_active = 4L) {
      names <- sub(
        ".*/",
        "",
        vapply(reqs, function(req) req$url, character(1))
      )
      lapply(seq_along(reqs), function(k) {
        if (names[[k]] == "bad.jpg") {
          writeBin(charToRaw("error-body"), paths[[k]])
          return(httr2::response(404, body = charToRaw("{}")))
        }
        writeBin(charToRaw("ok"), paths[[k]])
        httr2::response(200)
      })
    }
  )

  testthat::expect_warning(
    out <- attachment_get(
      sid = c("uuid:1", "uuid:2"),
      fn = c("bad.jpg", "good.jpg"),
      local_dir = t,
      pid = 1,
      fid = "f",
      url = "http://example.com",
      un = "u",
      pw = "p",
      retries = 1,
      verbose = FALSE
    ),
    "Troubleshooting tips"
  )
  testthat::expect_true(is.na(out[[1]]))
  testthat::expect_equal(out[[2]], as.character(fs::path(t, "good.jpg")))
  testthat::expect_false(fs::file_exists(fs::path(t, "bad.jpg")))
  testthat::expect_length(fs::dir_ls(t, all = TRUE), 1L)
})

test_that("attachment_get retries transient download errors", {
  local_offline_settings()
  t <- withr::local_tempdir()
  calls <- new.env(parent = emptyenv())
  calls$n <- 0L

  fake_http_error <- function(status) {
    structure(
      list(message = paste("HTTP", status), status = status),
      class = c(
        paste0("httr2_http_", status),
        "httr2_http",
        "httr2_error",
        "rlang_error",
        "error",
        "condition"
      )
    )
  }

  testthat::local_mocked_bindings(
    ru_perform_parallel = function(reqs, paths, max_active = 4L) {
      calls$n <- calls$n + 1L
      lapply(seq_along(reqs), function(k) {
        name <- sub(".*/", "", reqs[[k]]$url)
        if (calls$n == 1L && name == "b.jpg") {
          writeBin(charToRaw("partial"), paths[[k]])
          return(fake_http_error(503))
        }
        writeBin(
          charToRaw(paste0(name, "-attempt-", calls$n)),
          paths[[k]]
        )
        httr2::response(200)
      })
    }
  )

  out <- attachment_get(
    sid = c("uuid:1", "uuid:2"),
    fn = c("a.jpg", "b.jpg"),
    local_dir = t,
    pid = 1,
    fid = "f",
    url = "http://example.com",
    un = "u",
    pw = "p",
    retries = 2,
    verbose = FALSE
  )

  testthat::expect_equal(calls$n, 2L)
  testthat::expect_equal(
    out,
    as.character(fs::path(t, c("a.jpg", "b.jpg")))
  )
  b_path <- fs::path(t, "b.jpg")
  testthat::expect_equal(
    readBin(b_path, "raw", file.info(b_path)$size),
    charToRaw("b.jpg-attempt-2")
  )
  testthat::expect_length(fs::dir_ls(t, all = TRUE), 2L)
})

# usethis::use_r("attachment_get") # nolint
