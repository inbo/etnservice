#' Get cpod project data
#'
#' Get data for cpod projects, with options to filter results.
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param cpod_project_code Character (vector). One or more cpod project
#'   codes. Case-insensitive.
#' @param include_moratorium Logical. Include projects under moratorium and
#'   projects with an unknown moratorium status. Defaults to `TRUE`.
#' @param include_otn Logical. Include OTN projects and projects with an unknown
#'   source. Defaults to `TRUE`.
#'
#' @return A tibble with CPOD project data, sorted by `project_code`. See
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
#' # Get all CPOD projects
#' get_cpod_projects(credentials)
#'
#' # Get a specific CPOD project
#' get_cpod_projects(credentials, cpod_project_code = "cpod-lifewatch")
get_cpod_projects <- function(credentials = list(
                                username = Sys.getenv("ETN_USER"),
                                password = Sys.getenv("ETN_PWD")
                              ),
                              cpod_project_code = NULL,
                              include_moratorium = TRUE,
                              include_otn = TRUE) {
  # Check if credentials object has right shape
  check_credentials(credentials)
  assertthat::assert_that(
    assertthat::is.flag(include_moratorium),
    !is.na(include_moratorium),
    assertthat::is.flag(include_otn),
    !is.na(include_otn)
  )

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
      list_cpod_project_codes(
        credentials,
        include_moratorium = include_moratorium,
        include_otn = include_otn
      ),
      "cpod_project_code",
      lowercase = TRUE
    )
  }

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_projects",
    acoustic_project_code = cpod_project_code,
    project_type = "cpod",
    moratorium = include_moratorium,
    include_otn = include_otn,
    credentials = credentials
  )

  query <- glue::glue_sql(
    "SELECT * FROM digital_twin.get_projects({DBI::SQL(sql_fn_args)})",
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
