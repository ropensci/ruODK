test_that("handle_ru_datetimes produces datetimes", {
  data("fq_raw")
  data("fq_form_schema")

  fq_with_dates <- fq_raw %>%
    ruODK::odata_submission_rectangle() %>%
    ruODK::handle_ru_datetimes(form_schema = fq_form_schema)

  # nolint start
  # fq_with_dates %>% purrr::map(class)
  # nolint end

  date_time_fields <- fq_form_schema %>%
    dplyr::filter(type == "dateTime") %>%
    magrittr::extract2("ruodk_name")

  if (length(date_time_fields) == 0) {
    rlang::warn(
      glue::glue(
        "test-handle_ru_datetimes needs test data",
        "with at least one dateTime field. Form schema:\n\n",
        "{knitr::kable(fq_form_schema)}"
      )
    )
  }

  # Is this a date?
  # https://i.imgur.com/NKRMXW4.jpg
  testthat::expect_equal(
    fq_with_dates %>% magrittr::extract2(date_time_fields[[1]]) %>% class(),
    c("POSIXct", "POSIXt")
  )
})

test_that("handle_ru_datetimes parses dateTime columns only (seeded)", {
  set.seed(14)
  instants <- as.POSIXct("2024-03-10 00:00:00", tz = "UTC") +
    sample(0:172800, 20)
  iso <- format(instants, "%Y-%m-%dT%H:%M:%S.000Z", tz = "UTC")
  instants[[5]] <- NA
  iso[[5]] <- NA_character_
  raw <- tibble::tibble(kept = letters[1:20], when = iso)
  fs <- tibble::tibble(
    name = "when",
    type = "dateTime",
    path = "/when",
    ruodk_name = "when",
    label = NA_character_
  )
  copy <- raw

  out <- handle_ru_datetimes(raw, form_schema = fs, tz = "America/New_York")
  testthat::expect_equal(nrow(out), 20L)
  testthat::expect_s3_class(out$when, "POSIXct")
  testthat::expect_identical(out$kept, raw$kept)
  testthat::expect_equal(
    as.numeric(out$when),
    as.numeric(instants)
  )
  testthat::expect_identical(raw, copy)
})

test_that("handle_ru_datetimes handles an empty dateTime column", {
  raw <- tibble::tibble(dt = character())
  fs <- tibble::tibble(
    name = "dt",
    type = "dateTime",
    path = "/dt",
    ruodk_name = "dt",
    label = NA_character_
  )
  out <- handle_ru_datetimes(raw, form_schema = fs, tz = "UTC")
  testthat::expect_equal(nrow(out), 0L)
  testthat::expect_s3_class(out$dt, "POSIXct")
})

# usethis::use_r("handle_ru_datetimess") # nolint
