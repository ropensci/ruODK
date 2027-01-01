test_that("isodt_to_local parses UTC into the requested timezone", {
  x <- c("2024-03-10T01:30:00Z", "2024-03-10T07:30:00Z")
  out <- isodt_to_local(x, tz = "America/New_York")

  testthat::expect_s3_class(out, "POSIXct")
  testthat::expect_equal(attr(out, "tzone"), "America/New_York")
  testthat::expect_equal(
    as.numeric(out),
    as.numeric(as.POSIXct(
      c("2024-03-10 01:30:00", "2024-03-10 07:30:00"),
      tz = "UTC"
    ))
  )
  testthat::expect_equal(
    format(out, "%Y-%m-%d %H:%M %Z", tz = "America/New_York"),
    c("2024-03-09 20:30 EST", "2024-03-10 03:30 EDT")
  )
})

test_that("isodt_to_local handles DST boundaries", {
  spring <- c(
    "2024-03-10T06:59:59Z",
    "2024-03-10T07:00:00Z",
    "2024-11-03T05:59:59Z",
    "2024-11-03T06:00:00Z"
  )
  out <- isodt_to_local(spring, tz = "America/New_York")
  testthat::expect_equal(
    format(out, "%Y-%m-%d %H:%M:%S %Z", tz = "America/New_York"),
    c(
      "2024-03-10 01:59:59 EST",
      "2024-03-10 03:00:00 EDT",
      "2024-11-03 01:59:59 EDT",
      "2024-11-03 01:00:00 EST"
    )
  )

  southern <- c("2024-04-06T16:29:59Z", "2024-04-06T16:30:00Z")
  out_south <- isodt_to_local(southern, tz = "Australia/Adelaide")
  testthat::expect_equal(
    format(out_south, "%Y-%m-%d %H:%M:%S %Z", tz = "Australia/Adelaide"),
    c("2024-04-07 02:59:59 ACDT", "2024-04-07 02:00:00 ACST")
  )
})

test_that("isodt_to_local preserves instants for random timestamps (seeded)", {
  set.seed(20240310)
  days <- seq(
    as.POSIXct("2024-01-01", tz = "UTC"),
    as.POSIXct("2024-12-31", tz = "UTC"),
    by = "day"
  )
  instants <- sample(days, 50) + sample(0:86399, 50, replace = TRUE)
  x <- format(instants, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

  for (tz in c("UTC", "America/New_York", "Australia/Adelaide")) {
    out <- isodt_to_local(x, tz = tz)
    testthat::expect_equal(length(out), length(x))
    testthat::expect_equal(as.numeric(out), as.numeric(instants))
    testthat::expect_equal(attr(out, "tzone"), tz)
  }
})

test_that("isodt_to_local preserves NA and empty values", {
  out <- isodt_to_local(c(NA, "", "2024-01-01T00:00:00Z"), tz = "UTC")
  testthat::expect_true(is.na(out[[1]]))
  testthat::expect_true(is.na(out[[2]]))
  testthat::expect_false(is.na(out[[3]]))
})
