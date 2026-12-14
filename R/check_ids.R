#' Check identifier arguments against available database values
#'
#' Validates identifier values using their corresponding `list_*()` functions.
#' Identifiers must be character; `animal_id`, `deployment_id` and
#' `tag_serial_number` may also be numeric. Project codes are matched
#' case-insensitively and returned in lowercase; tag serial numbers are
#' converted to character. Other identifiers are matched case-sensitively.
#'
#' @param args A named list of identifier values. Supported names are
#'   `acoustic_project_code`, `acoustic_tag_id`, `animal_id`,
#'   `animal_project_code`, `archival_project_code`, `cpod_project_code`,
#'   `deployment_id`, `receiver_id`, `scientific_name`, `station_name` and
#'   `tag_serial_number`. Entries set to `NULL` are omitted.
#' @param credentials A list with the username and password to connect to the
#'   ETN database. Defaults to the `ETN_USER` and `ETN_PWD` environment
#'   variables.
#' @param include_moratorium,include_otn Flags passed to project-code lookup
#'   functions. Both default to `TRUE` and must be single non-missing logical
#'   values. They are ignored when no project code is supplied.
#'
#' @return A named list of validated values, or an error if an argument name or
#'   value is invalid.
#' @family helper functions
#' @noRd
#' @examples
#' \dontrun{
#' check_ids(
#'   list(acoustic_project_code = "demer", deployment_id = 1437),
#'   include_moratorium = FALSE
#' )
#' }
check_ids <- function(
  args,
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  ),
  include_moratorium = TRUE,
  include_otn = TRUE
) {
  # Arguments are passed to the check_value() helper. Identifiers with
  # `numeric = TRUE` also accept numbers, all others must be character.
  rules <- list(
    acoustic_project_code = list(
      fn = list_acoustic_project_codes,
      lowercase = TRUE
    ),
    acoustic_tag_id = list(fn = list_acoustic_tag_ids, lowercase = FALSE),
    animal_id = list(fn = list_animal_ids, lowercase = FALSE, numeric = TRUE),
    animal_project_code = list(
      fn = list_animal_project_codes,
      lowercase = TRUE
    ),
    archival_project_code = list(
      fn = list_archival_project_codes,
      lowercase = TRUE
    ),
    cpod_project_code = list(fn = list_cpod_project_codes, lowercase = TRUE),
    deployment_id = list(
      fn = list_deployment_ids,
      lowercase = FALSE,
      numeric = TRUE
    ),
    receiver_id = list(fn = list_receiver_ids, lowercase = FALSE),
    scientific_name = list(fn = list_scientific_names, lowercase = FALSE),
    station_name = list(fn = list_station_names, lowercase = FALSE),
    tag_serial_number = list(
      fn = list_tag_serial_numbers,
      lowercase = FALSE,
      numeric = TRUE
    )
  )

  project_args <- c(
    "acoustic_project_code",
    "animal_project_code",
    "archival_project_code",
    "cpod_project_code"
  )
  stopifnot(
    is_named_list(args),
    all(names(args) %in% names(rules))
  )
  args <- purrr::discard(args, is.null)
  # Check all identifiers before any database lookups.
  purrr::iwalk(args, \(value, argument) {
    assertthat::assert_that(
      length(value) > 0L,
      msg = glue::glue("`{argument}` must contain at least one value.")
    )
    allow_numeric <- isTRUE(rules[[argument]]$numeric)
    assertthat::assert_that(
      is.character(value) || (allow_numeric && is.numeric(value)),
      msg = glue::glue(
        "`{argument}` must be a {type} vector, not {class(value)[1]}.",
        type = if (allow_numeric) {
          "numeric or character"
        } else {
          "character"
        }
      )
    )
  })
  purrr::imap(args, \(value, argument) {
    rule <- rules[[argument]]
    # Handle exception: need to cast to character for this one. Format numbers
    # individually to avoid scientific notation (e.g. 1e+05) and shared
    # decimal places.
    if (argument == "tag_serial_number" && is.numeric(value)) {
      formatted <- purrr::map_chr(
        unname(value),
        \(x) format(x, scientific = FALSE, trim = TRUE, digits = 15)
      )
      formatted[is.na(value)] <- NA_character_
      value <- formatted
    }
    available <- if (argument %in% project_args) {
      rule$fn(
        credentials = credentials,
        include_moratorium = include_moratorium,
        include_otn = include_otn
      )
    } else {
      rule$fn(credentials = credentials)
    }
    check_value(
      x = value,
      y = available,
      name = argument,
      lowercase = rule$lowercase
    )
  })
}
