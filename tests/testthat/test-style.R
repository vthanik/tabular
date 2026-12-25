# style() — unified styling verb. Each call appends one `style_layer`
# to `spec@styles@layers`. Tests cover the verb's argument-shape
# contract; engine-level layer application is tested in
# test-engine_style.R / test-style-layers.R.

# ---- happy path -----------------------------------------------------

test_that("style() stores one style_layer per call", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE, .at = cells_body(where = TRUE))
  expect_true(is_style_spec(spec@styles))
  expect_length(spec@styles@layers, 1L)
  expect_true(is_style_layer(spec@styles@layers[[1]]))
})

test_that("style() captures `at` as a tabular_location", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE, .at = cells_body(where = TRUE))
  loc <- spec@styles@layers[[1]]@location
  expect_true(is_tabular_location(loc))
  expect_identical(loc$surface, "body")
})

test_that("style() builds a style_node from variadic attrs", {
  spec <- tabular(cdisc_saf_demo) |>
    style(
      bold = TRUE,
      color = "red",
      font_size = 8,
      .at = cells_body(where = TRUE)
    )
  node <- spec@styles@layers[[1]]@style
  expect_true(is_style_node(node))
  expect_identical(node@bold, TRUE)
  expect_identical(node@color, "#FF0000")
  expect_identical(node@font_size, 8)
})

# ---- multiple calls accumulate --------------------------------------

test_that("style() called twice accumulates layers", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE, .at = cells_body(where = TRUE)) |>
    style(italic = TRUE, .at = cells_body(where = TRUE))
  expect_length(spec@styles@layers, 2L)
})

# ---- argument-shape errors -----------------------------------------

test_that("style() errors when no attributes supplied", {
  expect_error(
    tabular(cdisc_saf_demo) |> style(.at = cells_body(where = TRUE)),
    class = "tabular_error_input"
  )
})

test_that("style() warns on an unknown attribute name", {
  expect_warning(
    tabular(cdisc_saf_demo) |>
      style(jiggle = TRUE, .at = cells_body(where = TRUE)),
    "jiggle",
    class = "tabular_warning_input"
  )
})

test_that("style() drops unknown attrs from the constructed node", {
  withr::local_options(list(rlang_warning_verbosity = "quiet"))
  suppressWarnings({
    spec <- tabular(cdisc_saf_demo) |>
      style(bold = TRUE, jiggle = TRUE, .at = cells_body(where = TRUE))
  })
  node <- spec@styles@layers[[1]]@style
  expect_identical(node@bold, TRUE)
})

test_that("style() rejects non-spec / non-template first argument", {
  expect_error(
    style(data.frame(x = 1), bold = TRUE, .at = cells_body(where = TRUE)),
    class = "tabular_error_input"
  )
})

test_that("style() errors when .at is not a tabular_location", {
  expect_error(
    tabular(cdisc_saf_demo) |> style(bold = TRUE, .at = "not a location"),
    class = "tabular_error_input"
  )
})

test_that("style() rejects unnamed attribute args", {
  expect_error(
    tabular(cdisc_saf_demo) |>
      style(TRUE, .at = cells_body(where = TRUE)),
    class = "tabular_error_input"
  )
})

# ---- snapshot for error message coherence ---------------------------

test_that("style() error snapshots", {
  expect_snapshot(
    error = TRUE,
    tabular(cdisc_saf_demo) |> style(.at = cells_body(where = TRUE))
  )
  expect_snapshot(
    error = TRUE,
    tabular(cdisc_saf_demo) |> style(bold = TRUE, .at = "not a location")
  )
})

test_that("a whole-number double blank_above is coerced to integer", {
  spec <- tabular(cdisc_saf_demo, titles = "T") |>
    style(blank_above = 2, .at = cells_title())
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@blank_above, 2L)
})

test_that("a scalar padding broadcasts to all four per-side fields", {
  spec <- tabular(cdisc_saf_demo) |>
    style(padding = 3, .at = cells_body())
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@padding_top, 3)
  expect_identical(node@padding_right, 3)
  expect_identical(node@padding_bottom, 3)
  expect_identical(node@padding_left, 3)
})

test_that("a named padding vector sets only the listed per-side fields", {
  spec <- tabular(cdisc_saf_demo) |>
    style(padding = c(top = 1, left = 2), .at = cells_body())
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@padding_top, 1)
  expect_identical(node@padding_left, 2)
  expect_true(is.na(node@padding_right))
  expect_true(is.na(node@padding_bottom))
})

test_that("style() rejects the legacy nested-list padding form (#knob-shape)", {
  expect_error(
    tabular(cdisc_saf_demo) |>
      style(padding = list(top = 5, bottom = 3), .at = cells_body()),
    class = "tabular_error_input"
  )
})

# ---------------------------------------------------------------------
# style() on a figure: chrome surfaces only (Part 7)
# ---------------------------------------------------------------------

test_that("style() accepts a figure at its chrome surfaces", {
  fig <- figure(function() plot(1), titles = "T", footnotes = "fn")
  expect_no_error(style(fig, font_size = 12, .at = cells_title()))
  expect_no_error(style(fig, color = "red", .at = cells_footnotes()))
  expect_no_error(style(fig, bold = TRUE, .at = cells_pagehead()))
  expect_no_error(style(fig, italic = TRUE, .at = cells_pagefoot()))
  styled <- style(fig, font_size = 12, .at = cells_title())
  expect_true(is_figure_spec(styled))
  expect_true(is_style_spec(styled@styles))
})

test_that("style() rejects a figure at table-only surfaces", {
  fig <- figure(function() plot(1))
  expect_error(
    style(fig, bold = TRUE, .at = cells_body()),
    class = "tabular_error_input"
  )
  expect_error(
    style(fig, bold = TRUE, .at = cells_headers()),
    class = "tabular_error_input"
  )
  expect_error(
    style(fig, bold = TRUE, .at = cells_subgroup_labels()),
    class = "tabular_error_input"
  )
})

test_that("a figure title style() reaches the rendered output", {
  fig <- figure(function() plot(1), titles = "Styled title")
  plain <- emit(fig, withr::local_tempfile(fileext = ".html"))
  styled <- emit(
    style(fig, color = "#ff0000", .at = cells_title()),
    withr::local_tempfile(fileext = ".html")
  )
  plain_txt <- paste(readLines(plain, warn = FALSE), collapse = "")
  styled_txt <- paste(readLines(styled, warn = FALSE), collapse = "")
  expect_false(identical(plain_txt, styled_txt))
  expect_match(styled_txt, "ff0000")
})

test_that("body cells take justified text, no-wrap, line and row height", {
  spec <- tabular(data.frame(a = "one two", b = "x")) |>
    style(
      halign = "justify",
      wrap = FALSE,
      line_height = 1.5,
      row_height = 30,
      .at = cells_body(j = "a")
    )
  has <- function(ext, ...) {
    f <- withr::local_tempfile(fileext = ext)
    emit(spec, f)
    if (ext == ".docx") {
      d <- withr::local_tempdir()
      utils::unzip(f, "word/document.xml", exdir = d)
      f <- file.path(d, "word", "document.xml")
    }
    txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
    for (x in c(...)) {
      expect_match(txt, x, fixed = TRUE)
    }
  }
  has(".rtf", "\\qj", "\\clNoWrap", "\\sl360\\slmult1", "\\trrh600")
  has(
    ".docx",
    "<w:jc w:val=\"both\"/>",
    "<w:noWrap/>",
    "<w:spacing w:line=\"360\" w:lineRule=\"auto\"/>",
    "<w:trHeight w:val=\"600\" w:hRule=\"atLeast\"/>"
  )
  has(
    ".html",
    "text-align: justify;",
    "white-space: nowrap;",
    "line-height: 1.5;",
    "height: 30pt;"
  )
  has(".typ", "justify: true", "top-edge: 1.26em", "#v(26pt)")
  has(".tex", "halign=j", "\\mbox{", "\\linespread{1.5}", "ht=26pt")
})

test_that("line and row height and wrap reject values that make no sense", {
  spec <- tabular(data.frame(a = "x"))
  expect_error(style(spec, line_height = 0))
  expect_error(style(spec, row_height = -1))
  expect_error(style(spec, halign = "justified"))
})

test_that("rotate turns header labels and body cells in every format", {
  df <- data.frame(a = "A long value", b = "x")
  base <- tabular(df) |>
    cols(a = col_spec(label = "A long label"))
  spec <- base |>
    style(rotate = 90, .at = cells_headers(j = "a")) |>
    style(rotate = 270, .at = cells_body(j = "a"))
  has <- function(ext, ...) {
    f <- withr::local_tempfile(fileext = ext)
    emit(spec, f)
    if (ext == ".docx") {
      d <- withr::local_tempdir()
      utils::unzip(f, "word/document.xml", exdir = d)
      f <- file.path(d, "word", "document.xml")
    }
    txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
    for (x in c(...)) {
      expect_match(txt, x, fixed = TRUE)
    }
    txt
  }
  # Word grows no row for turned text: 12 letters of 6pt, and 4pt round them.
  has(".rtf", "\\cltxbtlr", "\\cltxtbrl", "\\trrh1520")
  has(
    ".docx",
    "<w:textDirection w:val=\"btLr\"/>",
    "<w:textDirection w:val=\"tbRl\"/>",
    "<w:trHeight w:val=\"1520\" w:hRule=\"atLeast\"/>"
  )
  has(".html", "writing-mode: vertical-rl", "transform: rotate(180deg)")
  has(".typ", "#rotate(-90deg, reflow: true)", "#rotate(90deg, reflow: true)")
  has(".tex", "\\rotatebox{90}", "\\rotatebox{270}")

  width <- function(x) as_grid(x)@metadata$cols$a@width
  expect_lt(width(spec), width(base) / 2)
  expect_error(style(base, rotate = 45), "0, 90 or 270")
})

test_that("upright cells keep to the edge of a row with a turned cell", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  skip_if(is.null(tabular:::.typst_bin()), "no typst binary")
  spec <- tabular(data.frame(a = "Blood pressure", b = "upright")) |>
    cols(
      a = col_spec(label = "Test"),
      b = col_spec(label = "A long label")
    ) |>
    style(rotate = 90, .at = cells_headers(j = "b")) |>
    style(rotate = 270, .at = cells_body(j = "a"))
  gap <- function(engine) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = engine)
    words <- pdftools::pdf_data(f)[[1L]]
    # The label sits at the bottom of its row, the value at the top of the next.
    words$y[words$text == "upright"] - words$y[words$text == "Test"]
  }
  expect_lt(gap("latex"), 25)
  expect_lt(gap("typst"), 25)
})

test_that("line height and no-wrap work with a font size and formatted lines", {
  tex <- function(spec) {
    f <- withr::local_tempfile(fileext = ".tex")
    emit(spec, f)
    paste(readLines(f), collapse = "\n")
  }
  spec <- tabular(data.frame(a = "one two\nthree four", b = "x"))
  # 8pt text on lines of 8 x 1.2 x 1.5 points.
  out <- tex(style(spec, font_size = 8, line_height = 1.5))
  expect_match(out, "\\fontsize{8}{14.4}\\selectfont\\strut", fixed = TRUE)
  # The spaces are tied and the line break stays.
  out <- tex(style(spec, wrap = FALSE))
  expect_match(out, "one~two\\mbox{}\\\\{}\\mbox{}three~four", fixed = TRUE)
})
