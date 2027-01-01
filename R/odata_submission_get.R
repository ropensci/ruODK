#' Retrieve and rectangle form submissions, parse dates, geopoints, download and
#' link attachments.
#'
#' `r lifecycle::badge("stable")`
#'
#' @details \code{\link{odata_submission_get}} downloads submissions from
#' (default) the main form group (submission table) including any non-repeating
#' form groups, or from any other table as specified by parameter `table`.
#'
#' With parameter \code{parse=TRUE} (default), submission data is parsed into a
#' tibble. Any fields of type \code{dateTime} or \code{date} are parsed into
#' dates, with an optional parameter \code{tz} to specify the local timezone.
#'
#' A parameter \code{local_dir} (default: \code{media}) specifies a local
#' directory for downloaded attachment files.
#' Already existing, previously downloaded attachments will be retained.
#'
#' With parameter `wkt=TRUE`, spatial fields will be returned as WKT, rather
#' than GeoJSON. In addition, fields of type `geopoint` will be split into
#' latitude, longitude, and altitude, prefixed with the original field name.
#' E.g. a field `start_location` of type `geopoint` will be split into
#' `start_location_latitude`, `start_location_longitude`, and
#' `start_location_altitude`. The field name prefix will allow multiple fields
#' of type `geopoint` to be split into their components without naming
#' conflicts.
#'
#' Geotraces (lines) and gepshapes (polygons) will be retained in their original
#' format, plus columns of their first point's coordinate components as
#' provided by \code{\link{split_geotrace}} and \code{\link{split_geoshape}},
#' respectively.
#'
#' Entirely unpopulated form fields, as well as notes and form groups, will be
#' excluded from the resulting tibble.
#' Submitting at least one complete form instance will prevent the accidental
#' exclusion of an otherwise mostly empty form field.
#'
#' Submissions keep the values entered under the Form version used at entry.
#' The OData feed, however, uses only the current Form definition.
#' Fields that a previous version held at another path (removed, renamed, or
#' moved to another group or repeat) do not appear in the download.
#' \code{\link{odata_submission_get}} warns when previous published versions
#' hold such fields.
#' To include fields from all versions, use \code{\link{submission_export}}
#' with \code{deleted_fields = TRUE}.
#'
#' The only remaining manual step is to optionally join any sub-tables to the
#' master table.
#'
#' The parameter \code{verbose} enables diagnostic messages along the download
#' and parsing process.
#'
#' With parameter \code{parse=FALSE}, submission data is presented as nested
#' list, which is the R equivalent of the JSON structure returned from the API.
#' From there, \code{\link{odata_submission_rectangle}} can rectangle the data
#' into a tibble, and subsequent lines of \code{\link{handle_ru_datetimes}},
#' \code{\link{handle_ru_attachments}}, \code{\link{handle_ru_geopoints}},
#' \code{\link{handle_ru_geotraces}}, and \code{\link{handle_ru_geoshapes}}
#' parse dates, download and link file attachments, and extract coordinates from
#' geofields.
#' \code{ruODK} offers this manual and explicit pathway as an option to
#' investigate and narrow down unexpected or unwanted behaviour.
#'
#' @param table The submission EntityType, or in plain words, the table name.
#'   Default: \code{Submissions} (the main table).
#'   Change to \code{Submissions.GROUP_NAME} for repeating form groups.
#'   The group name can be found through \code{\link{odata_service_get}}.
#' @param skip The number of rows to be omitted from the results.
#'   Example: 10, default: \code{NA} (none skipped).
#' @param top The number of rows to return.
#'   Example: 100, default: \code{NA} (all returned).
#'   If more rows exist, ODK Central returns `@odata.nextLink` and ruODK warns.
#'   Request the next page or increase or remove `top`.
#' @param count If TRUE, an \code{@odata.count} property will be returned in the
#'   response from ODK Central. Default: \code{FALSE}.
#' @param wkt If TRUE, geospatial data will be returned as WKT (Well Known Text)
#'   strings. Default: \code{FALSE}, returns GeoJSON structures.
#'   Note that accuracy is only returned through GeoJSON.
#' @param expand If TRUE, all subtables will be expanded and included with
#'   column names containing the number of the repeat, the group name, and the
#'   field name. This parameter is supported from ODK Central v1.2 onwards and
#'   will be ignored on earlier versions of ODK Central. The version is inferred
#'   from the parameter `odkc_version`.
#'   Default: FALSE.
#' @param filter If provided, will filter responses to those matching the query.
#'   For an `odkc_version` below 1.1, this parameter will be discarded.
#'   As of ODK Central v1.5, the fields `system/submitterId`,
#'   `system/submissionDate`, `__system/updatedAt`  and `__system/reviewState`
#'   are available to reference.
#'   The operators `lt`, `lte`, `eq`, `neq`, `gte`, `gt`, `not`, `and`, and `or`
#'   are supported, and the built-in functions
#'   `now`, `year`, `month`, `day`, `hour`, `minute`, `second.`
#'   `ruODK` does not validate the query string given to `filter`.
#'   It is highly recommended to refer to the ODK Central API documentation
#'   as well as the
# nolint start
#'   [OData spec on filters](
#'   https://docs.oasis-open.org/odata/odata/v4.01/odata-v4.01-part1-protocol.html#_Toc31358948).
# nolint end
#'   for filter options and capabilities.
#' @param parse Whether to parse submission data based on form schema.
#'   Dates and datetimes will be parsed into local time.
#'   Attachments will be downloaded, and the field updated to the local file
#'   path.
#'   Point locations will be split into components; GeoJSON (\code{wkt=FALSE})
#'   will be split into latitude, longitude, altitude and accuracy
#'   (with anonymous field names), while WKT will be split into
#'   longitude, latitude,and altitude (missing accuracy) prefixed by
#'   the original field name.
#'   See details for the handling of geotraces and geoshapes.
#'   Default: TRUE.
#' @param download Whether to download attachments to \code{local_dir} or not.
#'   If in the future ODK Central supports hot-linking attachments,
#'   this parameter will replace attachment file names with their fully
#'   qualified attachment URL.
#'   Default: TRUE.
#' @param names_sep Used internally in
#'   `tidyr::unnest_wider(names_sep=names_sep)` when unnesting form groups.
#'   By default, nested form fields are prefixed with the group name and
#'   separated by `names_sep`.
#'   To omit the group name as prefix, use `names_sep=NULL`.
#'   Default: "_"
#' @param clean_names Whether to run `janitor::clean_names()` after unnesting
#'   form groups.
#'   Set `clean_names=FALSE` to preserve any non-standard `names_sep`.
#'   Default: TRUE.
#' @param orders (vector of character) Orders of datetime elements for
#'   lubridate.
#'   Default:
#'   \code{c("YmdHMS", "YmdHMSz", "Ymd HMS", "Ymd HMSz", "Ymd", "ymd")}.
#' @param local_dir The local folder to save the downloaded files to,
#'   default: \code{"media"}.
#' @template param-pid
#' @template param-fid
#' @template param-url
#' @template param-auth
#' @template param-odkcv
#' @template param-tz
#' @template param-retries
#' @template param-verbose
#' @return A list of lists.
#' \itemize{
#'  \item \code{value} contains the submissions as list of lists.
#'  \item \code{@odata.context} is the URL of the metadata.
#'  \item \code{@odata.count} is the total number of rows in the table.
#'  \item \code{@odata.nextLink} is present when \code{top} is set and more
#'    rows exist. ruODK warns and returns the current page.
#' }
# nolint start
#' @seealso \url{https://docs.getodk.org/central-api-odata-endpoints/#odata-form-service}
#' @seealso \url{https://docs.getodk.org/central-api-odata-endpoints/#data-document}
# nolint end
#' @family odata-api
#' @importFrom rlang %||%
#' @export
#' @examples
#' \dontrun{
#' # See vignette("setup") for setup and authentication options
#' # ruODK::ru_setup(svc = "....svc", un = "me@email.com", pw = "...")
#'
#' form_tables <- ruODK::odata_service_get()
#' data <- odata_submission_get() # default: main data table
#' data <- odata_submission_get(table = form_tables$url[1]) # same, explicitly
#' data_sub1 <- odata_submission_get(table = form_tables$url[2]) # sub-table 1
#' data_sub2 <- odata_submission_get(table = form_tables$url[3]) # sub-table 2
#'
#' # Skip one row, return the next 1 rows (top), include total row count
#' data <- odata_submission_get(
#'   table = form_tables$url[1],
#'   skip = 1,
#'   top = 1,
#'   count = TRUE
#' )
#'
#' # Filter submissions
#' data <- odata_submission_get(
#'   table = form_tables$url[1],
#'   filter = "year(__system/submissionDate) lt year(now())"
#' )
#' data <- odata_submission_get(
#'   table = form_tables$url[1],
#'   filter = "year(__system/submissionDate) lt 2020"
#' )
#'
#' # To include all of the month of January, you need to filter by either
#' # filter = "__system/submissionDate le 2020-01-31T23:59:59.999Z"
#' # or
#' # filter = "__system/submissionDate lt 2020-02-01".
#' # Instead of timezone UTC ("Z"), you can also filter by any other timezone.
#' }
odata_submission_get <- function(
  table = "Submissions",
  skip = NULL,
  top = NULL,
  count = FALSE,
  wkt = FALSE,
  expand = FALSE,
  filter = NULL,
  parse = TRUE,
  download = TRUE,
  names_sep = "_",
  clean_names = TRUE,
  orders = get_default_orders(),
  local_dir = "media",
  pid = get_default_pid(),
  fid = get_default_fid(),
  url = get_default_url(),
  un = get_default_un(),
  pw = get_default_pw(),
  odkc_version = get_default_odkc_version(),
  tz = get_default_tz(),
  retries = get_retries(),
  verbose = get_ru_verbose()
) {
  yell_if_missing(url, un, pw)

  #----------------------------------------------------------------------------#
  # Download submissions
  ru_msg_info("Downloading submissions...", verbose = verbose)

  # Building the query
  # Some query parameters are always valid to include
  qry <- list(
    `$count` = ifelse(count == FALSE, "false", "true"),
    `$wkt` = ifelse(wkt == FALSE, "false", "true")
  )

  # Some query parameters are only valid if non-NULL
  if (!is.null(skip)) {
    qry$`$skip` <- as.integer(skip)
    "Skipping first {as.integer(skip)} records" |>
      glue::glue() |>
      ru_msg_info(verbose = verbose)
  }
  if (!is.null(top)) {
    qry$`$top` <- as.integer(top)
    "Limiting to max {as.integer(top)} records" |>
      glue::glue() |>
      ru_msg_info(verbose = verbose)
  }
  # Some query parameters are only supported in later ODKC versions
  # ODKC >= 1.1
  if (semver_gt(odkc_version, "1.0.0") && !is.null(filter) && filter != "") {
    qry$`$filter` <- as.character(filter)
    "Filtering records with {as.character(filter)}" |>
      glue::glue() |>
      ru_msg_info(verbose = verbose)
  }

  # ODKC_VERSION >= 1.2
  if (semver_gt(odkc_version, "1.1.0") && !is.null(expand) && expand == TRUE) {
    qry$`$expand` <- "*"
    "Expanding all nested repeats" |>
      glue::glue() |>
      ru_msg_info(verbose = verbose)
  }

  # Catch-all seatbelt for https://github.com/ropensci/ruODK/issues/126
  # Thanks @mtyszler
  qry <- qry[qry != ""]

  sub <- ru_http_request(
    "GET",
    url,
    path = glue::glue(
      "v1/projects/{pid}/forms/{URLencode(fid, reserved = TRUE)}.svc/{table}"
    ),
    query = qry,
    un = un,
    pw = pw,
    retries = retries
  ) |>
    yell_if_error(url, un, pw) |>
    httr2::resp_body_json()

  warn_on_next_link(sub)

  ru_msg_success("Downloaded submissions.", verbose = verbose)

  if (parse == FALSE) {
    ru_msg_success("Returning unparsed submissions.", verbose = verbose)
    return(sub)
  }

  #----------------------------------------------------------------------------#
  # Get form schema
  ru_msg_info("Reading form schema...", verbose = verbose)

  fs <- form_schema(
    parse = TRUE,
    pid = pid,
    fid = fid,
    url = url,
    un = un,
    pw = pw,
    odkc_version = odkc_version,
    retries = retries
  )

  #----------------------------------------------------------------------------#
  # Warn when previous Form versions hold fields at paths absent from the
  # current version. The OData feed uses only the current Form definition,
  # so such values do not appear in the download. See
  # https://docs.getodk.org/central-forms/#updating-forms-to-a-new-version
  warn_on_schema_drift(
    current_schema = fs,
    pid = pid,
    fid = fid,
    url = url,
    un = un,
    pw = pw,
    odkc_version = odkc_version,
    retries = retries
  )

  #----------------------------------------------------------------------------#
  # Parse submission data
  ru_msg_info("Parsing submissions...", verbose = verbose)

  # Rectangle, handle date/times, attachments, geopoints, geotraces, geoshapes
  sub <- sub |>
    odata_submission_rectangle(
      form_schema = fs,
      names_sep = names_sep,
      clean_names = clean_names,
      verbose = verbose
    ) |>
    handle_ru_datetimes(
      form_schema = fs,
      verbose = verbose
    )

  if (download == TRUE) {
    fs::dir_create(local_dir)
    sub <- handle_ru_attachments(
      data = sub,
      form_schema = fs,
      local_dir = local_dir,
      pid = pid,
      fid = fid,
      url = url,
      un = un,
      pw = pw,
      retries = retries,
      verbose = verbose
    )
  }

  sub <- sub |>
    handle_ru_geopoints(
      form_schema = fs,
      wkt = wkt,
      verbose = verbose
    ) |>
    handle_ru_geotraces(
      form_schema = fs,
      wkt = wkt,
      verbose = verbose,
      odkc_version = odkc_version
    ) |>
    handle_ru_geoshapes(
      form_schema = fs,
      wkt = wkt,
      verbose = verbose,
      odkc_version = odkc_version
    )

  #
  # End parse submission data
  #----------------------------------------------------------------------------#
  ru_msg_success("Returning parsed submissions.", verbose = verbose)
  sub
}

#' Warn when previous Form versions hold fields missing from the current one.
#'
#' `r lifecycle::badge("experimental")`
#'
#' Central's OData feed uses only the current Form definition: fields that a
#' previous published version held at another path (removed, renamed, or
#' moved to another group or repeat) do not appear in the download, while the
#' stored Submission XML keeps their values.
#' This helper compares the paths of every published Form version against the
#' current schema and warns about paths that have no current equivalent.
#' To include fields from all versions, use \code{\link{submission_export}}
#' with \code{deleted_fields = TRUE}.
#'
#' Failures while listing versions or reading a version schema are ignored:
#' the check must never break a download.
#'
#' The warning is unconditional: it is not gated by `verbose`, as lost
#' values must never pass silently.
#'
#' @param current_schema The current form schema as returned by
#'   \code{\link{form_schema}}.
#' @template param-pid
#' @template param-fid
#' @template param-url
#' @template param-auth
#' @template param-odkcv
#' @template param-retries
#' @return `NULL`, invisibly.
#' @family odata-api
#' @keywords internal
warn_on_schema_drift <- function(
  current_schema,
  pid = get_default_pid(),
  fid = get_default_fid(),
  url = get_default_url(),
  un = get_default_un(),
  pw = get_default_pw(),
  odkc_version = get_default_odkc_version(),
  retries = get_retries()
) {
  vl <- tryCatch(
    form_version_list(
      pid = pid,
      fid = fid,
      url = url,
      un = un,
      pw = pw,
      retries = retries
    ),
    error = function(e) NULL
  )
  if (is.null(vl) || nrow(vl) <= 1L) {
    return(invisible(NULL))
  }

  current_paths <- current_schema$path
  missing_paths <- character(0)
  for (v in vl$version) {
    if (is.na(v)) {
      next
    }
    # The XForms specification allows blank strings as versions, which
    # Central addresses as `___`.
    vv <- if (identical(v, "")) "___" else v
    fsv <- tryCatch(
      form_schema(
        version = vv,
        pid = pid,
        fid = fid,
        url = url,
        un = un,
        pw = pw,
        odkc_version = odkc_version,
        retries = retries,
        verbose = FALSE
      ),
      error = function(e) NULL
    )
    if (is.null(fsv)) {
      next
    }
    missing_paths <- union(missing_paths, setdiff(fsv$path, current_paths))
  }

  if (length(missing_paths) == 0L) {
    return(invisible(NULL))
  }

  paths <- paste(missing_paths, collapse = ", ")
  warning(
    glue::glue(
      "The form has {nrow(vl)} published versions. ",
      "{length(missing_paths)} field path(s) from previous versions ",
      "are absent from the current version: {paths}. ",
      "The OData feed uses only the current form definition, ",
      "so submissions made under previous versions can miss values. ",
      "To include fields from all versions, use ",
      "submission_export(deleted_fields = TRUE)."
    ),
    call. = FALSE
  )
  invisible(NULL)
}

warn_on_next_link <- function(response) {
  next_link <- response[["@odata.nextLink"]]
  if (is.null(next_link)) {
    return(invisible(NULL))
  }
  rlang::warn(
    glue::glue(
      "ODK Central returned @odata.nextLink: {next_link}. ",
      "This response holds one page; more rows exist. ",
      "Request the next page or increase or remove $top."
    ),
    call. = FALSE
  )
  invisible(NULL)
}

# usethis::use_test("odata_submission_get") # nolint
