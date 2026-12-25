# A page with every kind of row: a group label, two data rows, a gap.
page_layout <- function(...) {
  text <- matrix(
    c("", "  n", "  Mean", "", "Age", "1", NA, ""),
    ncol = 2L,
    dimnames = list(NULL, c("stat", "a"))
  )
  tabular:::.body_layout(
    text,
    cols = list(
      stat = col_spec(align = "left"),
      a = col_spec(align = "decimal")
    ),
    cells_indent = cbind(c(0L, 1L, 1L, 0L), c(1L, 0L, 2L, 0L)),
    is_header_row = c(TRUE, FALSE, FALSE, FALSE),
    is_blank_row = c(FALSE, FALSE, FALSE, TRUE),
    ...
  )
}
cell_field <- function(row, field) vapply(row$cells, `[[`, 1L, field)

test_that(".body_layout() names each row and lays its cells over the columns", {
  rows <- page_layout()$rows
  expect_identical(
    vapply(rows, `[[`, "", "kind"),
    c("group", "data", "data", "blank")
  )
  # A group label is one cell from the column that holds it, over all.
  expect_identical(cell_field(rows[[1L]], "col"), 2L)
  expect_identical(cell_field(rows[[1L]], "span"), 2L)
  expect_identical(cell_field(rows[[2L]], "col"), 1:2)
  expect_identical(cell_field(rows[[2L]], "span"), c(1L, 1L))
  expect_identical(cell_field(rows[[4L]], "span"), 2L)
})

test_that(".body_layout() resolves indent and alignment", {
  layout <- page_layout()
  rows <- layout$rows
  expect_identical(cell_field(rows[[1L]], "depth"), 1L)
  # An empty (NA) cell takes no indent.
  expect_identical(cell_field(rows[[3L]], "depth"), c(1L, 0L))
  expect_identical(layout$text[2L, 1L], c(stat = "n"))
  expect_identical(
    vapply(rows[[2L]]$cells, `[[`, "", "halign"),
    c("left", "center")
  )
  # A column's alignment does not reach a cell that spans the table.
  expect_identical(rows[[1L]]$cells[[1L]]$halign, NA_character_)
})

test_that(".body_layout() takes the keep mask, or glues all rows but the last", {
  keep <- function(...) vapply(page_layout(...)$rows, `[[`, NA, "keep")
  expect_identical(keep(), rep(FALSE, 4L))
  expect_identical(keep(glue = TRUE), c(TRUE, TRUE, TRUE, FALSE))
  expect_identical(
    keep(keep_with_next = c(TRUE, NA, FALSE, FALSE), glue = TRUE),
    c(TRUE, FALSE, FALSE, FALSE)
  )
})

test_that(".body_layout() copes with a group row that has no label", {
  layout <- tabular:::.body_layout(
    matrix("", 1L, 2L, dimnames = list(NULL, c("a", "b"))),
    is_header_row = TRUE
  )
  cell <- layout$rows[[1L]]$cells[[1L]]
  expect_identical(cell$col, NA_integer_)
  expect_identical(cell$span, 2L)
  expect_identical(cell$depth, 0L)
})
