test_that("get_db_functions() matches the packaged argument snapshot", {
  expect_equal(get_db_functions(), db_function_args)
})
