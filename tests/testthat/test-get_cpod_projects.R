credentials <- list(
  username = Sys.getenv("ETN_USER"),
  password = Sys.getenv("ETN_PWD")
)

test_that("get_cpod_projects() returns error for incorrect connection", {
  expect_error(
    get_cpod_projects(credentials = "not_a_connection"),
    "The credentials need to contain a 'username' field.",
    fixed = TRUE
  )
  expect_error(
    get_cpod_projects(credentials = list(username = "not a username",
                                               password = "the wrong pwd")),
    "Failed to connect to the database.",
    fixed = TRUE
  )
})

test_that("get_cpod_projects() returns a tibble", {
  df <- get_cpod_projects(credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
})

test_that("get_cpod_projects() returns unique project_id", {
  df <- get_cpod_projects(credentials)
  expect_equal(nrow(df), nrow(df |> distinct(project_id)))
})

test_that("get_cpod_projects() returns the expected columns", {
  df <- get_cpod_projects(credentials)
  expected_col_names <- c(
    "project_id",
    "project_code",
    "project_type",
    "telemetry_type",
    "project_name",
    # "coordinating_organization",
    # "principal_investigator",
    # "principal_investigator_email",
    "start_date",
    "end_date",
    "latitude",
    "longitude",
    "moratorium",
    "imis_dataset_id"
  )
  expect_equal(names(df), expected_col_names)
})

test_that("get_cpod_projects() allows selecting on cpod_project_code", {
  # Errors
  expect_error(
    get_cpod_projects(credentials, cpod_project_code = "not_a_project"),
    "Can't find cpod_project_code `not_a_project` in:",
    fixed = TRUE
  )
  expect_error(
    get_cpod_projects(
      credentials,
      cpod_project_code = c("cpod-lifewatch", "not_a_project")
    ),
    "Can't find cpod_project_code `cpod-lifewatch` and/or `not_a_project` in:",
    fixed = TRUE
  )

  # Select single value
  single_select <- "cpod-lifewatch"
  single_select_df <- get_cpod_projects(credentials, cpod_project_code = single_select)
  expect_equal(
    single_select_df |> distinct(project_code) |> pull(),
    c(single_select)
  )
  expect_equal(nrow(single_select_df), 1)

  # Selection is case insensitive
  expect_equal(
    get_cpod_projects(credentials, cpod_project_code = "cpod-lifewatch"),
    get_cpod_projects(credentials, cpod_project_code = "CPOD-LIFEWATCH")
  )

  # Select multiple values
  multi_select <- c("cpod-lifewatch", "cpod-od-natuur")
  multi_select_df <- get_cpod_projects(credentials, cpod_project_code = multi_select)
  expect_equal(
    multi_select_df |> distinct(project_code) |> pull() |> sort(),
    c(multi_select)
  )
  expect_equal(nrow(multi_select_df), 2)
})

test_that("get_cpod_projects() returns projects of type 'cpod'", {
  expect_equal(
    get_cpod_projects(credentials) |> distinct(project_type) |> pull(),
    "cpod"
  )
})

test_that("get_cpod_projects() passes flags to validation and the query", {
  validation <- NULL
  query <- NULL
  local_mocked_bindings(
    check_credentials = function(...) NULL,
    connect_to_etn = function(...) NULL,
    check_connection = function(...) NULL,
    check_ids = function(args, credentials, include_moratorium, include_otn) {
      validation <<- list(args, include_moratorium, include_otn)
      args
    },
    format_sql_args = function(fn, ..., credentials) {
      query <<- list(...)
      ""
    }
  )
  local_mocked_bindings(
    dbGetQuery = function(...) data.frame(project_code = "project"),
    dbDisconnect = function(...) TRUE,
    dbIsValid = function(...) FALSE,
    .package = "DBI"
  )

  get_cpod_projects(
    credentials = credentials,
    cpod_project_code = "project",
    include_moratorium = TRUE,
    include_otn = FALSE
  )

  expect_identical(validation, list(list(cpod_project_code = "project"), TRUE, FALSE))
  expect_identical(query$acoustic_project_code, "project")
  expect_identical(query$moratorium, TRUE)
  expect_identical(query$include_otn, FALSE)

  get_cpod_projects(
    credentials = credentials,
    cpod_project_code = "project",
    include_moratorium = FALSE,
    include_otn = TRUE
  )

  expect_identical(validation, list(list(cpod_project_code = "project"), FALSE, TRUE))
  expect_identical(query$moratorium, FALSE)
  expect_identical(query$include_otn, TRUE)
})

test_that("CPOD projects and codes include all available project sources", {
  connection <- connect_to_etn(credentials$username, credentials$password)
  withr::defer(
    if (DBI::dbIsValid(connection)) {
      DBI::dbDisconnect(connection)
    }
  )
  check_connection(connection)
  expected <- DBI::dbGetQuery(connection, "
    SELECT DISTINCT project_code
    FROM digital_twin.get_projects(
      p_project_type => ARRAY['cpod']::text[],
      p_moratorium => TRUE,
      p_include_otn => TRUE
    )
  ")$project_code

  expect_gt(length(expected), 0)
  expect_setequal(get_cpod_projects(credentials)$project_code, expected)
  expect_setequal(list_cpod_project_codes(credentials), expected)
})
