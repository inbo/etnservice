credentials <- list(
  username = Sys.getenv("ETN_USER"),
  password = Sys.getenv("ETN_PWD")
)

test_that("get_projects() returns a tibble for every project_type", {
  # No project_type provided
  df <- get_projects(credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
  # Explicitly ask for all project_types
  df <- get_projects(project_type = "all", credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
  # Acoustic
  df <- get_projects(project_type = "acoustic", credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
  # CPOD
  df <- get_projects(project_type = "cpod", credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
  # Animal
  df <- get_projects(project_type = "animal", credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
  # Archival
  df <- get_projects(project_type = "archival", credentials = credentials)
  expect_s3_class(df, "data.frame")
  expect_s3_class(df, "tbl")
})

test_that("get_projects() returns error for unsupported project_type", {
  expect_error(
    get_projects(
      project_type = "not a project type!",
      credentials = credentials
    ),
    regexp = "`project_type` must be one of",
    fixed = TRUE
  )
})


test_that("get_projects() can return tibble with all project types at once", {
  # No project_type provided
  df <- get_projects(credentials = credentials)
  expect_setequal(df$project_type, c("acoustic", "cpod", "animal", "archival"))

  # Explicitly ask for all project_types
  all_df <- get_projects(project_type = "all", credentials = credentials)
  expect_identical(all_df, df)

  # Each row has the corresponding project type
  expect_identical(
    dplyr::filter(df, .data$project_type == "acoustic"),
    get_projects(project_type = "acoustic", credentials = credentials)
  )
  expect_identical(
    dplyr::filter(df, .data$project_type == "cpod"),
    get_projects(project_type = "cpod", credentials = credentials)
  )
  expect_identical(
    dplyr::filter(df, .data$project_type == "animal"),
    get_projects(project_type = "animal", credentials = credentials)
  )
  expect_identical(
    dplyr::filter(df, .data$project_type == "archival"),
    get_projects(project_type = "archival", credentials = credentials)
  )
})

test_that("get_projects() returns the expected columns", {
  expected_col_names <- c(
    "project_id",
    "project_code",
    "project_type",
    "telemetry_type",
    "project_name",
    "start_date",
    "end_date",
    "latitude",
    "longitude",
    "moratorium",
    "imis_dataset_id"
  )

  expect_named(
    get_projects(credentials = credentials),
    expected_col_names
  )
})

test_that("get_projects() can filter on a project_code", {
  # Test on public projects so the tests can run regardless user rights

  # Acoustic
  ## Check that test project is still present in database return
  expect_contains(
    list_acoustic_project_codes(credentials, include_moratorium = FALSE),
    "2011_Warnow"
  )

  df <- get_projects(
    project_code = "2011_Warnow",
    project_type = "acoustic",
    credentials = credentials
  )
  expect_setequal(df$project_code, "2011_Warnow")
  expect_setequal(df$project_type, "acoustic")

  # CPOD
  ## Check that test project is still present in database return
  expect_contains(
    list_cpod_project_codes(credentials, include_moratorium = FALSE),
    "cpod-lifewatch"
  )

  df <- get_projects(
    project_code = "cpod-lifewatch",
    project_type = "cpod",
    credentials = credentials
  )
  expect_setequal(df$project_code, "cpod-lifewatch")
  expect_setequal(df$project_type, "cpod")

  # Animal
  ## Check that test project is still present in database return
  expect_contains(
    list_animal_project_codes(credentials, include_moratorium = FALSE),
    "2015_dijle"
  )
  df <- get_projects(
    project_code = "2015_dijle",
    project_type = "animal",
    credentials = credentials
  )
  expect_setequal(df$project_code, "2015_dijle")
  expect_setequal(df$project_type, "animal")

  # Archival
  ## Check that test project is still present in database return
  expect_contains(
    list_archival_project_codes(credentials, include_moratorium = FALSE),
    "TROUTTRACK"
  )

  df <- get_projects(
    project_code = "TROUTTRACK",
    project_type = "archival",
    credentials = credentials
  )
  expect_setequal(df$project_code, "TROUTTRACK")
  expect_setequal(df$project_type, "archival")
})

test_that("get_projects() returns error on invalid project_code", {
  # Acoustic
  expect_error(
    get_projects("not_a_project", "acoustic", credentials = credentials),
    regexp = "Can't find acoustic_project_code `not_a_project`",
    fixed = TRUE
  )
  # CPOD
  expect_error(
    get_projects("not_a_project", "cpod", credentials = credentials),
    regexp = "Can't find cpod_project_code `not_a_project`",
    fixed = TRUE
  )
  # Animal
  expect_error(
    get_projects("not_a_project", "animal", credentials = credentials),
    regexp = "Can't find animal_project_code `not_a_project`",
    fixed = TRUE
  )
  # Archival
  expect_error(
    get_projects("not_a_project", "archival", credentials = credentials),
    regexp = "Can't find archival_project_code `not_a_project`",
    fixed = TRUE
  )
})

test_that("get_projects() returns error on querying a project_code without providing a project_type", {
  # No project_type provided
  expect_error(
    get_projects(project_code = "demer", credentials = credentials),
    class = "etn_project_code_without_type"
  )

  # Explicitly ask for all project_types
  expect_error(
    get_projects(
      project_code = "demer",
      project_type = "all",
      credentials = credentials
    ),
    class = "etn_project_code_without_type"
  )
})

test_that("get_projects() can filter on multiple project_codes", {
  # Test by querying all public projects per project_type

  # Acoustic
  codes <- list_acoustic_project_codes(credentials, include_moratorium = FALSE)
  expect_gte(length(codes), 2)
  df <- get_projects(
    project_code = codes,
    project_type = "acoustic",
    credentials = credentials
  )
  expect_setequal(df$project_code, codes)
  expect_equal(nrow(df), length(codes))
  expect_setequal(df$project_type, "acoustic")
  # CPOD
  codes <- list_cpod_project_codes(credentials, include_moratorium = FALSE)
  expect_gte(length(codes), 2)
  df <- get_projects(
    project_code = codes,
    project_type = "cpod",
    credentials = credentials
  )
  expect_setequal(df$project_code, codes)
  expect_equal(nrow(df), length(codes))
  expect_setequal(df$project_type, "cpod")
  # Animal
  codes <- list_animal_project_codes(credentials, include_moratorium = FALSE)
  expect_gte(length(codes), 2)
  df <- get_projects(
    project_code = codes,
    project_type = "animal",
    credentials = credentials
  )
  expect_setequal(df$project_code, codes)
  expect_equal(nrow(df), length(codes))
  expect_setequal(df$project_type, "animal")
  # Archival
  codes <- list_archival_project_codes(credentials, include_moratorium = FALSE)
  expect_gte(length(codes), 2)
  df <- get_projects(
    project_code = codes,
    project_type = "archival",
    credentials = credentials
  )
  expect_setequal(df$project_code, codes)
  expect_equal(nrow(df), length(codes))
  expect_setequal(df$project_type, "archival")
})

test_that("get_projects() is not case sensitive", {
  # Test on public projects so the tests can run regardless user rights

  # Acoustic
  code <- list_acoustic_project_codes(credentials, include_moratorium = FALSE)
  expect_equal(
    get_projects(tolower(code), "acoustic", credentials = credentials),
    get_projects(toupper(code), "acoustic", credentials = credentials)
  )
  # CPOD
  code <- list_cpod_project_codes(credentials, include_moratorium = FALSE)
  expect_equal(
    get_projects(tolower(code), "cpod", credentials = credentials),
    get_projects(toupper(code), "cpod", credentials = credentials)
  )
  # Animal
  code <- list_animal_project_codes(credentials, include_moratorium = FALSE)
  expect_equal(
    get_projects(tolower(code), "animal", credentials = credentials),
    get_projects(toupper(code), "animal", credentials = credentials)
  )
  # Archival
  code <- list_archival_project_codes(credentials, include_moratorium = FALSE)
  expect_equal(
    get_projects(tolower(code), "archival", credentials = credentials),
    get_projects(toupper(code), "archival", credentials = credentials)
  )
})

test_that("get_projects() returns unique project_ids", {
  # No project_type provided
  df <- get_projects(credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
  # All
  df <- get_projects(project_type = "all", credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
  # Acoustic
  df <- get_projects(project_type = "acoustic", credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
  # CPOD
  df <- get_projects(project_type = "cpod", credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
  # Animal
  df <- get_projects(project_type = "animal", credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
  # Archival
  df <- get_projects(project_type = "archival", credentials = credentials)
  expect_identical(df$project_id, unique(df$project_id))
})

test_that("get_projects() can filter on moratorium", {
  # Acoustic
  df <- get_projects(
    project_type = "acoustic",
    moratorium = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_acoustic_project_codes(credentials, include_moratorium = TRUE)
  )
  df <- get_projects(
    project_type = "acoustic",
    moratorium = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_acoustic_project_codes(credentials, include_moratorium = FALSE)
  )
  # CPOD
  df <- get_projects(
    project_type = "cpod",
    moratorium = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_cpod_project_codes(credentials, include_moratorium = TRUE)
  )
  df <- get_projects(
    project_type = "cpod",
    moratorium = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_cpod_project_codes(credentials, include_moratorium = FALSE)
  )
  # Animal
  df <- get_projects(
    project_type = "animal",
    moratorium = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_animal_project_codes(credentials, include_moratorium = TRUE)
  )
  df <- get_projects(
    project_type = "animal",
    moratorium = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_animal_project_codes(credentials, include_moratorium = FALSE)
  )
  # Archival
  df <- get_projects(
    project_type = "archival",
    moratorium = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_archival_project_codes(credentials, include_moratorium = TRUE)
  )
  df <- get_projects(
    project_type = "archival",
    moratorium = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_archival_project_codes(credentials, include_moratorium = FALSE)
  )
})

test_that("get_projects() can filter on OTN projects", {
  # Acoustic
  df <- get_projects(
    project_type = "acoustic",
    include_otn = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_acoustic_project_codes(credentials, include_otn = TRUE)
  )
  df <- get_projects(
    project_type = "acoustic",
    include_otn = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_acoustic_project_codes(credentials, include_otn = FALSE)
  )
  # CPOD
  df <- get_projects(
    project_type = "cpod",
    include_otn = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_cpod_project_codes(credentials, include_otn = TRUE)
  )
  df <- get_projects(
    project_type = "cpod",
    include_otn = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_cpod_project_codes(credentials, include_otn = FALSE)
  )
  # Animal
  df <- get_projects(
    project_type = "animal",
    include_otn = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_animal_project_codes(credentials, include_otn = TRUE)
  )
  df <- get_projects(
    project_type = "animal",
    include_otn = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_animal_project_codes(credentials, include_otn = FALSE)
  )
  # Archival
  df <- get_projects(
    project_type = "archival",
    include_otn = TRUE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_archival_project_codes(credentials, include_otn = TRUE)
  )
  df <- get_projects(
    project_type = "archival",
    include_otn = FALSE,
    credentials = credentials
  )
  expect_setequal(
    df$project_code,
    list_archival_project_codes(credentials, include_otn = FALSE)
  )
})

test_that("get_projects() accepts NULL as a FALSE stand in for moratorium and include_otn", {
  expect_identical(
    get_projects(credentials = credentials, moratorium = FALSE),
    get_projects(credentials = credentials, moratorium = NULL)
  )

  expect_identical(
    get_projects(credentials = credentials, include_otn = FALSE),
    get_projects(credentials = credentials, include_otn = NULL)
  )
})
