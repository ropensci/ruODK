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
