# L3 width_mode on preset_spec — table-level column-sizing policy.
#
# Mirrors Word's Table Layout menu (Auto-fit Contents / Auto-fit
# Window / Fixed Column Width). Single knob per table; per-column
# pinning happens via define_cols(width = ...) and is layered on top.

# ---------------------------------------------------------------------
# preset_spec validator
# ---------------------------------------------------------------------

test_that("preset_spec defaults width_mode to 'content' (today's behavior)", {
  ps <- preset_spec()
  expect_equal(ps@width_mode, "content")
})

test_that("preset_spec accepts every value in the enum", {
  for (mode in c("content", "window", "fixed")) {
    ps <- preset_spec(width_mode = mode)
    expect_equal(ps@width_mode, mode, info = mode)
  }
})

test_that("preset_spec rejects an unknown width_mode", {
  expect_error(preset_spec(width_mode = "nope"))
})

test_that("preset() user verb accepts width_mode and passes it through", {
  spec <- tabular(cdisc_saf_demo) |> preset(width_mode = "window")
  eff <- tabular:::.effective_preset(spec)
  expect_equal(eff@width_mode, "window")
})

# ---------------------------------------------------------------------
# .distribute_widths() dispatch on mode
# ---------------------------------------------------------------------

test_that(".distribute_widths() default mode='content' preserves natural-fit (no expansion)", {
  widths <- list(
    a = list(kind = "auto", value = 1.0),
    b = list(kind = "auto", value = 1.5)
  )
  out <- tabular:::.distribute_widths(
    widths,
    available = 8.0,
    mode = "content"
  )
  # Auto cols sum to 2.5 in; remaining is 8 in. Natural fit -> don't expand,
  # but for the 1 pt that keeps Word from wrapping (#87).
  expect_equal(unname(out["a"]), 1.0 + 1 / 72)
  expect_equal(unname(out["b"]), 1.5 + 1 / 72)
})

test_that(".distribute_widths() mode='window' scales auto cols proportionally to fill the residual", {
  widths <- list(
    a = list(kind = "pin", value = 2.0),
    b = list(kind = "auto", value = 1.0),
    c = list(kind = "auto", value = 1.5)
  )
  out <- tabular:::.distribute_widths(
    widths,
    available = 8.0,
    mode = "window"
  )
  expect_equal(unname(out["a"]), 2.0)
  # Remaining = 8 - 2 = 6 in; scaled by natural width (sum_auto = 2.5),
  # scale factor 6 / 2.5 = 2.4 -> b = 2.4, c = 3.6 (proportions preserved).
  expect_equal(unname(out["b"]), 2.4)
  expect_equal(unname(out["c"]), 3.6)
  # Auto group fills the residual exactly and keeps the 1 : 1.5 ratio.
  expect_equal(unname(out["b"]) + unname(out["c"]), 6.0)
  expect_equal(unname(out["c"]) / unname(out["b"]), 1.5)
})

test_that(".distribute_widths() mode='window' with single auto col claims entire residual", {
  widths <- list(
    a = list(kind = "pin", value = 1.5),
    b = list(kind = "auto", value = 0.5)
  )
  out <- tabular:::.distribute_widths(
    widths,
    available = 6.5,
    mode = "window"
  )
  expect_equal(unname(out["b"]), 5.0)
})

test_that(".distribute_widths() mode='fixed' collapses auto cols to the minimum width", {
  widths <- list(
    a = list(kind = "pin", value = 2.0),
    b = list(kind = "auto", value = 1.0)
  )
  out <- tabular:::.distribute_widths(widths, available = 8.0, mode = "fixed")
  expect_equal(unname(out["a"]), 2.0)
  expect_equal(unname(out["b"]), tabular:::.min_auto_width_in)
})

test_that(".distribute_widths() mode='content' keeps natural width on overflow + warns", {
  # Word AutoFit-to-Contents: auto columns are NEVER silently shrunk.
  # When the natural total overflows the page, columns keep their
  # measured width and a tabular_warning_layout fires so the user can
  # set explicit widths or switch width_mode.
  widths <- list(
    a = list(kind = "pin", value = 3.0),
    b = list(kind = "auto", value = 4.0),
    c = list(kind = "auto", value = 6.0)
  )
  expect_warning(
    tabular:::.distribute_widths(widths, available = 10.0, mode = "content"),
    class = "tabular_warning_layout"
  )
  out <- suppressWarnings(
    tabular:::.distribute_widths(widths, available = 10.0, mode = "content")
  )
  # No shrink: auto columns keep their natural widths; the table
  # overflows (3 + 4 + 6 = 13 > 10).
  expect_equal(unname(out["a"]), 3.0)
  expect_equal(unname(out["b"]), 4.0)
  expect_equal(unname(out["c"]), 6.0)
})

# ---------------------------------------------------------------------
# Boundary cases
# ---------------------------------------------------------------------

test_that(".distribute_widths() with no auto cols returns pin + pct unchanged regardless of mode", {
  widths <- list(
    a = list(kind = "pin", value = 2.0),
    b = list(kind = "pct", value = 25)
  )
  for (mode in c("content", "window", "fixed")) {
    out <- tabular:::.distribute_widths(widths, available = 8.0, mode = mode)
    expect_equal(unname(out["a"]), 2.0, info = mode)
    expect_equal(unname(out["b"]), 2.0, info = mode) # 25% of 8
  }
})

test_that(".distribute_widths() warns when pinned widths overflow regardless of mode", {
  widths <- list(
    a = list(kind = "pin", value = 10.0),
    b = list(kind = "auto", value = 1.0)
  )
  expect_warning(
    tabular:::.distribute_widths(widths, available = 8.0, mode = "window"),
    class = "tabular_warning_layout"
  )
})

# ---------------------------------------------------------------------
# End-to-end: as_grid() respects preset@width_mode
# ---------------------------------------------------------------------

test_that("as_grid() under preset(width_mode='window') expands auto columns to fill the page", {
  spec <- tabular(cdisc_saf_demo) |> preset(width_mode = "window")
  grid <- as_grid(spec)
  cols_resolved <- grid@metadata$cols
  total <- sum(vapply(cols_resolved, function(cs) cs@width, numeric(1L)))
  available <- tabular:::.available_content_width(
    tabular:::.effective_preset(spec)
  )
  # In window mode, auto cols fill the residual; total ~= available.
  expect_equal(total, available, tolerance = 1e-6)
})

test_that("as_grid() under preset(width_mode='fixed') collapses auto cols to the minimum", {
  # Use display='collapse' so the variable column stays visible;
  # otherwise section mode hides it and the test's expectation
  # about variable@width going to .min_auto_width_in is moot.
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo"
      )
    ) |>
    define_cols(placebo, width = 1.5) |>
    row_groups(by = "variable", display = "collapse") |>
    preset(width_mode = "fixed")
  grid <- as_grid(spec)
  cols_resolved <- grid@metadata$cols
  # The pinned column survives; the two auto cols collapse to min.
  expect_equal(cols_resolved$placebo@width, 1.5)
  expect_equal(
    cols_resolved$variable@width,
    tabular:::.min_auto_width_in
  )
  expect_equal(
    cols_resolved$stat_label@width,
    tabular:::.min_auto_width_in
  )
})

test_that("as_grid() under default preset(width_mode='content') matches today's behavior", {
  spec_default <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo"
      )
    ) |>
    row_groups(by = "variable", display = "collapse")
  spec_explicit <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo"
      )
    ) |>
    row_groups(by = "variable", display = "collapse") |>
    preset(width_mode = "content")
  # suppress the incidental overflow warning (content mode, wide demo).
  g1 <- suppressWarnings(as_grid(spec_default))
  g2 <- suppressWarnings(as_grid(spec_explicit))
  # Resolved widths byte-identical between default and explicit content.
  w1 <- vapply(g1@metadata$cols, function(cs) cs@width, numeric(1L))
  w2 <- vapply(g2@metadata$cols, function(cs) cs@width, numeric(1L))
  expect_equal(w1, w2)
})

test_that("a table split over panels is measured page by page", {
  wide <- as.data.frame(stats::setNames(
    rep(list(strrep("word ", 6)), 8),
    letters[1:8]
  ))
  split <- tabular(wide) |> paginate(panels = 4)
  expect_no_warning(grid <- as_grid(split))
  width <- vapply(grid@metadata$cols, \(col) col@width, 0)
  one <- suppressWarnings(as_grid(tabular(wide)))@metadata$cols$a@width
  # A page of the split table has room, the whole table has none (#87).
  expect_equal(unname(width), rep(one + 1 / 72, 8L))
  # "window" fills each page, not all pages together.
  full <- as_grid(preset(split, width_mode = "window"))
  width <- vapply(full@metadata$cols, \(col) col@width, 0)
  expect_equal(width[["a"]] + width[["b"]], 9)
  # Still too wide on one page.
  expect_warning(as_grid(paginate(split, panels = 2)), "exceed")
})

test_that("a finished table fits the page as in a browser", {
  widths <- function(body, header = NULL, ...) {
    grid <- as_grid(new_tabular(body, header, ...))
    unname(vapply(grid@metadata$cols, \(col) col@width, 0))
  }
  long <- strrep("word ", 40)
  # It has room: a header of several words stays on one line.
  words <- matrix("Primary system organ class")
  expect_gt(
    widths(matrix("a"), words),
    widths(matrix("a"), matrix("Primary"))
  )
  # Too wide: the text wraps, and the short column is not squeezed.
  expect_no_warning(wide <- widths(matrix(c("12", long, long), 1L)))
  expect_equal(sum(wide), 9)
  expect_equal(wide[[2L]], wide[[3L]])
  expect_gt(wide[[2L]], 4)
  # A word is never cut, and a cell that must not wrap stays whole.
  solid <- strrep("w", 60)
  expect_no_warning(wide <- widths(matrix(c(solid, long, long), 1L)))
  expect_gte(wide[[1L]], widths(matrix(solid)))
  whole <- list(
    text = matrix(c("a b c d e f", long, long), 1L),
    style = matrix(c(1, NA, NA), 1L)
  )
  expect_no_warning(wide <- widths(whole, styles = data.frame(wrap = FALSE)))
  expect_gte(wide[[1L]] + 1e-8, widths(matrix("a b c d e f")))
  # Words too long for the page: say what helps with such a table.
  expect_warning(widths(matrix(rep(solid, 4L), 1L)), "paginate")
})

test_that("a set width of a finished table never cuts a word", {
  widths <- function(body, width) {
    grid <- as_grid(new_tabular(body, width = width))
    unname(vapply(grid@metadata$cols, \(col) col@width, 0))
  }
  word <- strrep("w", 20)
  one <- widths(matrix(word), NULL)
  expect_gt(one, 1.5)
  # The narrow column grows to its word; the others keep their width.
  body <- matrix(c(word, "a b c", "d"), 1L)
  expect_equal(widths(body, c(0.75, 2, 0.75)), c(one, 2, 0.75))
  expect_equal(widths(body, c(3, 0.75, 0.75)), c(3, 0.75, 0.75))
  # On a full page the wide columns make room.
  expect_equal(widths(body, c(0.75, 4.25, 4)) |> sum(), 9)
  expect_equal(widths(body, c(0.75, 4.25, 4))[[1L]], one)
  # Paper cannot scroll: set widths beyond the page shrink to fit it.
  expect_equal(sum(widths(body, c(5, 5, 5))), 9)
  # What no width can fit is said with advice that a finished table can use.
  solid <- matrix(rep(strrep("w", 60), 4L), 1L)
  spec <- new_tabular(solid, width = rep(4, 4))
  file <- withr::local_tempfile(fileext = ".rtf")
  said <- character()
  withCallingHandlers(emit(spec, file), warning = \(w) {
    said <<- c(said, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  expect_length(said, 1L)
  expect_match(said, "paginate")
})
