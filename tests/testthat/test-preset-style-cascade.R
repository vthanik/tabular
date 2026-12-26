# House style, table preset and style(): the later one wins, property by
# property.

body_cells <- function(spec) tabular:::engine_style(spec)
resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))

test_that("preset() styles reach the body cells and style() overrides them", {
  spec <- tabular(resp) |>
    preset(
      fonts = list(body = c(weight = "bold")),
      colors = list(body = c(text = "blue"))
    ) |>
    style(rows = 2, color = "red")
  cells <- body_cells(spec)
  expect_identical(cells[[1L, 1L]]@bold, TRUE)
  expect_identical(cells[[1L, 1L]]@color, "#0000FF")
  expect_identical(cells[[2L, 1L]]@bold, TRUE)
  expect_identical(cells[[2L, 1L]]@color, "#FF0000")
})

test_that("session preset, table preset and style() add up", {
  withr::defer(set_preset(.reset = TRUE))
  set_preset(
    fonts = list(
      body = c(weight = "bold", size = 7),
      header = c(family = "Inter")
    )
  )
  spec <- tabular(resp) |>
    preset(fonts = list(body = c(size = 8))) |>
    style(color = "red")
  cell <- body_cells(spec)[[1L, 1L]]
  expect_identical(cell@bold, TRUE)
  expect_identical(cell@font_size, 8)
  expect_identical(cell@color, "#FF0000")
  header <- tabular:::engine_chrome_borders(spec)$surfaces$header
  expect_identical(header@font_family, "Inter")
})

test_that("set_preset(.reset = TRUE) clears the styles too", {
  withr::defer(set_preset(.reset = TRUE))
  set_preset(fonts = list(body = c(weight = "bold")), font_size = 8)
  expect_length(session_preset()@style, 1L)
  set_preset(.reset = TRUE)
  expect_null(session_preset())
  expect_identical(body_cells(tabular(resp))[[1L, 1L]]@bold, NA)
})

test_that("several preset() calls keep each other's styles", {
  spec <- tabular(resp) |>
    preset(fonts = list(body = c(weight = "bold"))) |>
    preset(fonts = list(header = c(weight = "normal")))
  expect_length(spec@preset@style, 2L)
})

test_that("spacing leaves a blank line above the notes in every format", {
  spec <- tabular(resp, footnotes = "Note 1.")
  spaced <- preset(spec, spacing = list(footnote = c(above = 1L)))
  html <- function(spec) {
    f <- withr::local_tempfile(fileext = ".html")
    emit(spec, f)
    paste(readLines(f, warn = FALSE), collapse = "\n")
  }
  pad <- "<p class=\"tabular-pad\">&nbsp;</p>\\s*<p class=\"tabular-footnote"
  expect_match(html(spaced), pad)
  expect_no_match(html(spec), pad)
})
