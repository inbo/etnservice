#' List all available acoustic project codes
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param include_moratorium Logical. Include projects under moratorium and
#'   projects with an unknown moratorium status. Defaults to `TRUE`.
#' @param include_otn Logical. Include OTN projects and projects with an unknown
#'   source. Defaults to `TRUE`.
#'
#' @return A vector of unique acoustic project codes.
#'
#' @export
list_acoustic_project_codes <- function(credentials = list(
                                          username = Sys.getenv("ETN_USER"),
                                          password = Sys.getenv("ETN_PWD")
                                        ),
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

  check_connection(connection)

  sql_fn_args <- format_sql_args(
    fn = "get_projects",
    project_type = "acoustic",
    moratorium = include_moratorium,
    include_otn = include_otn,
    credentials = credentials
  )
  query <- glue::glue_sql("
    SELECT DISTINCT project_code
    FROM digital_twin.get_projects({DBI::SQL(sql_fn_args)})
    ",
    .con = connection
  )
  data <- DBI::dbGetQuery(connection, query)

  # Close connection
  DBI::dbDisconnect(connection)

  # Return acoustic_project_codes
  stringr::str_sort(data$project_code)
}
