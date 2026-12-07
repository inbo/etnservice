#' Get animal project data
#'
#' Get data for animal projects, with options to filter results.
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param animal_project_code Character (vector). One or more animal project
#'   codes. Case-insensitive.
#' @param include_moratorium Logical. Include projects under moratorium and
#'   projects with an unknown moratorium status. Defaults to `TRUE`.
#' @param include_otn Logical. Include OTN projects and projects with an unknown
#'   source. Defaults to `TRUE`.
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
#' get_animal_projects(credentials)
#'
#' # Get a specific animal project
#' get_animal_projects(credentials, animal_project_code = "2014_demer")
get_animal_projects <- function(credentials = list(
                                  username = Sys.getenv("ETN_USER"),
                                  password = Sys.getenv("ETN_PWD")
                                ),
                                animal_project_code = NULL,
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

  # Check animal_project_code
  if (!is.null(animal_project_code)) {
    animal_project_code <- check_value(
      animal_project_code,
      list_animal_project_codes(
        credentials,
        include_moratorium = include_moratorium,
        include_otn = include_otn
      ),
      "animal_project_code",
      lowercase = TRUE
    )
  }

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_projects",
    acoustic_project_code = animal_project_code,
    project_type = "animal",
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

  dplyr::as_tibble(projects)
}
