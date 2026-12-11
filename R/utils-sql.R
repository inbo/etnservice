#' Get project data from the digital twin SQL function
#'
#'
#' @param acoustic_project_code Character vector of acoustic project codes to
#'   filter on. Defaults to `NULL` (no filter).
#' @param project_type Character vector of project types to filter on. Defaults
#'   to `NULL` (no filter).
#' @param moratorium Logical vector to filter on the moratorium flag. Defaults
#'   to `NULL` (no filter).
#' @param include_otn Logical vector to filter on whether projects are included
#'   in OTN. Defaults to `NULL` (no filter).
#'
#' @return A tibble with project data, sorted by `project_code`.
#' @family helper functions
#' @noRd
#' @examples
#' sql_get_projects(acoustic_project_code = "demer")
#' sql_get_projects(acoustic_project_code = "Winde_Tjeukemeer", moratorium = TRUE)
sql_get_projects <- function(
  acoustic_project_code = NULL,
  project_type = NULL,
  moratorium = NULL,
  include_otn = NULL
) {
  # Get function description: arguments and expected data types
  fns <-
    DBI::dbGetQuery(
      connection,
      glue::glue_sql(
        "SELECT * FROM digital_twin.{DBI::SQL('get_functions')}()",
        .con = connection
      )
    )

  # Capture the function arguments to translate into SQL
  args <-
    mget(names(formals()), envir = environment()) |>
    # Drop arguments set to NULL, we don't need to pass these to the sql function
    purrr::compact()

  # Check if the provided value for arguments is valid, and convert if necessary
  args <-
    purrr::imap(args, \(value, argument) {
      # For arguments ending on code, id or name, check the value against the
      # respective list_ function, and convert to lowercase to match against the
      # database (this is not built into the sql functions).
      if (
        any(
          stringr::str_ends(argument, stringr::fixed("code")),
          stringr::str_ends(argument, stringr::fixed("name")),
          stringr::str_ends(argument, stringr::fixed("id"))
        )
      ) {
        check_value(
          x = value,
          y = do.call(
            # Call the argument listing function by guessing the function name
            glue::glue("list_", argument, "s"),
            # No arguments needed for list functions
            args = list()
          ),
          lowercase = TRUE
        )
        # For all other arguments, don't use check_value()
      } else {
        value
      }
    })

  # Build query via sql function,
  sql_fn_args <-
    purrr::imap(
      # Drop function name
      args,
      \(value, argument) {
        pg_class <-
          fns[fns$function_name == "get_projects", "description"] |>
          jsonlite::fromJSON() |>
          purrr::chuck(1, "arguments") |>
          purrr::chuck(argument, "argument_type")
        pg_array <- glue::glue_sql(
          "ARRAY[{value*}]",
          # Stop DBI from converting logicals into integers
          value = as.character(value),
          # Avoid the class being wrapped in ticks by glue
          # Look up the postgress class via the result of digital_twin.get_functions()
          pg_class = fns[fns$function_name == "get_projects", "description"] |>
            jsonlite::fromJSON() |>
            purrr::chuck(1, "arguments") |>
            purrr::chuck(argument, "argument_type"),
          .con = connection
        )
        glue::glue(
          "p_{argument} => {pg_value}::{DBI::SQL(pg_class)}",
          pg_value = ifelse(
            test = pg_class == "boolean",
            # Convert R logical to SQL boolean
            yes = as.integer(value),
            no = pg_array
          )
        )
      }
    ) |>
    glue::glue_sql_collapse(sep = ", ")

  # Place query via sql function
  query <-
    glue::glue_sql(
      "SELECT * FROM digital_twin.get_projects({DBI::SQL(sql_fn_args)})",
      .con = connection
    )
  projects <-
    DBI::dbGetQuery(conn = connection, statement = query)
  # Return projects data.frame
  projects
}

#' Format arguments for a digital twin SQL function
#'
#' Formats named arguments using the PostgreSQL argument names and types
#' declared for a etn database function. Values are safely quoted or cast for
#' use in a SQL function call. Arguments set to `NULL` are omitted.
#'
#' @param fn Character. Name of the database function whose arguments are being
#'   formatted.
#' @param ... Named arguments to pass to the database function. Only arguments
#'   defined for `fn` are included.
#' @param credentials A list with the username and password to connect to the
#'   ETN database. Defaults to the `ETN_USER` and `ETN_PWD` environment
#'   variables.
#'
#' @return A SQL fragment containing the named arguments in PostgreSQL notation,
#'   suitable for use inside a function call.
#' @family helper functions
#' @noRd
#' @examples
#' \dontrun{
#' format_sql_args(
#'   fn = "get_deployments",
#'   deployment_ids = c(74408, 74686, 78130),
#'   acoustic_project_codes = c("Inforbiomares", "PTN_PROTECT2012"),
#'   deployment_type = "acoustic_telemetry",
#'   credentials = list(
#'     username = Sys.getenv("ETN_USER"),
#'     password = Sys.getenv("ETN_PWD")
#'   )
#' )
#' }
format_sql_args <- function(
  fn,
  ...,
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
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

  # Check if requested function is a database function
  if (!any(fn %in% db_function_args(credentials = credentials)$fn_name)) {
    stop(
      glue::glue("{fn} is not a recognized etnservice function."),
      call. = FALSE
    )
  }
  args <- rlang::list2(...) |>
    # Drop NULL arguments: don't pass NULL as a query value to the SQL function,
    # omit these arguments instead. Otherwise the functions would interpret a
    # missing argument as actually searching for NULL values.
    purrr::discard(is.null)

  fn_args <- dplyr::filter(
    db_function_args(credentials = credentials),
    .data$fn_name == fn,
    .data$argument %in% names(args)
  )

  # Reject duplicated argument entries that make the expected type unclear.
  duplicated_args <- unique(fn_args$argument[duplicated(fn_args$argument)])
  if (length(duplicated_args) > 0) {
    stop(
      glue::glue(
        "Database function {fn} has duplicated argument entries; ",
        "can't determine the type of argument(s): ",
        "{glue::glue_collapse(duplicated_args, sep = ', ')}."
      ),
      call. = FALSE
    )
  }

  fn_args <- fn_args |>
    dplyr::mutate(
      value = unname(args[.data$argument]),
      pg_value = purrr::pmap_chr(
        # The database function returns a misspelled field, we need to propagate
        # this spelling mistake.
        list(.data$value, .data$argument_type, .data$agument_default),
        \(val, type, default) {
          type_is_array <- stringr::str_ends(type, stringr::fixed("[]"))
          # Also return FALSE when default is NA.
          default_is_array <- isTRUE(
            stringr::str_ends(default, stringr::fixed("[]"))
          )
          if (type_is_array || default_is_array) {
            if (!type_is_array) {
              type_suffix <- stringr::str_extract(default, "^.*?\\[\\]")
              if (is.na(type_suffix)) {
                rlang::abort(
                  sprintf(
                    "Cannot determine the array type from default: %s.",
                    default
                  )
                )
              }
              type <- paste(type, type_suffix)
            }
            # Casting ::{DBI::SQL(type)} also prevents errors on empty arrays
            glue::glue_sql("ARRAY[{val*}]::{DBI::SQL(type)}", .con = connection)
          } else if (type == "boolean") {
            if (!is.logical(val) || length(val) != 1L || is.na(val)) {
              stop(
                "Database boolean arguments must be a single TRUE or FALSE.",
                call. = FALSE
              )
            }
            if (val) "TRUE" else "FALSE"
          } else {
            # Safely quotes strings/dates via connection instead of raw DBI::SQL()
            glue::glue_sql("{val}", .con = connection)
          }
        }
      ) |>
        DBI::SQL()
    )
  # Format to sql argument syntax and collapse
  glue::glue(
    "p_{argument} => {pg_value}",
    argument = fn_args$argument,
    pg_value = fn_args$pg_value
  ) |>
    glue::glue_sql_collapse(sep = ", ")
}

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
#'   `animal_project_code`, `cpod_project_code`, `deployment_id`, `receiver_id`,
#'   `scientific_name`, `station_name` and `tag_serial_number`. Entries set to
#'   `NULL` are omitted; other entries must not be empty.
#' @param credentials A list with the username and password to connect to the
#'   ETN database. Defaults to the `ETN_USER` and `ETN_PWD` environment
#'   variables.
#' @param options A named list of options for individual identifiers in `args`.
#'   Each identifier must also be present in `args`.
#'   For `acoustic_project_code`, `animal_project_code` and `cpod_project_code`,
#'   supply a named list containing `include_moratorium` and/or `include_otn`.
#'   Both options must be a single non-missing logical value. Omitted options use
#'   the corresponding `list_*()` function's defaults. Options for `NULL`
#'   identifiers are ignored.
#'
#' @return A named list of validated values, or an error if an argument name or
#'   value is invalid.
#' @family helper functions
#' @noRd
#' @examples
#' \dontrun{
#' check_ids(
#'   list(acoustic_project_code = "demer", deployment_id = 1437),
#'   options = list(acoustic_project_code = list(include_moratorium = FALSE))
#' )
#' }
check_ids <- function(
  args,
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  ),
  options = list()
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
    "cpod_project_code"
  )
  stopifnot(
    is_named_list(args),
    all(names(args) %in% names(rules))
  )
  if (!is_named_list(options)) {
    rlang::abort(
      "`options` must be a list with unique, non-empty names."
    )
  }
  invalid_projects <- setdiff(names(options), project_args)
  if (length(invalid_projects) > 0L) {
    rlang::abort(sprintf(
      "`options` contains unsupported identifiers: %s. Supported identifiers: %s.",
      glue::glue_collapse(invalid_projects, sep = ", ", last = " & "),
      glue::glue_collapse(project_args, sep = ", ", last = " & ")
    ))
  }
  stopifnot(all(names(options) %in% names(args)))
  allowed_options <- c("include_moratorium", "include_otn")
  for (identifier in names(options)) {
    identifier_options <- options[[identifier]]
    if (!is_named_list(identifier_options)) {
      rlang::abort(sprintf(
        "Options for `%s` must be a list with unique, non-empty names.",
        identifier
      ))
    }
    invalid_options <- setdiff(names(identifier_options), allowed_options)
    if (length(invalid_options) > 0L) {
      rlang::abort(sprintf(
        "Options for `%s` contain unsupported names: %s. Supported names: %s.",
        identifier,
        glue::glue_collapse(invalid_options, sep = ", ", last = " & "),
        glue::glue_collapse(allowed_options, sep = ", ", last = " & ")
      ))
    }
  }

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
        type = if (allow_numeric) "numeric or character" else "character"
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
    check_value(
      x = value,
      # Pass credentials and identifier-specific options to list_* functions
      y = do.call(
        rule$fn,
        c(list(credentials = credentials), options[[argument]])
      ),
      name = argument,
      lowercase = rule$lowercase
    )
  })
}

# fns <-
#   DBI::dbGetQuery(connection,
#                   glue::glue_sql("SELECT * FROM digital_twin.{DBI::SQL('get_functions')}()",
#                                  .con = connection
#                   ))
# args <- fns[fns$function_name == "get_animals", "description"] |>
#   jsonlite::fromJSON() |>
#   purrr::chuck(1, "arguments") |>
#   names() |>
#   unique() |>
#   purrr::set_names() |>
#   purrr::map(~NULL)
#
# get_animals <- rlang::new_function(args = args,
#                                    body = {
#                                      # Capture the function arguments to translate into SQL
#                                      args <-
#                                        mget(names(formals()), envir = environment()) |>
#                                        # Drop arguments set to NULL, we don't need to pass these to the sql function
#                                        purrr::compact()
#                                      return(args)
#                                    })

db_function_args <- function(
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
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

  fns <-
    DBI::dbGetQuery(
      connection,
      glue::glue_sql(
        "SELECT * FROM digital_twin.{DBI::SQL('get_functions')}()",
        .con = connection
      )
    )
  # Close connection
  DBI::dbDisconnect(connection)

  # Parse to a tibble
  dplyr::tibble(
    "fn_name" = fns$function_name,
    "fn_desc" = fns[fns$function_name == fn_name, "description"]
  ) |>
    dplyr::mutate(
      fn_desc = purrr::map(
        .data$fn_desc,
        ~ jsonlite::fromJSON(.x) |>
          purrr::chuck(1, "arguments")
      )
    ) |>
    tidyr::unnest_longer(
      dplyr::all_of("fn_desc"),
      indices_to = "argument",
      values_to = "arg_values"
    ) |>
    tidyr::unnest_wider(dplyr::all_of("arg_values")) |>
    dplyr::distinct()
}

#' Get the definition of a digital twin SQL function
#'
#' Looks up the `CREATE FUNCTION` statement of a function in the
#' `digital_twin` schema of the ETN database and shows it as a message.
#' Useful for inspecting the arguments, filters and query logic of the database
#' functions called by etnservice.
#'
#' @param fn Character. Name of a single database function to show the
#'   definition of. Must be one of the functions returned by
#'   `digital_twin.get_functions()`.
#' @param credentials A list with the username and password to connect to the
#'   ETN database. Defaults to the `ETN_USER` and `ETN_PWD` environment
#'   variables.
#'
#' @return A character vector with the function definition, invisibly. If the
#'   function name is duplicated (multiple versions with different arguments
#'   exist), it contains one definition per version and a warning is raised.
#'   The definitions are also shown as a message, labelled with their arguments,
#'   which can be silenced with [suppressMessages()].
#' @family helper functions
#' @noRd
#' @examples
#' \dontrun{
#' db_fn_definition(
#'   fn = "get_detections_network",
#'   credentials = list(
#'     username = Sys.getenv("ETN_USER"),
#'     password = Sys.getenv("ETN_PWD")
#'   )
#' )
#' }
db_fn_definition <- function(
  fn,
  credentials = list(
    username = Sys.getenv("ETN_USER"),
    password = Sys.getenv("ETN_PWD")
  )
) {
  # Check if credentials object has right shape
  check_credentials(credentials)

  # Check that the queried function exists.
  rlang::arg_match0(
    fn,
    values = unique(db_function_args(credentials = credentials)$fn_name)
  )

  # Create connection object
  connection <- connect_to_etn(credentials$username, credentials$password)

  # Ensure the connection is closed when the function exits, even when it fails.
  withr::defer(
    if (DBI::dbIsValid(connection)) {
      DBI::dbDisconnect(connection)
    }
  )

  defs <- DBI::dbGetQuery(
    connection,
    glue::glue_sql(
      "
  SELECT
    p.proname,
    pg_get_function_identity_arguments(p.oid) AS arguments,
    pg_get_functiondef(p.oid) AS definition
  FROM pg_proc AS p
  JOIN pg_namespace AS n ON n.oid = p.pronamespace
  WHERE n.nspname = 'digital_twin'
    AND p.proname IN ({fn*})
",
      .con = connection
    )
  )
  DBI::dbDisconnect(connection)

  if (nrow(defs) > 1) {
    warning(
      glue::glue(
        "Database function name {fn} is duplicated: {nrow(defs)} versions exist ",
        "with different arguments."
      ),
      call. = FALSE
    )
  }

  message(
    paste(
      glue::glue("-- {defs$proname}({defs$arguments})\n{defs$definition}"),
      collapse = "\n\n"
    )
  )
  invisible(defs$definition)
}
