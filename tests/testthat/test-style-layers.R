# Tests for the layers that the style() verb adds,
# the brdr() expansion,
# and the new blank_above / blank_below style_node slots.

# ---------------------------------------------------------------------
# at = body — new layer path
# ---------------------------------------------------------------------

test_that("style(...) appends a style_layer", {
  spec <- tabular(cdisc_saf_demo) |> style(bold = TRUE)
  expect_length(spec@styles@layers, 1L)
  layer <- spec@styles@layers[[1]]
  expect_true(is_style_layer(layer))
  expect_identical(layer@location$surface, "body")
  expect_identical(layer@style@bold, TRUE)
})

test_that("style(rows = 1:3, cols = Total) keeps both on the location", {
  spec <- tabular(cdisc_saf_demo) |>
    style(rows = 1:3, cols = Total, bold = TRUE)
  loc <- spec@styles@layers[[1]]@location
  expect_identical(loc$i, 1:3)
  expect_identical(loc$j, "Total")
})

test_that("multiple at-style calls accumulate in declaration order", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE) |>
    style(part = "header", italic = TRUE) |>
    style(part = "title", blank_above = 1L)
  expect_length(spec@styles@layers, 3L)
  expect_identical(
    vapply(spec@styles@layers, function(l) l@location$surface, character(1)),
    c("body", "headers", "title")
  )
})

# ---------------------------------------------------------------------
# brdr-shorthand expansion
# ---------------------------------------------------------------------

test_that("border_top = brdr(...) expands to per-side scalars", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "header", border_top = brdr("thick", "double", "#000"))
  node <- spec@styles@layers[[1]]@style
  expect_identical(node@border_top_style, "double")
  expect_identical(node@border_top_color, "#000000")
  expect_true(node@border_top_width > 0)
})

test_that("border = brdr(...) sets all four sides", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "table", border = brdr("thin", "solid", "#666"))
  node <- spec@styles@layers[[1]]@style
  for (side in c("top", "bottom", "left", "right")) {
    expect_identical(
      S7::prop(node, paste0("border_", side, "_style")),
      "solid"
    )
    expect_identical(
      S7::prop(node, paste0("border_", side, "_color")),
      "#666666"
    )
  }
})

test_that("border_top = 'none' kills the border on that side", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "footnote", border_top = "none")
  node <- spec@styles@layers[[1]]@style
  expect_identical(node@border_top_style, "none")
  expect_identical(node@border_top_width, 0)
})

# ---------------------------------------------------------------------
# blank_above / blank_below slots
# ---------------------------------------------------------------------

test_that("blank_above / blank_below land on style_node", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "title", blank_above = 1L, blank_below = 2L)
  node <- spec@styles@layers[[1]]@style
  expect_identical(node@blank_above, 1L)
  expect_identical(node@blank_below, 2L)
})

# ---------------------------------------------------------------------
# Argument-shape errors
# ---------------------------------------------------------------------

test_that("style() without a part styles the body", {
  spec <- tabular(cdisc_saf_demo) |> style(bold = TRUE)
  expect_length(spec@styles@layers, 1L)
  expect_identical(spec@styles@layers[[1]]@location$surface, "body")
})
