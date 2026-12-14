#' Get project data
#'
#' Get data for a project type, with options to filter results.
#'
#' @param project_code Character (vector). One or more project codes.
#'   Case-insensitive. Defaults to `NULL` (return all projects for a type).
#' @param project_type Character. One of `"acoustic"`, `"animal"`, `"archival"`
#'   or `"cpod"`. Defaults to `"all"`. If set to `"all"` projects of any
#'   type will be returned.
#' @param moratorium Logical. Include projects under moratorium. Defaults to
#'   `TRUE`.
#' @param include_otn Logical. Include OTN projects. Defaults to `TRUE`.
#' @param credentials A list with the username and password to connect to the
#'   ETN database. Defaults to the `ETN_USER` and `ETN_PWD` environment
#'   variables.
#'
#' @details Explicit `NULL` for `moratorium` or `include_otn` is treated as
#'   `TRUE`. By default as much data is returned as possible.
#'
#' @return A tibble with project data, sorted by `project_code`.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # Set credentials
#' credentials <- list(
#'   username = Sys.getenv("ETN_USER"),
#'   password = Sys.getenv("ETN_PWD")
#' )
#'
#' # Get all animal projects
#' etnservice:::get_projects(project_type = "animal", credentials = credentials)
#'
#' # Get a specific acoustic project
#' etnservice:::get_projects(
#'   project_code = "demer",
#'   project_type = "acoustic",
#'   credentials = credentials
#' )
#' }
get_projects <- function(
  project_code = NULL,
  project_type = c("all", "acoustic", "animal", "archival", "cpod"),
  moratorium = TRUE,
  include_otn = TRUE,
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  )
) {
  check_credentials(credentials)
  # Set default behaviour for missing moratorium and include_otn values
  if (is.null(moratorium)) {
    moratorium <- TRUE
  }
  if (is.null(include_otn)) {
    include_otn <- TRUE
  }

  # Check moratorium and otn_arguments
  assertthat::assert_that(
    assertthat::is.flag(moratorium),
    !is.na(moratorium),
    assertthat::is.flag(include_otn),
    !is.na(include_otn)
  )

  # Check project_type and find corresponding project_code argument for
  # check_ids
  project_type <- rlang::arg_match(project_type)
  ## if project_type is set to "all", no
  if (project_type == "all" & is.null(project_code)) {
    project_type <- NULL
  } else if (project_type == "all" & !is.null(project_code)) {
    rlang::abort(
      "Please provide a `project_type` when providing a `project_code`",
      class = "etn_project_code_without_type"
    )
  }
  project_code_args <- c(
    acoustic = "acoustic_project_code",
    animal = "animal_project_code",
    archival = "archival_project_code",
    cpod = "cpod_project_code"
  )

  # Check project code with check_ids helper
  if (!is.null(project_code)) {
    code_arg <- unname(project_code_args[[project_type]])
    ids <- check_ids(
      purrr::set_names(list(project_code), code_arg),
      credentials = credentials,
      include_moratorium = moratorium,
      include_otn = include_otn
    )
    project_code <- ids[[code_arg]]
  }

  # Create connection
  connection <- connect_to_etn(credentials$username, credentials$password)

  withr::defer(
    if (DBI::dbIsValid(connection)) {
      DBI::dbDisconnect(connection)
    }
  )

  check_connection(connection)

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_projects",
    acoustic_project_code = project_code,
    project_type = project_type,
    moratorium = moratorium,
    include_otn = include_otn,
    credentials = credentials
  )

  query <-
    glue::glue_sql(
      "SELECT * FROM digital_twin.get_projects({DBI::SQL(sql_fn_args)})",
      .con = connection
    )
  projects <-
    DBI::dbGetQuery(conn = connection, statement = query)

  # Clean up the database return, sort it and return as tibble
  projects |>
    dplyr::arrange(.data$project_code) |>
    dplyr::as_tibble()
}
