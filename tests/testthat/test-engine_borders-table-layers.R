# table layer routing in engine_style(). Walks the same
# 4-tier cascade as engine_style, but stamps per-side border triples
# onto the body cells_style matrix.

build_grid <- function() {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp)
  list(spec = spec, cells_style = tabular:::engine_style(spec))
}

test_that("table (side = 'outer_top') is structural via the manifest, not per-cell", {
  g <- build_grid()
  spec <- g$spec |>
    style(part = "table", border_top = brdr("thick"))
  cs <- tabular:::engine_style(spec)
  # Outer top is drawn structurally at the header band's top rule (above
  # the body), which a per-cell body stamp cannot reach, so no per-cell
  # top stamp lands; the manifest carries the resolved triple.
  expect_true(is.na(cs[[1L, 1L]]@border_top_style))
  man <- tabular:::.body_border_manifest(spec)
  expect_identical(man$outer_top$style, "solid")
  expect_true(man$outer_top$width > 0)
})

test_that("table (side = 'outer_bottom') stamps the last row's bottom border", {
  g <- build_grid()
  spec <- g$spec |>
    style(part = "table", border_bottom = brdr("thin"))
  cs <- tabular:::engine_style(spec)
  expect_identical(cs[[2L, 1L]]@border_bottom_style, "solid")
  expect_true(is.na(cs[[1L, 1L]]@border_bottom_style))
})

test_that("table (side = 'outer') stamps bottom per-cell, top/L/R via manifest", {
  g <- build_grid()
  spec <- g$spec |>
    style(part = "table", border = brdr("thin"))
  cs <- tabular:::engine_style(spec)
  # Bottom is stamped per-cell (the last body row's bottom IS the table
  # bottom, coinciding with the chrome bottomrule).
  expect_identical(cs[[2L, 1L]]@border_bottom_style, "solid")
  # Top / left / right are NOT stamped per-cell; they are drawn
  # structurally from the manifest so the edges span the synthesised
  # special rows (top rides the header band). The per-cell scalars stay NA.
  expect_true(is.na(cs[[1L, 1L]]@border_top_style))
  expect_true(is.na(cs[[1L, 1L]]@border_left_style))
  expect_true(is.na(cs[[1L, 2L]]@border_right_style))
  man <- tabular:::.body_border_manifest(spec)
  expect_identical(man$outer_top$style, "solid")
  expect_identical(man$outer_left$style, "solid")
  expect_identical(man$outer_right$style, "solid")
})

test_that("table (side = 'rows') stamps every row except first on the top side", {
  g <- build_grid()
  spec <- g$spec |>
    preset(rules = list(rowrule = brdr("thin")))
  cs <- tabular:::engine_style(spec)
  expect_true(is.na(cs[[1L, 1L]]@border_top_style))
  expect_identical(cs[[2L, 1L]]@border_top_style, "solid")
})

test_that("table (side = 'cols') stamps every visible col except first on the left side", {
  g <- build_grid()
  spec <- g$spec |>
    preset(rules = list(colrule = brdr("thin")))
  cs <- tabular:::engine_style(spec)
  expect_true(is.na(cs[[1L, 1L]]@border_left_style))
  expect_identical(cs[[1L, 2L]]@border_left_style, "solid")
})

test_that("table layers compose in cascade order (last write wins)", {
  g <- build_grid()
  # First layer says outer_top is "double"; the later layer overrides
  # to thin solid (layer order is precedence within the cascade).
  spec <- g$spec |>
    style(part = "table", border_top = brdr("thick", "double")) |>
    style(part = "table", border_top = brdr("thin", "solid"))
  # outer_top is manifest-routed; the later layer's "solid" wins.
  man <- tabular:::.body_border_manifest(spec)
  expect_identical(man$outer_top$style, "solid")
})

test_that("rules='frame' draws L/R structurally via the manifest, not per-cell (#frame-left)", {
  # `variable` is a section group host: engine_group_display() pulls it
  # out of the body into synthesised section rows AFTER engine_style()
  # runs. The frame's vertical edges are drawn structurally by each
  # backend from the manifest (so they span the synthesised spanner /
  # blank / group-header rows), NOT as per-cell stamps that would only
  # reach data rows. So no per-cell L/R stamp lands at all.
  spec <- tabular(cdisc_saf_demo, titles = "t", footnotes = "f") |>
    define_cols(stat_label, align = "left") |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    preset(rules = "frame")
  cs <- tabular:::engine_style(spec)
  expect_true(is.na(cs[[1L, "stat_label"]]@border_left_style))
  expect_true(is.na(cs[[1L, "Total"]]@border_right_style))
  # The resolved L/R edges live in the manifest for the backends.
  man <- tabular:::.body_border_manifest(spec)
  expect_false(is.null(man$outer_left))
  expect_false(is.null(man$outer_right))
})
