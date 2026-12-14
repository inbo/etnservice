#' Get acoustic receiver data
#'
#' Get data for acoustic receivers, with options to filter results.
#'
#' @param credentials A list with the username and password to connect to the
#'   ETN database.
#' @param receiver_id Character (vector). One or more receiver identifiers.
#' @param status Character. One or more statuses, the allowed values are
#'   `active`, `available`, `broken`, `inactive`, `lost`, `returned` and `all`
#'   which will return all possible receivers regardless of status.
#'
#' @return A tibble with acoustic receiver data, sorted by `receiver_id`. See
#'   also [field
#'   definitions](https://inbo.github.io/etn/articles/etn_fields.html). Values
#'   for `owner_organization` will only be visible if you are member of the
#'   group.
#'
#' @export
#'
#' @examples
#' # Set credentials
#' credentials <- list(
#'    username = Sys.getenv("ETN_USER"),
#'    password = Sys.getenv("ETN_PWD")
#'  )
#'
#' # Get all acoustic receivers
#' get_acoustic_receivers(credentials)
#'
#' # Get lost and broken acoustic receivers
#' get_acoustic_receivers(credentials, status = c("lost", "broken"))
#'
#' # Get a specific acoustic receiver
#' get_acoustic_receivers(credentials, receiver_id = "VR2W-124070")
get_acoustic_receivers <- function(
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  ),
  receiver_id = NULL,
  status = c(
    "all",
    "active",
    "available",
    "broken",
    "inactive",
    "lost",
    "returned"
  )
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
  # Check connection
  check_connection(connection)

  # Check identifiers
  ids <- check_ids(list(receiver_id = receiver_id), credentials)
  receiver_id <- ids$receiver_id

  #Check status # Replace NULL with "all" and then handle all as NULL so we can
  #still use rlang::arg_match() and keep those as synonyms for no status filter
  rlang::arg_match(status %||% "all", multiple = TRUE)
  status <- if ("all" %in% status) {
    NULL
  } else {
    status
  }

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_receivers",
    receiver_ids = receiver_id,
    statuses = status,
    receiver_type = "acoustic_telemetry",
    credentials = credentials
  )

  query <- glue::glue_sql(
    "SELECT * FROM digital_twin.get_receivers({DBI::SQL(sql_fn_args)})",
    .con = connection
  )
  receivers <- DBI::dbGetQuery(connection, query)

  # Close connection
  DBI::dbDisconnect(connection)

  # Sort data
  receivers <-
    receivers |>
    dplyr::arrange(.data$receiver_id)

  # Return receivers
  dplyr::as_tibble(receivers)
}
