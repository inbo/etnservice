#' Get cpod project data
#'
#' Get data for cpod projects, with options to filter results.
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param cpod_project_code Character (vector). One or more cpod project
#'   codes. Case-insensitive.
#'
#' @return A tibble with animal project data, sorted by `project_code`. See
#'   also
#'   [field definitions](https://inbo.github.io/etn/articles/etn_fields.html).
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
#' # Get all animal projects
#' get_cpod_projects(credentials)
#'
#' # Get a specific animal project
#' get_cpod_projects(credentials, cpod_project_code = "cpod-lifewatch")
get_cpod_projects <- function(credentials = list(
                                username = Sys.getenv("ETN_USER"),
                                password = Sys.getenv("ETN_PWD")
                              ),
                              cpod_project_code = NULL) {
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

  # Check cpod_project_code
  if (!is.null(cpod_project_code)) {
    cpod_project_code <- check_value(
      cpod_project_code,
      list_cpod_project_codes(credentials),
      "cpod_project_code",
      lowercase = TRUE
    )
  }

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_projects",
    acoustic_project_code = cpod_project_code,
    project_type = "cpod",
    credentials = credentials
  )

  query <- glue::glue_sql(
    "SELECT * FROM digital_twin.get_projects(
      {DBI::SQL(sql_fn_args)}, p_moratorium => TRUE, p_include_otn => TRUE
    )",
    .con = connection
  )
  projects <- DBI::dbGetQuery(connection, query)

  # Close connection
  DBI::dbDisconnect(connection)

  # Sort data
  projects <-
    projects |>
    dplyr::arrange(.data$project_code)

  # Return data
  dplyr::as_tibble(projects)
}
