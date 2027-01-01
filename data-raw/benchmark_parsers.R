# Offline parser benchmarks. Run from the package root:
#   Rscript data-raw/benchmark_parsers.R
# Uses package data and mocked HTTP, so it needs no ODK Central stack.
# Prints one line per benchmark: name, iterations, seconds per iteration.

pkgload::load_all(".", quiet = TRUE)

benchmark <- function(label, expr, iterations = 5L) {
  expr <- substitute(expr)
  env <- parent.frame()
  eval(expr, env)
  elapsed <- system.time(
    for (i in seq_len(iterations)) {
      eval(expr, env)
    }
  )[["elapsed"]]
  cat(sprintf(
    "benchmark\t%s\titerations=%d\tseconds_per_iter=%.4f\n",
    label,
    iterations,
    elapsed / iterations
  ))
  invisible(elapsed)
}

load("data/fq_raw.rda")

raw_2000 <- fq_raw
raw_2000$value <- rep(fq_raw$value, 2000)
benchmark(
  "odata_submission_rectangle/rows=2000/cols=46",
  odata_submission_rectangle(raw_2000, verbose = FALSE),
  iterations = 3L
)

set.seed(1)
n_points <- 1000L
wkt_points <- sprintf(
  "POINT (%.3f %.3f %.2f)",
  stats::runif(n_points, -180, 180),
  stats::runif(n_points, -90, 90),
  stats::runif(n_points, 0, 1000)
)
points <- tibble::tibble(id = seq_len(n_points), loc = wkt_points)
benchmark(
  "split_geopoint/rows=1000/wkt",
  split_geopoint(points, "loc", wkt = TRUE),
  iterations = 5L
)

stamps <- format(
  as.POSIXct("2024-01-01", tz = "UTC") + seq_len(10000L) * 3600,
  "%Y-%m-%dT%H:%M:%SZ",
  tz = "UTC"
)
benchmark(
  "isodt_to_local/rows=10000",
  isodt_to_local(stamps, tz = "America/New_York"),
  iterations = 5L
)

# form_schema_ext parses a synthetic form with many fields and mocked HTTP,
# so the timing measures XML parsing and data frame assembly only.
n_fields <- 500L
fields <- paste0("f", seq_len(n_fields))
form_xml_text <- paste0(
  '<h:html xmlns="http://www.w3.org/2002/xforms" ',
  'xmlns:h="http://www.w3.org/1999/xhtml"><h:head><h:title>bench</h:title>',
  '<model><instance><data id="bench">',
  paste0("<", fields, "/>", collapse = ""),
  "</data></instance>",
  paste0(
    '<bind nodeset="/data/',
    fields,
    '" type="string"/>',
    collapse = ""
  ),
  "</model></h:head><h:body>",
  paste0(
    '<input ref="/data/',
    fields,
    '"><label>Field ',
    seq_len(n_fields),
    "</label></input>",
    collapse = ""
  ),
  "</h:body></h:html>"
)
schema_500 <- tibble::tibble(
  path = paste0("/", fields),
  name = fields,
  type = "string"
)
benchmark(
  "form_schema_ext/fields=500/languages=1",
  testthat::with_mocked_bindings(
    form_schema_ext(
      pid = 1,
      fid = "bench",
      url = "http://example.com",
      un = "u",
      pw = "p",
      odkc_version = "2023.5.1",
      verbose = FALSE
    ),
    form_schema = function(...) schema_500,
    form_xml = function(...) xml2::read_xml(form_xml_text),
    .package = "ruODK"
  ),
  iterations = 5L
)
