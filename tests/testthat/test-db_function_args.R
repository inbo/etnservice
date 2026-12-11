test_that("get_db_functions() matches the packaged internal stored tibble", {
  # This tibble was created with this function, so if they differ, the internal
  # tibble needs to be updated. The database function helpers use this tibble to
  # look up function arguments and argument types.
  expect_equal(get_db_functions(), db_function_args)
})
