# Give offline tests non-empty ODK Central settings so argument-validation and
# mocked-HTTP tests never read real credentials from the environment. Values
# revert when the calling test ends.
local_offline_settings <- function(env = parent.frame()) {
  withr::local_envvar(
    ODKC_URL = "http://localhost",
    ODKC_PID = "1",
    ODKC_FID = "form",
    ODKC_UN = "user",
    ODKC_PW = "password",
    ODKC_TEST_URL = "http://localhost",
    ODKC_TEST_PID = "1",
    ODKC_TEST_FID = "form",
    ODKC_TEST_UN = "user",
    ODKC_TEST_PW = "password",
    .local_envir = env
  )
}

# Build a Form or Entity List ID with a random suffix so two tests that start
# in the same second cannot collide on the server.
unique_test_id <- function(prefix) {
  paste0(
    prefix,
    "_",
    format(Sys.time(), "%Y%m%d%H%M%S"),
    "_",
    gsub("[^a-z0-9]", "", substr(ru_uuid(), 6, 13))
  )
}
