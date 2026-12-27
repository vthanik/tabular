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
      stat = tabular:::.col_spec_class(align = "left"),
      a = tabular:::.col_spec_class(align = "decimal")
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

# No verb merges body cells yet; `merge` goes on the style by hand.
merge_cells <- function(spec, i, j, id, ...) {
  spec <- style(spec, ..., rows = i, cols = j)
  layers <- spec@styles@layers
  n <- length(layers)
  node <- S7::set_props(layers[[n]]@style, merge = as.integer(id))
  layers[[n]] <- S7::set_props(layers[[n]], style = node)
  S7::set_props(spec, styles = S7::set_props(spec@styles, layers = layers))
}
merged_spec <- function() {
  data.frame(
    g = c("alpha", "alpha", "alpha", "omega"),
    a = c("p", "q", "r", "wide words here"),
    b = c("1", "2", "2", "hidden"),
    c = c("3", "2", "2", "hidden")
  ) |>
    tabular() |>
    merge_cells(1:3, "g", 1, border = brdr("thin", "solid", "#CC0000")) |>
    merge_cells(2:3, c("b", "c"), 2, align = "center") |>
    merge_cells(4, c("a", "b", "c"), 3, bold = TRUE)
}
emitted <- function(spec, ext) {
  f <- withr::local_tempfile(fileext = ext)
  emit(spec, f)
  if (ext == ".docx") {
    d <- withr::local_tempdir()
    utils::unzip(f, "word/document.xml", exdir = d)
    f <- file.path(d, "word", "document.xml")
  }
  paste(readLines(f, warn = FALSE), collapse = "\n")
}
count <- function(text, what) {
  lengths(regmatches(text, gregexpr(what, text, fixed = TRUE)))
}

test_that("merged body cells print as one cell in every format", {
  spec <- merged_spec()
  html <- emitted(spec, ".html")
  expect_equal(count(html, "<td rowspan=\"3\""), 1)
  expect_equal(count(html, "<td rowspan=\"2\" colspan=\"2\""), 1)
  expect_equal(count(html, "<td colspan=\"3\""), 1)

  docx <- emitted(spec, ".docx")
  expect_equal(count(docx, "<w:vMerge w:val=\"restart\"/>"), 2)
  expect_equal(count(docx, "<w:vMerge/>"), 3)
  expect_equal(count(docx, "<w:gridSpan w:val=\"2\"/><w:vMerge/>"), 1)

  rtf <- emitted(spec, ".rtf")
  expect_equal(count(rtf, "\\clvmgf"), 2)
  expect_equal(count(rtf, "\\clvmrg"), 3)

  tex <- emitted(spec, ".tex")
  expect_match(tex, "\\SetCell[r=3]{} alpha & p & 1 & 3 \\\\*", fixed = TRUE)
  expect_match(tex, "\\SetCell[r=2,c=2]{halign=c,", fixed = TRUE)
  expect_match(tex, " & r &  &  \\\\", fixed = TRUE)

  typ <- emitted(spec, ".typ")
  expect_match(typ, "table.cell(rowspan: 3,", fixed = TRUE)
  expect_match(typ, "table.cell(colspan: 2, rowspan: 2,", fixed = TRUE)

  # Text of the covered cells is gone everywhere.
  for (text in c(html, docx, rtf, tex, typ, emitted(spec, ".md"))) {
    expect_no_match(text, "hidden", fixed = TRUE)
    expect_equal(count(text, "alpha"), 1)
  }
})

test_that("text over several columns does not widen one of them", {
  width <- function(spec) as_grid(spec)@metadata$cols$a@width
  plain <- tabular(merged_spec()@data)
  expect_lt(width(merged_spec()), width(plain) / 2)
})

test_that("cells that sorting or a hidden column parts are not merged", {
  spec <- merged_spec() |>
    define_cols(b, visible = FALSE) |>
    sort_rows(by = "a")
  html <- emitted(spec, ".html")
  expect_equal(count(html, "colspan=\"3\""), 0)
  expect_equal(count(html, "<td colspan=\"2\""), 1)

  cells <- merged_spec()@data[c(1, 4, 2, 3), ]
  spec <- tabular(cells) |> merge_cells(c(1, 3, 4), "g", 1, italic = TRUE)
  expect_equal(count(emitted(spec, ".html"), "<td rowspan=\"2\""), 1)
})

test_that("a merged cell longer than a page may break in a PDF", {
  spec <- tabular(data.frame(g = "long", a = as.character(1:61))) |>
    merge_cells(1:60, "g", 1, border = brdr("thin", "solid", "#CC0000"))
  tex <- emitted(spec, ".tex")
  expect_no_match(tex, "r=60", fixed = TRUE)
  expect_equal(count(tex, "long &"), 2)
  # Only the first and the last row have a rule across.
  red <- regmatches(tex, gregexpr("hline\\{[0-9]+\\}=\\{1\\}\\{0.5pt", tex))[[
    1L
  ]]
  expect_length(red, 2)
  expect_no_match(emitted(spec, ".typ"), "rowspan: 60", fixed = TRUE)
  # Word breaks such a cell itself. HTML starts it again after its page mark.
  expect_equal(count(emitted(spec, ".docx"), "<w:vMerge/>"), 59)
  expect_equal(count(emitted(spec, ".html"), "<td rowspan"), 2)
})

test_that("underline, strike and highlight leave the padding alone", {
  df <- data.frame(a = c("1.25", "100.5"), b = c("x", "y"))
  spec <- tabular(df) |>
    define_cols(a, align = "decimal") |>
    style(cols = a, underline = TRUE, bold = TRUE) |>
    footnote("Note", rows = 2, cols = a)
  page <- as_grid(spec)@pages[[1L]]
  body <- tabular:::.body_layout(
    page$cells_text,
    cells_style = page$cells_style,
    preset = preset_spec()
  )
  runs <- body$rich[[1L, 1L]]@runs
  expect_identical(
    vapply(runs, `[[`, "", "type"),
    c("plain", "span")
  )
  expect_identical(runs[[2L]]$children[[1L]]$text, "1.25")
  # The rest of the look stays on the cell.
  node <- body$rows[[1L]]$cells[[1L]]$node
  expect_true(node@bold)
  expect_true(is.na(node@underline))
  expect_true(runs[[2L]]$node@underline)

  expect_match(
    emitted(spec, ".tex"),
    "\u00a0\u00a0\\underline{1.25}",
    fixed = TRUE
  )
  expect_match(emitted(spec, ".tex"), "\\textsuperscript{a}", fixed = TRUE)
  expect_match(emitted(spec, ".rtf"), "\\ul 1.25}", fixed = TRUE)
  expect_no_match(emitted(spec, ".html"), "underline;\">&nbsp;", fixed = TRUE)
})

test_that("a word wider than its column breaks inside it in a PDF (#83)", {
  long <- "Supercalifragilisticexpialidocious"
  data <- data.frame(
    a = c(long, paste("see", long), "x"),
    Averyveryverylongname = c("1", "2", "3"),
    c = "end"
  )
  x <- tabular(data) |>
    define_cols(a, width = 1) |>
    define_cols(2, width = 0.6) |>
    footnote("Note.", rows = 1, cols = "a") |>
    style(rows = 2, cols = "a", bold = TRUE)
  for (format in c("typst", "latex")) {
    source <- withr::local_tempfile(fileext = ".txt")
    emit(x, source, format = format)
    text <- paste(readLines(source), collapse = "\n")
    expect_no_match(text, long, fixed = TRUE)
    expect_no_match(text, "Averyveryverylongname", fixed = TRUE)
    expect_match(text, "see S", fixed = TRUE)
  }
  # Word breaks such a word by itself.
  rtf <- withr::local_tempfile(fileext = ".rtf")
  emit(x, rtf)
  expect_match(paste(readLines(rtf), collapse = ""), long, fixed = TRUE)

  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  pdf <- withr::local_tempfile(fileext = ".pdf")
  suppressMessages(emit(x, pdf, format = "typst"))
  words <- pdftools::pdf_data(pdf)[[1L]]
  first <- words$x[words$text == "1"]
  parts <- words[words$x < first - 5, ]
  expect_true(all(parts$x + parts$width <= first))
})

test_that("a long word breaks at a hyphen or a slash first (#83)", {
  break_words <- \(x, room) {
    out <- tabular:::.break_words(x, room * 600, "Courier")
    gsub("\u200b", "|", out, fixed = TRUE)
  }
  expect_identical(break_words("one two", 5), "one two")
  expect_identical(break_words("a-very/long-word", 6), "a-|very/|long-|word")
  expect_identical(break_words("abcdefg/hi j", 4), "a|b|c|d|e|f|g|/|hi j")
  # An accent stays on its letter.
  expect_identical(break_words("abe\u0301d", 3), "a|b|e\u0301|d")
})
