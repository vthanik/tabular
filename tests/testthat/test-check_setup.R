# Too slow for the time limit on CRAN; GitHub checks it on every change.
skip_on_cran()

# check_setup() -- the PDF engines and the fonts of this computer.

test_that("check_setup() returns the fonts and both engines without printing", {
  expect_silent(out <- check_setup(quiet = TRUE))
  expect_named(out, c("fonts", "typst", "latex"))
  expect_named(out$typst, c("font", "available"))
  expect_named(out$latex, c("package", "installed", "bundled"))
  skip_if_not_installed("systemfonts")
  expect_named(out$fonts, c("format", "font", "installed"))
  expect_setequal(out$fonts$format, c("html", "latex", "rtf"))
})

test_that("check_setup() looks at the fonts of the table, or of the session", {
  table <- tabular(data.frame(x = 1L)) |> preset(font_family = "Table Font")
  plot <- figure(function() plot(1)) |> preset(font_family = "Figure Font")
  set_preset(font_family = "Session Font")
  withr::defer(set_preset(NULL))
  expect_identical(check_setup(table, quiet = TRUE)$typst$font, "Table Font")
  expect_identical(check_setup(plot, quiet = TRUE)$typst$font, "Figure Font")
  expect_identical(check_setup(quiet = TRUE)$typst$font, "Session Font")
  skip_if_not_installed("systemfonts")
  fonts <- check_setup(table, quiet = TRUE)$fonts
  expect_true("Table Font" %in% fonts$font)
  expect_false(fonts$installed[fonts$font == "Table Font"][[1L]])
})

test_that("check_setup() prints one report with every part", {
  said <- paste(testthat::capture_messages(check_setup()), collapse = "")
  expect_match(said, "Fonts for", fixed = TRUE)
  expect_match(said, "Courier New", fixed = TRUE)
  expect_match(said, "Typst toolchain", fixed = TRUE)
  expect_match(said, "LaTeX packages", fixed = TRUE)
})

test_that("check_setup() works without the systemfonts package", {
  local_mocked_bindings(
    is_installed = function(...) FALSE,
    .package = "rlang"
  )
  expect_null(check_setup(quiet = TRUE)$fonts)
  expect_message(check_setup(), "systemfonts")
})

test_that("check_setup() refuses anything that is not a table or a setting", {
  expect_error(check_setup(data.frame()), class = "tabular_error_input")
  expect_error(check_setup(quiet = NA), class = "tabular_error_input")
  expect_snapshot(error = TRUE, check_setup("Arial"))
})
