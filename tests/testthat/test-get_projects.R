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
  # This tibble should have a column that identifies every row as a specific project_type
})

test_that("get_projects() returns the expected columns", {
  # For every project type, and when project_type is not provided
})

test_that("get_projects() is not case sensitive", {})

test_that("get_projects() can filter on a project_code", {})

test_that("get_projects() returns error on querying a project_code without providing a project_type", {})

test_that("get_projects() can filter on multiple project_codes", {})

test_that("get_projects() returns unique project_ids", {})

test_that("get_projects() can filter on moratorium", {})

test_that("get_projects() can filter on OTN projects", {})
