test_that("check_ids formats numeric tag serial numbers without scientific notation", {
  local_mocked_bindings(
    list_tag_serial_numbers = function(credentials) {
      c("100000", "1234567890123", "56")
    }
  )

  expect_identical(
    check_ids(list(tag_serial_number = c(1e5, 1234567890123, 56L))),
    list(tag_serial_number = c("100000", "1234567890123", "56"))
  )
  expect_identical(
    check_ids(list(tag_serial_number = c(1e5, 56.0))),
    list(tag_serial_number = c("100000", "56"))
  )
})

test_that("check_ids rejects missing tag serial numbers", {
  local_mocked_bindings(
    list_tag_serial_numbers = function(credentials) {
      c("100000", "1234567890123", "56")
    }
  )

  expect_error(
    check_ids(list(tag_serial_number = NA_real_)),
    "Can't find tag_serial_number `NA`",
    fixed = TRUE
  )
})

test_that("check_ids rejects empty identifier vectors before lookups", {
  # If a list_receiver_ids() call took place, stop, something went wrong.
  local_mocked_bindings(
    list_receiver_ids = function(credentials) stop("Unexpected lookup")
  )

  expect_error(
    check_ids(list(receiver_id = character())),
    "`receiver_id` must contain at least one value.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(animal_id = integer())),
    "`animal_id` must contain at least one value.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(tag_serial_number = numeric())),
    "`tag_serial_number` must contain at least one value.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = "Receiver", deployment_id = integer())),
    "`deployment_id` must contain at least one value.",
    fixed = TRUE
  )
})

test_that("check_ids validates explicitly named identifiers", {
  local_mocked_bindings(
    list_acoustic_project_codes = function(
      credentials,
      include_moratorium,
      include_otn
    ) {
      "Project"
    },
    list_acoustic_tag_ids = function(credentials) "Tag",
    list_animal_ids = function(credentials) 12L,
    list_animal_project_codes = function(
      credentials,
      include_moratorium,
      include_otn
    ) {
      "Animal"
    },
    list_cpod_project_codes = function(
      credentials,
      include_moratorium,
      include_otn
    ) {
      "Cpod"
    },
    list_deployment_ids = function(credentials) 34L,
    list_receiver_ids = function(credentials) "Receiver",
    list_scientific_names = function(credentials) "Species",
    list_station_names = function(credentials) "Station",
    list_tag_serial_numbers = function(credentials) "56"
  )

  expect_identical(
    check_ids(list(
      acoustic_project_code = "PROJECT",
      acoustic_tag_id = "Tag",
      animal_id = 12L,
      animal_project_code = "ANIMAL",
      cpod_project_code = "CPOD",
      deployment_id = 34L,
      receiver_id = "Receiver",
      scientific_name = "Species",
      station_name = "Station",
      tag_serial_number = 56
    )),
    list(
      acoustic_project_code = "project",
      acoustic_tag_id = "Tag",
      animal_id = 12L,
      animal_project_code = "animal",
      cpod_project_code = "cpod",
      deployment_id = 34L,
      receiver_id = "Receiver",
      scientific_name = "Species",
      station_name = "Station",
      tag_serial_number = "56"
    )
  )
})

test_that("check_ids accepts an empty list", {
  # It's possible that a user would set all arguments to NULL.
  expect_identical(check_ids(list()), list())
})

test_that("check_ids reports invalid inputs and identifiers", {
  local_mocked_bindings(
    list_receiver_ids = function(credentials) "Receiver"
  )

  expect_error(
    check_ids(),
    'argument "args" is missing',
    fixed = TRUE
  )
  expect_error(
    check_ids(c(receiver_id = "Receiver")),
    "is_named_list(args) is not TRUE",
    fixed = TRUE
  )
  expect_error(
    check_ids(list("Receiver")),
    "is_named_list(args) is not TRUE",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = 1, receiver_id = 2)),
    "is_named_list(args) is not TRUE",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(unknown_id = NULL)),
    "all(names(args) %in% names(rules)) is not TRUE",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = "receiver")),
    "Can't find receiver_id `receiver` in: Receiver",
    fixed = TRUE
  )
})

test_that("check_ids passes project flags to project lookups only", {
  local_mocked_bindings(
    list_acoustic_project_codes = function(
      credentials,
      include_moratorium = TRUE,
      include_otn = TRUE
    ) {
      c(
        if (include_moratorium) {
          "moratorium_project_code"
        },
        if (include_otn) {
          "otn_project_code"
        }
      )
    },
    list_receiver_ids = function(credentials) {
      "receiver_id"
    }
  )

  expected_values <- list(
    acoustic_project_code = c("moratorium_project_code", "otn_project_code"),
    receiver_id = "receiver_id"
  )
  expect_identical(check_ids(expected_values), expected_values)

  expect_error(
    check_ids(
      list(
        receiver_id = "receiver_id",
        acoustic_project_code = "moratorium_project_code"
      ),
      include_moratorium = FALSE
    ),
    "Can't find acoustic_project_code `moratorium_project_code` in: otn_project_code",
    fixed = TRUE
  )
  expect_error(
    check_ids(
      list(
        receiver_id = "receiver_id",
        acoustic_project_code = "otn_project_code"
      ),
      include_otn = FALSE
    ),
    "Can't find acoustic_project_code `otn_project_code` in: moratorium_project_code",
    fixed = TRUE
  )
})

test_that("check_ids ignores project flags for NULL identifiers", {
  # If a list_acoustic_project_codes() call takes place, stop, because something
  # went wrong.
  local_mocked_bindings(
    list_acoustic_project_codes = function(credentials, include_otn = TRUE) {
      stop("Unexpected lookup")
    }
  )

  expect_identical(
    check_ids(
      list(acoustic_project_code = NULL),
      include_otn = NA
    ),
    setNames(list(), character())
  )
})

test_that("check_ids accepts numeric and character deployment_ids", {
  local_mocked_bindings(
    list_deployment_ids = function(credentials) c("1", "1437")
  )

  expect_identical(
    check_ids(list(deployment_id = 1437)),
    list(deployment_id = 1437)
  )
  expect_identical(
    check_ids(list(deployment_id = "1437")),
    list(deployment_id = "1437")
  )
})

test_that("check_ids rejects identifiers of the wrong type before lookups", {
  # If a list_receiver_ids() call takes place, stop, because something went
  # wrong.
  local_mocked_bindings(
    list_receiver_ids = function(credentials) {
      stop("list_receiver_ids() should not be called")
    }
  )

  expect_error(
    check_ids(list(receiver_id = "Receiver", deployment_id = TRUE)),
    "`deployment_id` must be a numeric or character vector, not logical.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = 1)),
    "`receiver_id` must be a character vector, not numeric.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = NA)),
    "`receiver_id` must be a character vector, not logical.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = factor("a"))),
    "`receiver_id` must be a character vector, not factor.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(receiver_id = list("a"))),
    "`receiver_id` must be a character vector, not list.",
    fixed = TRUE
  )
  expect_error(
    check_ids(list(tag_serial_number = TRUE)),
    "`tag_serial_number` must be a numeric or character vector, not logical.",
    fixed = TRUE
  )
})
