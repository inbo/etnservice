#' Get tag data
#'
#' Get data for tags, with options to filter results. Note that there
#' can be multiple records (`acoustic_tag_id`) per tag device
#' (`tag_serial_number`).
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param tag_serial_number Character (vector). One or more tag serial numbers.
#' @param tag_type Character (vector). `acoustic` or `archival`. Some tags are
#'   both, find those with `acoustic-archival`.
#' @param tag_subtype Character (vector). `animal`, `built-in`, `range` or
#'   `sentinel`.
#' @param acoustic_tag_id Character (vector). One or more acoustic tag
#'   identifiers, i.e. identifiers found in [get_acoustic_detections()].
#'
#' @return A tibble with tags data, sorted by `tag_serial_number`. See also
#'  [field definitions](https://inbo.github.io/etn/articles/etn_fields.html).
#'  Values for `owner_organization` and `owner_pi` will only be visible if you
#'  are member of the group.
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
#' # Get all tags
#' get_tags(credentials)
#'
#' # Get archival tags, including acoustic-archival
#' get_tags(credentials, tag_type = c("archival", "acoustic-archival"))
#'
#' # Get tags of specific subtype
#' get_tags(credentials, tag_subtype = c("built-in", "range"))
#'
#' # Get specific tags (note that these can return multiple records)
#' get_tags(credentials, tag_serial_number = "1187450")
#' get_tags(credentials, acoustic_tag_id = "A69-1601-16130")
#' get_tags(credentials, acoustic_tag_id = c("A69-1601-16129", "A69-1601-16130"))
get_tags <- function(credentials = list(
                       username = Sys.getenv("ETN_USER"),
                       password = Sys.getenv("ETN_PWD")
                     ),
                     tag_type = NULL,
                     tag_subtype = NULL,
                     tag_serial_number = NULL,
                     acoustic_tag_id = NULL) {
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

  # Check tag_serial_number
  if (!is.null(tag_serial_number)) {
    tag_serial_number <- check_value(
      as.character(tag_serial_number), # Cast to character
      list_tag_serial_numbers(credentials),
      "tag_serial_number"
    )
  }

  # Check tag_type
  if (!is.null(tag_type)) {
    tag_type <- check_value(
      tag_type,
      c("acoustic", "archival", "acoustic-archival"),
      "tag_type"
    )
  }

  # Check tag_subtype
  if (!is.null(tag_subtype)) {
    tag_subtype <- check_value(
      tag_subtype,
      c("animal", "built-in", "range", "sentinel"),
      "tag_subtype"
    )
  }

  # Check acoustic_tag_id
  if (!is.null(acoustic_tag_id)) {
    check_value(
      acoustic_tag_id,
      list_acoustic_tag_ids(credentials),
      "acoustic_tag_id"
    )
  }

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_tags",
    tag_serial_numbers = tag_serial_number,
    tag_types = tag_type,
    tag_subtypes = tag_subtype,
    acoustic_tag_ids = acoustic_tag_id,
    credentials = credentials
  )

  query <- glue::glue_sql(
    "SELECT * FROM digital_twin.get_tags({DBI::SQL(sql_fn_args)})",
    .con = connection
  )
  tags <- DBI::dbGetQuery(connection, query)

  # Close connection
  DBI::dbDisconnect(connection)

  # Sort data
  tags <-
    tags |>
    dplyr::arrange(factor(.data$tag_serial_number, levels = list_tag_serial_numbers(credentials)))

  dplyr::as_tibble(tags)
}
