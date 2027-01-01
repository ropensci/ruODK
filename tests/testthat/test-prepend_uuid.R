test_that("prepend_uuid works", {
  stuff <- "sdfsdf"
  uuid_stuff <- glue::glue("uuid:{stuff}") %>% as.character(.)
  expect_equal(uuid_stuff, prepend_uuid(stuff))
})


test_that("prepend_uuid undoes strip_uuid", {
  stuff <- "sdfsdf"
  uuid_stuff <- prepend_uuid(stuff)
  uuid_stuff_stripped <- strip_uuid(uuid_stuff)
  expect_equal(stuff, uuid_stuff_stripped)
})

test_that("strip_uuid is idempotent and inverts prepend_uuid (seeded)", {
  set.seed(7)
  strings <- vapply(
    1:25,
    function(i) {
      paste(
        sample(c(letters, 0:9), sample(1:12, 1), replace = TRUE),
        collapse = ""
      )
    },
    character(1)
  )

  out <- strip_uuid(prepend_uuid(strings))
  testthat::expect_equal(out, strings)
  testthat::expect_equal(strip_uuid(out), out)
})
