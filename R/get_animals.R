#' Get animal data
#'
#' Get data for animals, with options to filter results. Associated tag
#' information is available in columns starting with `tag` and
#' `acoustic_tag_id`. If multiple tags are associated with a single animal,
#' the information is comma-separated.
#'
#' @param credentials A list with the username and password to connect to the ETN database.
#' @param animal_id Integer (vector). One or more animal identifiers.
#' @param animal_project_code Character (vector). One or more animal project
#'   codes. Case-insensitive.
#' @param tag_serial_number Character (vector). One or more tag serial numbers.
#' @param scientific_name Character (vector). One or more scientific names.
#'
#' @return A tibble with animals data, sorted by `animal_project_code`,
#' `release_date_time` and `tag_serial_number`. See also
#'  [field definitions](https://inbo.github.io/etn/articles/etn_fields.html).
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
#' # Get all animals
#' get_animals(credentials)
#'
#' # Get specific animals
#' get_animals(credentials, animal_id = 305) # Or string value "305"
#' get_animals(credentials, animal_id = c(304, 305, 2827))
#'
#' # Get animals from specific animal project(s)
#' get_animals(credentials, animal_project_code = "2014_demer")
#' get_animals(credentials, animal_project_code = c("2014_demer", "2015_dijle"))
#'
#' # Get animals associated with a specific tag_serial_number
#' get_animals(credentials, tag_serial_number = "1187450")
#'
#' # Get animals of specific species (across all projects)
#' get_animals(credentials, scientific_name = c("Rutilus rutilus", "Silurus glanis"))
#'
#' # Get animals of a specific species from a specific project
#' get_animals(credentials, animal_project_code = "2014_demer", scientific_name = "Rutilus rutilus")
get_animals <- function(
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  ),
  animal_id = NULL,
  tag_serial_number = NULL,
  animal_project_code = NULL,
  scientific_name = NULL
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

  # Check animal_id
  if (!is.null(animal_id)) {
    animal_id <- check_value(
      animal_id,
      list_animal_ids(credentials),
      "animal_id"
    )
    animal_id_query <- glue::glue_sql(
      "animal.id_pk IN ({animal_id*})",
      .con = connection
    )
    # animal_id_query seems to work correctly with integers or strings: 'animal_id IN (\'304\')'
  }

  # Check animal_project_code
  if (!is.null(animal_project_code)) {
    animal_project_code <- check_value(
      animal_project_code,
      list_animal_project_codes(credentials),
      "animal_project_code",
      lowercase = TRUE
    )
    animal_project_code_query <- glue::glue_sql(
      "LOWER(animal_project.projectcode) IN ({animal_project_code*})",
      .con = connection
    )
  }

  # Check tag_serial_number
  if (!is.null(tag_serial_number)) {
    tag_serial_number <- check_value(
      as.character(tag_serial_number), # Cast to character
      list_tag_serial_numbers(credentials),
      "tag_serial_number"
    )
    tag_serial_number_query <- glue::glue_sql(
      "tag.tag_serial_number IN ({tag_serial_number*})",
      .con = connection
    )
  }

  # Check scientific_name
  if (!is.null(scientific_name)) {
    scientific_name <- check_value(
      scientific_name,
      list_scientific_names(credentials),
      "scientific_name"
    )
    scientific_name_query <- glue::glue_sql(
      "animal.scientific_name IN ({scientific_name*})",
      .con = connection
    )
  }

  tag_sql <- glue::glue_sql(
    readr::read_file(system.file("sql", "tag.sql", package = "etnservice")),
    .con = connection
  )

  # Build query
  sql_fn_args <- format_sql_args(
    fn = "get_animals",
    animal_ids = animal_id,
    tag_serial_numbers = tag_serial_number,
    animal_project_codes = animal_project_code,
    scientific_names = scientific_name,
    credentials = credentials
  )
  query <- glue::glue_sql(
    "SELECT * FROM digital_twin.get_animals({DBI::SQL(sql_fn_args)})",
    .con = connection
  )
  animals <- DBI::dbGetQuery(connection, query)

  # Close connection
  DBI::dbDisconnect(connection)

  # Collapse tag information, to obtain one row = one animal
  tag_cols <-
    animals |>
    dplyr::select(
      dplyr::starts_with("tag"),
      dplyr::starts_with("acoustic_tag_id")
    ) |>
    names()
  other_cols <-
    animals |>
    dplyr::select(
      -dplyr::starts_with("tag"),
      -dplyr::starts_with("acoustic_tag_id")
    ) |>
    names()
  animals <-
    animals |>
    dplyr::group_by_at(other_cols) |>
    dplyr::summarize_at(tag_cols, paste, collapse = ",") |> # Collapse multiple tags by comma
    dplyr::ungroup() |>
    dplyr::mutate_at(tag_cols, gsub, pattern = "NA", replacement = "") |> # Use "" instead of "NA"
    dplyr::select(names(animals)) # Use the original column order

  # Sort data
  animals <-
    animals |>
    dplyr::arrange(
      .data$animal_project_code,
      .data$release_date_time,
      factor(
        .data$tag_serial_number,
        levels = list_tag_serial_numbers(credentials)
      )
    )

  # Return animals
  dplyr::as_tibble(animals) # Is already a tibble, but added if code above changes
}
