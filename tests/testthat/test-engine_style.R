# engine_style() — resolves the predicate cascade into a per-cell
# style matrix. Covers all 9 plan edge cases for predicate eval.

# ---- empty spec -----------------------------------------------------

test_that("engine_style() returns a default-filled grid when no styles set", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp)
  grid <- tabular:::engine_style(spec)
  expect_equal(dim(grid), c(2L, 2L))
  expect_identical(colnames(grid), c("stat_label", "n"))
  # All cells are the default style_node (all-NA fields)
  for (i in seq_len(2)) {
    for (j in seq_len(2)) {
      expect_true(is_style_node(grid[[i, j]]))
      expect_true(is.na(grid[[i, j]]@bold))
    }
  }
})

# ---- scope = "row" applies to all cells in matching rows ----------

test_that("engine_style() row-scope applies to all cells in matching rows", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp) |>
    style(rows = n > 1, bold = TRUE)
  grid <- tabular:::engine_style(spec)
  # Row 2 (n=2): both cells bold
  expect_identical(grid[[2L, 1L]]@bold, TRUE)
  expect_identical(grid[[2L, 2L]]@bold, TRUE)
  # Row 1: not bold (NA default)
  expect_true(is.na(grid[[1L, 1L]]@bold))
  expect_true(is.na(grid[[1L, 2L]]@bold))
})

# ---- column targeting via `j = ...` ---------------------------------

test_that("engine_style() honours `j = <col>` to scope to a column", {
  resp <- data.frame(
    stat_label = c("R", "NR"),
    pvalue = c(0.01, 0.5),
    other = c(10L, 20L)
  )
  spec <- tabular(resp) |>
    style(rows = pvalue < 0.05, cols = pvalue, color = "red")
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[1L, 2L]]@color, "#FF0000")
  expect_true(is.na(grid[[1L, 3L]]@color))
  expect_true(is.na(grid[[1L, 1L]]@color))
  expect_true(is.na(grid[[2L, 2L]]@color))
})

test_that("engine_style() with `where = TRUE` (no `j`) paints every visible column", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp) |>
    style(bold = TRUE)
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[1L, 1L]]@bold, TRUE)
  expect_identical(grid[[1L, 2L]]@bold, TRUE)
  expect_identical(grid[[2L, 1L]]@bold, TRUE)
})

# ---- multi-predicate accumulation: later wins for overlaps --------

test_that("engine_style() later predicate overrides earlier for overlapping cells", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp) |>
    style(color = "blue") |>
    style(rows = n > 1, color = "red")
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[1L, 1L]]@color, "#0000FF") # only first predicate matches
  expect_identical(grid[[2L, 1L]]@color, "#FF0000") # second predicate wins
})

test_that("engine_style() merge preserves non-overlapping fields", {
  resp <- data.frame(stat_label = "R", n = 1L)
  spec <- tabular(resp) |>
    style(bold = TRUE) |>
    style(italic = TRUE)
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[1L, 1L]]@bold, TRUE)
  expect_identical(grid[[1L, 1L]]@italic, TRUE)
})

# ---- edge case 9: zero-match predicate is a no-op -----------------

test_that("engine_style() with zero-match predicate is a no-op", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp) |>
    style(rows = n > 999, bold = TRUE)
  grid <- tabular:::engine_style(spec)
  expect_true(is.na(grid[[1L, 1L]]@bold))
  expect_true(is.na(grid[[2L, 1L]]@bold))
})

# ---- edge case 3: non-logical eval -> error -----------------------

test_that("style() rejects a condition that is not logical", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  expect_error(
    tabular(resp) |>
      style(rows = stat_label, bold = TRUE),
    class = "tabular_error_input"
  )
})

# ---- edge case 1: where references unknown col --------------------

test_that("style() rewraps eval errors as tabular_error_input", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  expect_error(
    tabular(resp) |>
      style(rows = no_such_col == 1, bold = TRUE),
    class = "tabular_error_input"
  )
})

# ---- length-1 recycling -------------------------------------------

test_that("engine_style() recycles a length-1 logical to nrow", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  spec <- tabular(resp) |>
    style(bold = TRUE)
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[1L, 1L]]@bold, TRUE)
  expect_identical(grid[[2L, 1L]]@bold, TRUE)
})

test_that("style() rejects a condition with wrong length", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  # Length-3 where on a 2-row data frame.
  expect_error(
    tabular(resp) |>
      style(rows = c(TRUE, FALSE, TRUE), bold = TRUE),
    class = "tabular_error_input"
  )
})

# ---- edge case 2: predicate references upstream-derived column ----

test_that("engine_style() allows predicates on upstream-derived columns", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  resp$twice <- resp$n * 2L
  spec <- tabular(resp) |>
    style(rows = twice > 2L, bold = TRUE)
  grid <- tabular:::engine_style(spec)
  expect_identical(grid[[2L, 1L]]@bold, TRUE)
  expect_true(is.na(grid[[1L, 1L]]@bold))
})

# ---- snapshot for engine error message coherence ------------------

test_that("style() error snapshot on unknown column in predicate", {
  resp <- data.frame(stat_label = c("R", "NR"), n = c(1L, 2L))
  expect_snapshot(
    error = TRUE,
    tabular(resp) |>
      style(rows = no_such_col == 1, bold = TRUE)
  )
})

# ---------------------------------------------------------------------
# Rows and columns that do not exist stop style() at the call.
# ---------------------------------------------------------------------

test_that("style() aborts on non-logical condition", {
  expect_error(
    tabular(data.frame(x = 1:3)) |>
      style(rows = "x", bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("style() aborts when condition length is wrong", {
  # Use a condition that returns a length-2 logical on a 3-row data
  # frame to trigger the length-mismatch branch.
  expect_error(
    tabular(data.frame(x = 1:3)) |>
      style(rows = c(TRUE, FALSE), bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("style() aborts on numeric i out of bounds", {
  expect_error(
    tabular(data.frame(x = 1:3)) |>
      style(rows = 1:5, bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("style() aborts on logical i with wrong length", {
  expect_error(
    tabular(data.frame(x = 1:3)) |>
      style(rows = c(TRUE, FALSE), bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("style() aborts on unknown character j", {
  expect_error(
    tabular(data.frame(x = 1:3, y = 4:6)) |>
      style(cols = nope, bold = TRUE),
    class = "tabular_error_input"
  )
})

# Row numbers and conditions refer to the input table -------------------

rownum_spec <- function() {
  tabular(data.frame(
    sex = rep(c("F", "M"), each = 3),
    lab = letters[1:6],
    n = c(3, 1, 2, 6, 4, 5)
  ))
}

# Which `lab` values carry bold, across every page.
bold_labs <- function(spec) {
  pages <- as_grid(spec)@pages
  unlist(
    lapply(pages, function(p) {
      j <- match("lab", colnames(p$cells_text))
      on <- vapply(
        seq_len(nrow(p$cells_text)),
        function(r) isTRUE(p$cells_style[[r, j]]@bold),
        logical(1L)
      )
      trimws(p$cells_text[on, j])
    }),
    use.names = FALSE
  )
}

test_that("row numbers follow the input rows through sort_rows()", {
  s <- rownum_spec() |> sort_rows(by = "n", descending = TRUE)
  expect_identical(
    bold_labs(style(s, rows = 2, bold = TRUE)),
    "b"
  )
  expect_identical(
    bold_labs(style(
      s,
      rows = c(TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
      bold = TRUE
    )),
    "a"
  )
})

test_that("row numbers and conditions see the whole table under subgroup()", {
  s <- rownum_spec() |>
    subgroup(by = "sex") |>
    sort_rows(by = "n")
  # Row 5 is past the end of either three-row subgroup.
  expect_identical(
    bold_labs(style(s, rows = 5, bold = TRUE)),
    "e"
  )
  # One maximum for the table, not one for each subgroup.
  expect_identical(
    bold_labs(style(s, rows = n == max(n), bold = TRUE)),
    "d"
  )
  expect_error(
    as_grid(style(s, rows = 7, bold = TRUE)),
    class = "tabular_error_input"
  )
})

test_that("a footnote on a row number marks that input row only", {
  s <- rownum_spec() |>
    subgroup(by = "sex") |>
    sort_rows(by = "n") |>
    footnote("Late.", rows = 5, cols = lab)
  f <- withr::local_tempfile(fileext = ".md")
  emit(s, f)
  marked <- grep("^a^", readLines(f), value = TRUE, fixed = TRUE)
  expect_length(marked, 1L)
  expect_match(marked, "| e", fixed = TRUE)
})

test_that("group headings (where = ) sees the whole table", {
  s <- rownum_spec() |>
    define_cols(sex, visible = TRUE) |>
    row_groups(by = "sex") |>
    sort_rows(by = c("sex", "n"), descending = c(TRUE, FALSE)) |>
    style(rows = n == min(n), part = "group", italic = TRUE)
  p <- as_grid(s)@pages[[1L]]
  hdr <- which(p$is_header_row)
  expect_length(hdr, 2L)
  # The first row of the F group after sorting is input row 2, n = 1.
  j <- match("lab", colnames(p$cells_text))
  on <- vapply(
    hdr,
    function(r) isTRUE(p$cells_style[[r, j]]@italic),
    logical(1L)
  )
  expect_identical(on, c(FALSE, TRUE))
})
