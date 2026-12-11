#' Getting a single page of a multi page acoustic detections query
#'
#' A view was implemented that returns the next primary key id, this allows for
#' optimized page wise detections querying to the database as no offset needs to
#' be included.
#'
#' @param credentials A list with the username and password to connect to the
#'   ETN database.
#' @param next_id_pk The next primary key to fetch. All detections have a
#'   sequential id, this key allows us to read the view top to bottom, but
#'   filter out any records with lower detection_ids the one we've already
#'   fetched. By default, start reading at the first detection. Returned records
#'   have a detection_id higher than next_id_pk.
#' @param page_size The number of records to retrieve.
#' @param start_date Character. Start date (inclusive) in ISO 8601 format (
#'   `yyyy-mm-dd`, `yyyy-mm` or `yyyy`).
#' @param end_date Character. End date (exclusive) in ISO 8601 format (
#'   `yyyy-mm-dd`, `yyyy-mm` or `yyyy`).
#' @param tag_serial_number Character (vector). One or more tag serial numbers.
#' @param acoustic_tag_id Character (vector). One or more acoustic tag ids.
#' @param animal_project_code Character (vector). One or more animal project
#'   codes. Case-insensitive.
#' @param scientific_name Character (vector). One or more scientific names.
#' @param acoustic_project_code Character (vector). One or more acoustic project
#'   codes. Case-insensitive.
#' @param deployment_id Character (vector). One or more deployment ids.
#' @param receiver_id Character (vector). One or more receiver identifiers.
#' @param station_name Character (vector). One or more deployment station names.
#' @param count Logical. If set to `TRUE` a data.frame is returned with a single
#'   column: the count of the number of records returned by the query.
#'   `page_size` is ignored and `next_id_pk` must be `0`.
#' @param ... Additional arguments passed to the function. Not used. Handy if
#'   extra arguments are passed as a side effect of `do.call()`
#'
#' @return A tibble with acoustic detections data, with length `page_size` or
#'   smaller. Including a column with the primary key of the next detection.
#'
#' @export
get_acoustic_detections_page <- function(
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  ),
  next_id_pk = 0,
  page_size = 100000,
  start_date = NULL,
  end_date = NULL,
  tag_serial_number = NULL,
  acoustic_tag_id = NULL,
  animal_project_code = NULL,
  scientific_name = NULL,
  acoustic_project_code = NULL,
  deployment_id = NULL,
  receiver_id = NULL,
  station_name = NULL,
  count = FALSE,
  ...
) {
  # Check if credentials object has right shape
  check_credentials(credentials)

  # Create connection object
  connection <- connect_to_etn(credentials$username, credentials$password)

  # Ensure the connection is closed when the function exits, even when it fails.
  withr::defer(
    if (DBI::dbIsValid(connection)) {
      DBI::dbDisconnect(connection)
    }
  )

  # Check if we can make a connection
  check_connection(connection)

  # Argument checks and conversion to query elements -----
  # Check next_id_pk: positive scalar integer
  assertthat::assert_that(assertthat::is.count(next_id_pk) || next_id_pk == 0L)

  # Check start_date
  if (!is.null(start_date)) {
    start_date <- check_date_time(start_date, "start_date")
    start_date_query <- glue::glue_sql(
      "det.datetime >= {start_date}",
      .con = connection
    )
  }

  # Check end_date
  if (!is.null(end_date)) {
    end_date <- check_date_time(end_date, "end_date")
    end_date_query <- glue::glue_sql(
      "det.datetime < {end_date}",
      .con = connection
    )
  }

  # Check identifiers
  ids <- check_ids(
    list(
      tag_serial_number = tag_serial_number,
      acoustic_tag_id = acoustic_tag_id,
      animal_project_code = animal_project_code,
      scientific_name = scientific_name,
      acoustic_project_code = acoustic_project_code,
      deployment_id = deployment_id,
      receiver_id = receiver_id,
      station_name = station_name
    ),
    credentials
  )
  tag_serial_number <- ids$tag_serial_number
  acoustic_tag_id <- ids$acoustic_tag_id
  animal_project_code <- ids$animal_project_code
  scientific_name <- ids$scientific_name
  acoustic_project_code <- ids$acoustic_project_code
  deployment_id <- ids$deployment_id
  receiver_id <- ids$receiver_id
  station_name <- ids$station_name

  # Check limit: page_size
  assertthat::assert_that(assertthat::is.count(page_size))
  assertthat::assert_that(assertthat::is.flag(count))
  ## When counting, we need to start from the first record, or the count will
  ## not be accurate.
  assertthat::assert_that(
    assertthat::is.number(next_id_pk),
    msg = "`next_id_pk` must be a single number."
  )
  # Counting must start from the first record, otherwise the count is partial.
  assertthat::assert_that(
    !count || next_id_pk == 0,
    msg = "`next_id_pk` must be 0 when `count = TRUE`."
  )
  if (count) {
    rlang::is_missing(next_id_pk)
  }

  # Query creation and execution -----
  # Build the query to fetch the next page

  ## Select view to query from -----

  # If we have animal information, use acoustic.detections_animal view,
  # otherwise use the acoustic.detections_network view.

  if (!is.null(animal_project_code) || !is.null(scientific_name)) {
    # If either animal_project_code or scientific_name are provided, use the
    # animal view
    db_fn_to_use <- "get_detections_animal"
  } else {
    db_fn_to_use <- "get_detections_network"
  }

  ## Build query -----
  # Build query
  sql_fn_args <- format_sql_args(
    fn = db_fn_to_use,
    # Avoid scientific notation, use DBI so we can page beyond id_pk over the
    # integer limit
    next_id_pk = DBI::SQL(format(next_id_pk, scientific = FALSE)),
    # If we are counting, can't set a LIMIT or we'll only count up to the limit.
    # Na_integer_ should evaluate to NULL which is no limit, if we pass NULL,
    # the argument will get filtered out by format_sql_args().
    limit_query = if (count) NA_integer_ else as.integer(page_size),
    start_date = start_date,
    end_date = end_date,
    tag_serial_number = tag_serial_number,
    acoustic_tag_id = acoustic_tag_id,
    animal_project_code = animal_project_code,
    scientific_name = scientific_name,
    acoustic_project_code = acoustic_project_code,
    deployment_id = deployment_id,
    receiver_id = receiver_id,
    station_name = station_name,
    credentials = credentials
  )

  query <- glue::glue_sql(
    "SELECT",
    ifelse(count, " COUNT(*)", " *"),
    " FROM digital_twin.{DBI::SQL(db_fn_to_use)}({DBI::SQL(sql_fn_args)})",
    .con = connection
  )

  # Execute query -----
  returned_page <- DBI::dbGetQuery(connection, query)

  # Close connection -----
  DBI::dbDisconnect(connection)

  # Return query result (mapped or not)
  return(dplyr::as_tibble(returned_page))
}
