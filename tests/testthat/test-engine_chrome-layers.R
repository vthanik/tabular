# engine_chrome_borders() — chrome-surface layer routing. Layers
# whose location is cells_headers / cells_title / cells_footnotes
# / cells_subgroup_labels / cells_pagehead / cells_pagefoot
# populate chrome_style$surfaces (text props) and the matching
# chrome_style$borders region (border triple).

# ---------------------------------------------------------------------
# Text properties merge onto chrome_style$surfaces[<key>]
# ---------------------------------------------------------------------

test_that("header text props land on chrome_style$surfaces$header", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "header", bold = TRUE, color = "navy")
  cs <- tabular:::engine_chrome_borders(spec)
  node <- cs$surfaces$header
  expect_identical(node@bold, TRUE)
  expect_identical(node@color, "#000080")
})

test_that("title text props land on chrome_style$surfaces$title", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "title", align = "left", font_size = 12)
  cs <- tabular:::engine_chrome_borders(spec)
  node <- cs$surfaces$title
  expect_identical(node@halign, "left")
  expect_identical(node@font_size, 12)
})

test_that("footnotes text props land on chrome_style$surfaces$footer", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "footnote", italic = TRUE, font_size = 8)
  cs <- tabular:::engine_chrome_borders(spec)
  node <- cs$surfaces$footer
  expect_identical(node@italic, TRUE)
  expect_identical(node@font_size, 8)
})

test_that("page header (no slot) broadcasts text props to every pagehead slot", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "pagehead", font_family = "Inter")
  cs <- tabular:::engine_chrome_borders(spec)
  for (s in c("left", "center", "right")) {
    expect_identical(cs$surfaces$pagehead[[s]]@font_family, "Inter")
  }
})

test_that("page footer (no slot) broadcasts text props to every pagefoot slot", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "pagefoot", font_size = 7)
  cs <- tabular:::engine_chrome_borders(spec)
  for (s in c("left", "center", "right")) {
    expect_identical(cs$surfaces$pagefoot[[s]]@font_size, 7)
  }
})

test_that("page header (slot = ...) targets exactly one slot", {
  spec <- tabular(cdisc_saf_demo) |>
    style(cols = center, part = "pagehead", bold = TRUE, color = "#ff0000")
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$surfaces$pagehead$center@bold, TRUE)
  expect_identical(cs$surfaces$pagehead$center@color, "#ff0000")
  expect_true(is.na(cs$surfaces$pagehead$left@bold))
  expect_true(is.na(cs$surfaces$pagehead$right@bold))
})

test_that("subgroup banner text props land on chrome_style$surfaces$subgroup", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "subgroup", background = "#eef")
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$surfaces$subgroup@background, "#EEEEFF")
})

# ---------------------------------------------------------------------
# Borders land on the matching chrome border region
# ---------------------------------------------------------------------

test_that("header (border_top = brdr) writes header_top region", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "header", border_top = brdr("thick", "double"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$header_top$style, "double")
  expect_true(cs$borders$header_top$width > 0)
})

test_that("header (border_bottom = brdr) writes header_bottom region", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "header", border_bottom = brdr("thin"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$header_bottom$style, "solid")
})

test_that("page header (border_bottom = brdr) writes pagehead_bottom", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "pagehead", border_bottom = brdr("thin"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$pagehead_bottom$style, "solid")
})

test_that("page footer (border_top = brdr) writes pagefoot_top", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "pagefoot", border_top = brdr("thin"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$pagefoot_top$style, "solid")
})

test_that("footnotes (border_top = brdr) writes footer_top", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "footnote", border_top = brdr("thin"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$footer_top$style, "solid")
})

test_that("subgroup banner (border_bottom = brdr) writes subgroup_bottom", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "subgroup", border_bottom = brdr("thin"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$subgroup_bottom$style, "solid")
})

# ---------------------------------------------------------------------
# Cascade composition
# ---------------------------------------------------------------------

test_that("multiple layers on the same surface compose (later wins per attr)", {
  spec <- tabular(cdisc_saf_demo) |>
    style(part = "header", bold = TRUE, color = "red") |>
    style(part = "header", color = "blue")
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$surfaces$header@bold, TRUE)
  expect_identical(cs$surfaces$header@color, "#0000FF")
})

test_that("style(cells_headers) layer over the rules toprule wins", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(rules = list(toprule = brdr("thick", "double"))) |>
    style(part = "header", border_top = brdr("thin", "solid"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_identical(cs$borders$header_top$style, "solid")
})
