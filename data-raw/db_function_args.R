# Regenerate the internal db_function_args tibble.
# Each row records a function's name, argument name, PostgreSQL type, and
# declared default. Run this script from the package root with ETN credentials.

devtools::load_all(quiet = TRUE)
db_function_args <- etnservice:::get_db_functions()

usethis::use_data(
  db_function_args,
  internal = TRUE,
  overwrite = TRUE
)
