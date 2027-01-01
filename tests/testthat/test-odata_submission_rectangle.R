test_that("odata_submission_rectangle works", {
  data("fq_raw")
  data_parsed <- odata_submission_rectangle(fq_raw, verbose = TRUE)

  # Field "device_id" is known part of fq_raw
  testthat::expect_equal(
    data_parsed$device_id[[1]],
    fq_raw$value[[1]]$device_id
  )

  # fq_raw has two submissions
  testthat::expect_equal(length(fq_raw$value), nrow(data_parsed))
})


test_that("odata_submission_rectangle parses GeoJSON to nested list", {
  # submission_rectangle calls form_schema and fails without credentials
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  # nolint start
  data("geo_fs") # parse T
  data("geo_gj_raw") # parse F, wkt F
  # data("geo_gj")      # parse T, wkt F
  # data("geo_wkt_raw") # parse F, wkt T
  # data("geo_wkt")     # parse T, wkt T
  # nolint end

  # Unparsed, rectangled, GeoJSON
  d <- geo_gj_raw %>%
    odata_submission_rectangle(form_schema = geo_fs, verbose = TRUE)

  d2 <- geo_gj_raw %>%
    odata_submission_rectangle(form_schema = geo_fs, verbose = TRUE) %>%
    # Trigger verbose messages
    handle_ru_geopoints(form_schema = geo_fs, verbose = TRUE) %>%
    handle_ru_geotraces(form_schema = geo_fs, verbose = TRUE) %>%
    handle_ru_geoshapes(form_schema = geo_fs, verbose = TRUE)

  geo_fields <- geo_fs %>%
    dplyr::filter(type %in% c("geopoint", "geotrace", "geoshape")) %>%
    magrittr::extract2("ruodk_name")

  # This test requires a form with geo fields
  testthat::expect_true(
    length(geo_fields) > 0,
    label = glue::glue(
      "test-handle_ru_geopoints needs test data",
      "with at least one geo field. Form schema:\n\n",
      "{knitr::kable(geo_fs)}"
    )
  )

  # GeoJSON should be nested lists
  for (i in seq_len(length(geo_fields))) {
    testthat::expect_true(
      is.list(d[[geo_fields[i]]]),
      label = glue::glue(
        "GeoJSON field {geo_fields[i]} should be a nested list"
      )
    )
  }
})

test_that("odata_submission_rectangle parses WKT as text", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  data("geo_fs") # parse T
  data("geo_wkt_raw") # parse F, wkt T

  # Unparsed, rectangled, GeoJSON
  d <- geo_wkt_raw %>%
    odata_submission_rectangle(form_schema = geo_fs)

  geo_fields <- geo_fs %>%
    dplyr::filter(type %in% c("geopoint", "geotrace", "geoshape")) %>%
    magrittr::extract2("ruodk_name")

  # This test requires a form with geo fields
  testthat::expect_true(
    length(geo_fields) > 0,
    label = glue::glue(
      "test-handle_ru_geopoints needs test data",
      "with at least one geo field. Form schema:\n\n",
      "{knitr::kable(geo_fs)}"
    )
  )

  # WKT should be character strings
  for (i in seq_len(length(geo_fields))) {
    testthat::expect_true(
      is.character(d[[geo_fields[i]]]),
      label = glue::glue("WKT field {geo_fields[i]} should be character")
    )
  }
})

test_that("odata_submission_rectangle works on non-spatial forms", {
  skip_if(
    Sys.getenv("ODKC_TEST_URL") == "",
    message = "Test server not configured"
  )

  fs <- form_schema(
    pid = get_test_pid(),
    fid = Sys.getenv("ODKC_TEST_FID_I8N2", unset = "I8n_label_choices"),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version()
  )

  sub_raw <- odata_submission_get(
    pid = get_test_pid(),
    fid = Sys.getenv("ODKC_TEST_FID_I8N2", unset = "I8n_label_choices"),
    url = get_test_url(),
    un = get_test_un(),
    pw = get_test_pw(),
    odkc_version = get_test_odkc_version(),
    parse = FALSE
  )

  sub <- sub_raw %>%
    odata_submission_rectangle(form_schema = fs, verbose = TRUE)

  expect_s3_class(sub, class = c("tbl_df", "tbl", "data.frame"))
})

test_that("odata_submission_rectangle handles an empty OData response", {
  out <- odata_submission_rectangle(list(value = list()), verbose = FALSE)
  testthat::expect_s3_class(out, "tbl_df")
  testthat::expect_equal(nrow(out), 0L)
})

test_that("odata_submission_rectangle keeps values when cleaned names collide", {
  fields <- c("a b", "a_b", "A-B", "a.b")
  rows <- lapply(1:2, function(i) {
    values <- paste0(c("space", "underscore", "dash", "dot"), "_", i)
    stats::setNames(as.list(values), fields)
  })
  raw <- list(value = rows)

  out <- odata_submission_rectangle(raw, verbose = FALSE)
  testthat::expect_equal(nrow(out), 2L)
  testthat::expect_equal(ncol(out), length(fields))
  testthat::expect_false(anyDuplicated(names(out)) > 0)
  testthat::expect_setequal(
    unlist(out[1, ], use.names = FALSE),
    unlist(rows[[1]], use.names = FALSE)
  )
  testthat::expect_setequal(
    unlist(out[2, ], use.names = FALSE),
    unlist(rows[[2]], use.names = FALSE)
  )

  # The column holding a first-row value holds the matching second-row value.
  first <- unlist(out[1, ], use.names = FALSE)
  for (j in seq_along(first)) {
    key <- sub("_[12]$", "", first[[j]])
    testthat::expect_equal(out[[j]][[2]], paste0(key, "_2"))
  }
})

test_that("odata_submission_rectangle keeps flat and nested name collisions", {
  raw <- list(
    value = list(
      list(grp_x = "flat_1", grp = list(x = "nested_1")),
      list(grp_x = "flat_2", grp = list(x = "nested_2"))
    )
  )

  out <- odata_submission_rectangle(raw, verbose = FALSE)
  testthat::expect_equal(nrow(out), 2L)
  testthat::expect_equal(ncol(out), 2L)
  testthat::expect_false(anyDuplicated(names(out)) > 0)
  testthat::expect_setequal(
    unlist(out[1, ], use.names = FALSE),
    c("flat_1", "nested_1")
  )
  testthat::expect_setequal(
    unlist(out[2, ], use.names = FALSE),
    c("flat_2", "nested_2")
  )
  flat_col <- which(vapply(out, function(col) col[[1]] == "flat_1", logical(1)))
  testthat::expect_length(flat_col, 1L)
  testthat::expect_equal(out[[flat_col]][[2]], "flat_2")
})

test_that("odata_submission_rectangle cleans nested __system fields", {
  raw <- list(
    value = list(
      list(id = "a", `__system` = list(submitterId = "u1", reviewState = NA)),
      list(
        id = "b",
        `__system` = list(submitterId = "u2", reviewState = "approved")
      )
    )
  )

  out <- odata_submission_rectangle(raw, verbose = FALSE)
  testthat::expect_equal(out$id, c("a", "b"))
  testthat::expect_equal(out$system_submitter_id, c("u1", "u2"))
  testthat::expect_equal(out$system_review_state, c(NA, "approved"))
})

test_that("odata_submission_rectangle fills missing and NULL fields with NA", {
  raw <- list(
    value = list(
      list(a = 1, b = "x"),
      list(a = 2),
      list(a = NULL, b = "z")
    )
  )

  out <- odata_submission_rectangle(raw, verbose = FALSE)
  testthat::expect_equal(out$a, c(1, 2, NA))
  testthat::expect_equal(out$b, c("x", NA, "z"))
})

test_that("odata_submission_rectangle honours clean_names and names_sep", {
  raw <- list(value = list(list(`Upper Field` = 1), list(`Upper Field` = 2)))
  clean <- odata_submission_rectangle(raw, verbose = FALSE)
  raw_names <- odata_submission_rectangle(
    raw,
    clean_names = FALSE,
    verbose = FALSE
  )
  testthat::expect_true("upper_field" %in% names(clean))
  testthat::expect_false("upper_field" %in% names(raw_names))
  testthat::expect_equal(clean$upper_field, c(1, 2))
  testthat::expect_equal(unname(unlist(raw_names)), c(1, 2))

  nested <- list(value = list(list(grp = list(x = 1)), list(grp = list(x = 2))))
  sep <- odata_submission_rectangle(
    nested,
    names_sep = ".",
    clean_names = FALSE,
    verbose = FALSE
  )
  testthat::expect_true("value.grp.x" %in% names(sep))
  testthat::expect_equal(sep[["value.grp.x"]], c(1, 2))
})

test_that("odata_submission_rectangle keeps colliding nested fields (seeded)", {
  for (seed in 1:30) {
    rows <- random_colliding_rows(seed, n_rows = 3L, depth = 2L)
    raw <- list(value = rows)
    copy <- raw

    out <- odata_submission_rectangle(raw, verbose = FALSE)
    leaves <- lapply(rows, colliding_leaf_values)

    testthat::expect_equal(nrow(out), 3L)
    testthat::expect_equal(ncol(out), length(leaves[[1]]))
    testthat::expect_false(anyDuplicated(names(out)) > 0)

    for (i in seq_len(3L)) {
      testthat::expect_setequal(
        unlist(out[i, ], use.names = FALSE),
        leaves[[i]]
      )
    }

    # Values never shift between columns across rows.
    first_values <- unlist(out[1, ], use.names = FALSE)
    for (j in seq_along(first_values)) {
      leaf_pos <- match(first_values[[j]], leaves[[1]])
      column_values <- vapply(
        seq_len(3L),
        function(i) out[[j]][[i]],
        character(1)
      )
      expected_values <- vapply(
        seq_len(3L),
        function(i) leaves[[i]][[leaf_pos]],
        character(1)
      )
      testthat::expect_equal(column_values, expected_values)
    }

    testthat::expect_identical(raw, copy)
  }
})
# usethis::use_r("odata_submission_rectangle") # nolint
