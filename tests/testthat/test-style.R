# style() — unified styling verb. Each call appends one `style_layer`
# to `spec@styles@layers`. Tests cover the verb's argument-shape
# contract; engine-level layer application is tested in
# test-engine_style.R / test-style-layers.R.

# ---- happy path -----------------------------------------------------

test_that("style() stores one style_layer per call", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE)
  expect_true(is_style_spec(spec@styles))
  expect_length(spec@styles@layers, 1L)
  expect_true(is_style_layer(spec@styles@layers[[1]]))
})

test_that("style() without a part styles the body", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE)
  loc <- spec@styles@layers[[1]]@location
  expect_identical(loc$surface, "body")
})

test_that("style() builds a style_node from variadic attrs", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE, color = "red", font_size = 8)
  node <- spec@styles@layers[[1]]@style
  expect_true(is_style_node(node))
  expect_identical(node@bold, TRUE)
  expect_identical(node@color, "#FF0000")
  expect_identical(node@font_size, 8)
})

# ---- multiple calls accumulate --------------------------------------

test_that("style() called twice accumulates layers", {
  spec <- tabular(cdisc_saf_demo) |>
    style(bold = TRUE) |>
    style(italic = TRUE)
  expect_length(spec@styles@layers, 2L)
})

# ---- argument-shape errors -----------------------------------------

test_that("style() errors when no attributes supplied", {
  expect_error(
    tabular(cdisc_saf_demo) |> style(),
    class = "tabular_error_input"
  )
})

test_that("style() rejects a property it does not know", {
  spec <- tabular(cdisc_saf_demo)
  expect_error(style(spec, colour = "red"), "unused argument")
  # A property of another part is named, with what the part does take.
  expect_snapshot(error = TRUE, style(spec, part = "title", rotate = 90))
  expect_snapshot(error = TRUE, style(spec, part = "table", bold = TRUE))
  expect_snapshot(error = TRUE, style(spec, part = "heading", bold = TRUE))
})

test_that("style() resolves rows and columns when it is called", {
  spec <- tabular(data.frame(a = c("x", "y", "z"), b = 1:3))
  at <- function(...) {
    style(spec, ..., bold = TRUE)@styles@layers[[1L]]@location
  }
  expect_identical(at(rows = b > 1)$i, 2:3)
  expect_identical(at(rows = c(TRUE, FALSE, NA))$i, 1L)
  expect_identical(at(rows = c(3, 1, 3))$i, c(3L, 1L))
  # A condition that matches nothing is fine.
  expect_identical(at(rows = b > 9)$i, integer())
  expect_identical(at(cols = -a)$j, "b")
  pick <- "a"
  expect_identical(at(cols = pick)$j, "a")
  expect_identical(at()[c("i", "j")], list(i = NULL, j = NULL))
})

test_that("style() rejects rows and columns that do not exist", {
  spec <- tabular(data.frame(a = c("x", "y"), b = 1:2), titles = "T")
  bad <- function(...) {
    expect_error(style(spec, ..., bold = TRUE), class = "tabular_error_input")
  }
  bad(rows = 3)
  bad(rows = 0)
  bad(rows = 1.5)
  bad(rows = NA_real_)
  bad(rows = c(TRUE, FALSE, TRUE))
  bad(rows = "x")
  bad(rows = nope == 1)
  bad(cols = nope)
  bad(part = "title", rows = 2)
  bad(part = "title", cols = a)
  bad(part = "header", rows = 0)
  bad(part = "spanner", rotate = 90)
  # Spanners have a part of their own.
  bad(part = "header", rows = 2)
  bad(part = "header", rows = "Active")
  expect_snapshot(
    error = TRUE,
    style(spec, part = "header", rows = "Active", bold = TRUE)
  )
  bad(part = "pagehead", rows = 1)
  bad(part = "pagehead", cols = middle)
  bad(part = "table", rows = 1)
  expect_snapshot(error = TRUE, style(spec, rows = nope == 1, bold = TRUE))
})

test_that("style() checks each value", {
  spec <- tabular(data.frame(a = "x"))
  bad <- function(...) {
    expect_error(style(spec, ...), class = "tabular_error_input")
  }
  bad(bold = NA)
  bad(italic = "yes")
  bad(color = c("red", "blue"))
  bad(color = "no such colour")
  bad(font_size = 0)
  bad(font_family = "")
  bad(valign = "centre")
  bad(padding = -1)
  bad(padding = c(up = 1))
  bad(border = "solid")
  bad(rotate = 45)
  bad(part = "title", blank_above = 1.5)
})

test_that("FALSE takes a property off again and unset leaves it alone", {
  spec <- tabular(data.frame(a = c("x", "y"))) |>
    style(bold = TRUE, color = "red") |>
    style(rows = 2, bold = FALSE)
  cells <- as_grid(spec)@pages[[1L]]$cells_style
  expect_identical(cells[[2L, 1L]]@bold, FALSE)
  expect_identical(cells[[2L, 1L]]@color, "#FF0000")
})

test_that("part = \"header\" is the whole header, or its column labels", {
  spec <- tabular(data.frame(a = "1", b = "2", c = "3")) |>
    spanners("Top" = list("Mid" = c("a", "b"), "Else" = "c")) |>
    define_cols(label = c(a = "A", b = "B", c = "C"))
  bold <- function(...) {
    grid <- as_grid(style(spec, part = "header", ..., italic = TRUE))
    node <- grid@metadata$chrome_style$header
    on <- vapply(as.list(node), \(x) isTRUE(x@italic), NA)
    which(rowSums(matrix(on, nrow(node))) > 0)
  }
  n <- 3L
  expect_identical(bold(rows = 1), n)
  expect_identical(bold(), seq_len(n))
})

test_that("half of a spanner is not styled, and says so", {
  spec <- tabular(data.frame(a = "1", b = "2", c = "3")) |>
    spanners("Span" = c("a", "b"))
  part <- style(spec, cols = a, part = "spanner", bold = TRUE)
  expect_error(as_grid(part), "Span", class = "tabular_error_input")
  # Another spanner is reached, so it is a warning.
  some <- spanners(spec, "Span" = c("a", "b"), "Whole" = "c") |>
    style(cols = c(a, c), part = "spanner", bold = TRUE)
  seen <- capture_warnings(as_grid(some))
  expect_length(seen, 1L)
  expect_match(seen, "Span")
  # In the whole header, half a spanner is left out without a word.
  expect_no_warning(as_grid(style(
    spec,
    cols = a,
    part = "header",
    bold = TRUE
  )))
})

test_that("a title or note line can be styled on its own", {
  spec <- tabular(
    data.frame(a = "1"),
    titles = c("One", "Two"),
    footnotes = c("n1", "n2")
  ) |>
    style(rows = 2, part = "title", color = "#AA0000") |>
    style(rows = 1, part = "footnote", color = "#00AA00")
  for (ext in c(".html", ".rtf", ".tex", ".typ", ".docx")) {
    f <- withr::local_tempfile(fileext = ext)
    emit(spec, f)
    con <- if (ext == ".docx") unz(f, "word/document.xml") else f
    txt <- paste(readLines(con, warn = FALSE), collapse = " ")
    # The colour stands between the plain line and the styled one.
    red <- if (ext == ".rtf") "\\\\cf[1-9]" else "(?i)AA0000"
    between <- sub(".*?One(.*?)Two.*", "\\1", txt, perl = TRUE)
    expect_match(between, red, perl = TRUE, info = ext)
  }
  expect_error(
    as_grid(style(spec, rows = 3, part = "footnote", bold = TRUE)),
    class = "tabular_error_input"
  )
  # A line has no border or blank rows of its own.
  expect_error(
    style(spec, rows = 1, part = "title", blank_above = 1),
    class = "tabular_error_input"
  )
})

test_that("style() rejects a first argument that is no table argument", {
  expect_error(
    style(data.frame(x = 1), bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("style() takes the text and columns of the old call as an error", {
  expect_error(style(tabular(cdisc_saf_demo), bold = TRUE, .at = 1), "unused")
})

test_that("style() rejects unnamed attribute args", {
  expect_error(
    tabular(cdisc_saf_demo) |>
      style(TRUE),
    class = "tabular_error_input"
  )
})

# ---- snapshot for error message coherence ---------------------------

test_that("style() error snapshots", {
  expect_snapshot(
    error = TRUE,
    tabular(cdisc_saf_demo) |> style()
  )
})

test_that("a whole-number double blank_above is coerced to integer", {
  spec <- tabular(cdisc_saf_demo, titles = "T") |>
    style(part = "title", blank_above = 2)
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@blank_above, 2L)
})

test_that("a scalar padding broadcasts to all four per-side fields", {
  spec <- tabular(cdisc_saf_demo) |>
    style(padding = 3)
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@padding_top, 3)
  expect_identical(node@padding_right, 3)
  expect_identical(node@padding_bottom, 3)
  expect_identical(node@padding_left, 3)
})

test_that("a named padding vector sets only the listed per-side fields", {
  spec <- tabular(cdisc_saf_demo) |>
    style(padding = c(top = 1, left = 2))
  node <- spec@styles@layers[[1L]]@style
  expect_identical(node@padding_top, 1)
  expect_identical(node@padding_left, 2)
  expect_true(is.na(node@padding_right))
  expect_true(is.na(node@padding_bottom))
})

test_that("style() rejects the legacy nested-list padding form (#knob-shape)", {
  expect_error(
    tabular(cdisc_saf_demo) |>
      style(padding = list(top = 5, bottom = 3)),
    class = "tabular_error_input"
  )
})

# ---------------------------------------------------------------------
# style() on a figure: chrome surfaces only (Part 7)
# ---------------------------------------------------------------------

test_that("style() accepts a figure at its chrome surfaces", {
  fig <- figure(function() plot(1), titles = "T", footnotes = "fn")
  expect_no_error(style(fig, part = "title", font_size = 12))
  expect_no_error(style(fig, part = "footnote", color = "red"))
  expect_no_error(style(fig, part = "pagehead", bold = TRUE))
  expect_no_error(style(fig, part = "pagefoot", italic = TRUE))
  styled <- style(fig, part = "title", font_size = 12)
  expect_true(is_figure_spec(styled))
  expect_true(is_style_spec(styled@styles))
})

test_that("style() rejects a figure at table-only surfaces", {
  fig <- figure(function() plot(1))
  expect_error(
    style(fig, bold = TRUE),
    class = "tabular_error_input"
  )
  expect_error(
    style(fig, part = "header", bold = TRUE),
    class = "tabular_error_input"
  )
  expect_error(
    style(fig, part = "subgroup", bold = TRUE),
    class = "tabular_error_input"
  )
})

test_that("a figure title style() reaches the rendered output", {
  fig <- figure(function() plot(1), titles = "Styled title")
  plain <- emit(fig, withr::local_tempfile(fileext = ".html"))
  styled <- emit(
    style(fig, part = "title", color = "#ff0000"),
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
      cols = a,
      align = "justify",
      wrap = FALSE,
      line_height = 1.5,
      row_height = 30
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
  has(".typ", "justify: true", "top-edge: 1.18944em", "#v(30pt)")
  has(".tex", "halign=j", "\\mbox{", "\\linespread{1.5}", "ht=30bp")
})

test_that("line and row height and wrap reject values that make no sense", {
  spec <- tabular(data.frame(a = "x"))
  expect_error(style(spec, line_height = 0))
  expect_error(style(spec, row_height = -1))
  expect_error(style(spec, align = "justified"))
})

test_that("rotate turns header labels and body cells in every format", {
  df <- data.frame(a = "A long value", b = "x")
  base <- tabular(df) |>
    define_cols(a, label = "A long label")
  spec <- base |>
    style(cols = a, part = "header", rotate = 90) |>
    style(cols = a, rotate = 270)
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
    define_cols(label = c(a = "Test", b = "A long label")) |>
    style(cols = b, part = "header", rotate = 90) |>
    style(cols = a, rotate = 270)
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
  expect_match(
    out,
    "\\fontsize{8bp}{12\\tabularline}\\selectfont\\strut",
    fixed = TRUE
  )
  # The spaces are tied and the line break stays.
  out <- tex(style(spec, wrap = FALSE))
  expect_match(out, "one~two\\mbox{}\\\\{}\\mbox{}three~four", fixed = TRUE)
})

test_that("a spanner takes a vertical alignment in every format", {
  text <- function(spec, ext) {
    f <- withr::local_tempfile(fileext = paste0(".", ext))
    emit(spec, f)
    if (ext == "docx") {
      f <- unz(f, "word/document.xml")
      withr::defer(close(f))
    }
    paste(readLines(f, warn = FALSE), collapse = "\n")
  }
  # The labels under the spanner are at the top, so "middle" is the spanner's.
  spec <- tabular(data.frame(a = "1", b = "2")) |>
    spanners("Span" = c("a", "b")) |>
    style(part = "header", rows = 1, valign = "top")
  middle <- style(spec, part = "spanner", valign = "middle")
  expect_match(text(middle, "rtf"), "\\clvertalc", fixed = TRUE)
  expect_match(text(middle, "docx"), "<w:vAlign w:val=\"center\"/>")
  expect_match(text(middle, "html"), "tabular-band[^\"]* valign-middle\"")
  # Without a setting it sits at the bottom, as the labels do.
  expect_match(text(spec, "rtf"), "\\clvertalb", fixed = TRUE)
  expect_match(text(spec, "docx"), "<w:vAlign w:val=\"bottom\"/>")
})

test_that("the note block takes a border above and below in every format", {
  text <- function(spec, ext) {
    f <- withr::local_tempfile(fileext = paste0(".", ext))
    emit(spec, f)
    if (ext == "docx") {
      d <- withr::local_tempdir()
      utils::unzip(f, exdir = d)
      f <- list.files(
        d,
        "^(document|footer1)\\.xml$",
        recursive = TRUE,
        full.names = TRUE
      )
    }
    paste(unlist(lapply(f, readLines, warn = FALSE)), collapse = "\n")
  }
  count <- function(x, what) lengths(regmatches(x, gregexpr(what, x)))
  spec <- tabular(data.frame(a = "1"), footnotes = c("One", "Two"))
  line <- brdr("thick", color = "#AA0000")
  above <- style(spec, part = "footnote", border_top = line)
  below <- style(spec, part = "footnote", border_bottom = line)
  drawn <- c(
    rtf = "\\\\clbrdrt\\\\brdrs\\\\brdrw30",
    docx = "<w:top [^>]*AA0000",
    tex = "\\\\rule\\{\\\\linewidth\\}",
    typ = "#line\\(length: 100%"
  )
  for (ext in names(drawn)) {
    for (s in list(above, below)) {
      expect_identical(count(text(s, ext), drawn[[ext]]), 1L, info = ext)
    }
    # Above the first note, and below the last one.
    out <- text(below, ext)
    expect_gt(regexpr(drawn[[ext]], out), regexpr("Two", out))
    out <- text(above, ext)
    expect_lt(regexpr(drawn[[ext]], out), regexpr("One", out))
  }
  notes <- function(spec) {
    grep(
      "<p class=\"tabular-footnote",
      strsplit(text(spec, "html"), "\n")[[1L]],
      value = TRUE
    )
  }
  expect_identical(grepl("border-top", notes(above)), c(TRUE, FALSE))
  expect_identical(grepl("border-bottom", notes(below)), c(FALSE, TRUE))
})

test_that("rules around the notes are visible in a PDF, double ones too", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  skip_if(is.null(tabular:::.typst_bin()), "no typst binary")
  spec <- tabular(data.frame(a = "1"), footnotes = "A note") |>
    style(
      part = "footnote",
      border_top = brdr("thick", color = "#FF0000"),
      border_bottom = brdr("thick", "double", "#0000FF")
    )
  for (engine in c("latex", "typst")) {
    f <- withr::local_tempfile(fileext = ".pdf")
    suppressMessages(emit(spec, f, format = engine))
    px <- pdftools::pdf_render_page(f, dpi = 144, numeric = TRUE)
    rows <- function(r, g, b) {
      which(rowSums(px[,, 1] == r & px[,, 2] == g & px[,, 3] == b) > 20)
    }
    expect_gt(length(rows(1, 0, 0)), 0)
    # Two lines: the blue rows of the page have a gap between them.
    expect_true(any(diff(rows(0, 0, 1)) > 1), info = engine)
  }
})

test_that("style() takes several parts in one call (#74)", {
  spec <- tabular(
    data.frame(a = "1", b = "2"),
    titles = "Title",
    footnotes = "Note"
  )
  layers <- function(x) x@styles@layers
  expect_identical(
    layers(style(spec, part = c("title", "footnote"), color = "navy")),
    layers(
      spec |>
        style(part = "title", color = "navy") |>
        style(part = "footnote", color = "navy")
    )
  )
  # `cols` goes to each part: a column shaded with its header.
  expect_identical(
    layers(style(spec, part = c("header", "body"), cols = b, bold = TRUE)),
    layers(
      spec |>
        style(part = "header", cols = b, bold = TRUE) |>
        style(part = "body", cols = b, bold = TRUE)
    )
  )
  # A part named twice counts once.
  expect_length(
    layers(style(spec, part = c("title", "title"), bold = TRUE)),
    1L
  )
  bad <- function(...) {
    expect_error(style(spec, ...), class = "tabular_error_input")
  }
  bad(part = c("title", "heading"), bold = TRUE)
  bad(part = character(), bold = TRUE)
  bad(part = c("title", NA), bold = TRUE)
  # Every part must take the property and the columns.
  bad(part = c("body", "title"), rotate = 90)
  bad(part = c("body", "title"), cols = a, bold = TRUE)
  expect_snapshot(
    error = TRUE,
    style(spec, part = c("body", "title"), rows = 1, bold = TRUE)
  )
  fig <- figure(\() plot(1), titles = "Title", footnotes = "Note")
  expect_length(
    layers(style(fig, part = c("title", "footnote"), bold = TRUE)),
    2L
  )
  expect_error(
    style(fig, part = c("title", "body"), bold = TRUE),
    "body",
    class = "tabular_error_input"
  )
})

# ---- cells = ------------------------------------------------------------

test_that("style(cells =) gives the file of one call per column (#90)", {
  d <- data.frame(
    country = c("A", "B", "C"),
    y1 = c(1, -2, 3),
    y2 = c(4, NA, 6),
    y3 = c(NA, 8, -9)
  )
  short <- tabular(d) |>
    style(cells = is.na, cols = c(y2, y3), background = "#D3D3D3") |>
    style(cells = \(x) x < 0, cols = y1:y3, color = "red")
  long <- tabular(d) |>
    style(rows = is.na(y2), cols = y2, background = "#D3D3D3") |>
    style(rows = is.na(y3), cols = y3, background = "#D3D3D3") |>
    style(rows = y1 < 0, cols = y1, color = "red") |>
    style(rows = y3 < 0, cols = y3, color = "red")
  for (ext in c(".rtf", ".html", ".tex", ".typ", ".md")) {
    a <- withr::local_tempfile(fileext = ext)
    b <- withr::local_tempfile(fileext = ext)
    emit(short, a)
    emit(long, b)
    expect_identical(readLines(a), readLines(b), label = ext)
  }
  plain <- withr::local_tempfile(fileext = ".rtf")
  emit(tabular(d), plain)
  emit(short, a <- withr::local_tempfile(fileext = ".rtf"))
  expect_false(identical(readLines(a), readLines(plain)))
})

test_that("style(cells =) works with rows, sorting and every column (#90)", {
  d <- data.frame(k = c("b", "a", "t"), n = c(-1, 5, -3), m = c(2, NA, -4))
  at <- function(spec) {
    lapply(spec@styles@layers, \(l) list(l@location$i, l@location$j))
  }
  spec <- style(
    tabular(d),
    cells = \(x) x < 0,
    cols = c(n, m),
    rows = k != "t",
    bold = TRUE
  )
  expect_identical(at(spec), list(list(1L, "n")))
  # Without `cols` the function sees every column.
  expect_identical(
    at(style(tabular(d), cells = is.na, bold = TRUE)),
    list(list(2L, "m"))
  )
  # Row numbers of the data follow their rows.
  sorted <- as_grid(style(
    sort_rows(tabular(d), "k"),
    cells = \(x) x == 5,
    cols = n,
    bold = TRUE
  ))
  expect_true(sorted@pages[[1L]]$cells_style[[1L, "n"]]@bold)
  # No match is no style and no warning.
  expect_no_warning(
    none <- style(tabular(d), cells = \(x) x > 99, cols = n, bold = TRUE)
  )
  expect_length(none@styles@layers, 0L)
  # One TRUE stands for all rows, as in `rows`.
  expect_identical(
    at(style(tabular(d), cells = \(x) TRUE, cols = n, bold = TRUE)),
    list(list(1:3, "n"))
  )
})

test_that("style(cells =) says what is wrong (#90)", {
  spec <- tabular(data.frame(a = 1:2, b = c("x", "y")))
  bad <- function(...) {
    expect_error(style(spec, ...), class = "tabular_error_input")
  }
  bad(cells = a > 1, bold = TRUE)
  bad(cells = c(TRUE, FALSE), bold = TRUE)
  bad(cells = \(x) "a", bold = TRUE)
  bad(cells = \(x) c(TRUE, TRUE, TRUE), bold = TRUE)
  bad(cells = \(x) stop("no"), bold = TRUE)
  bad(cells = is.na, part = "header", bold = TRUE)
  bad(cells = is.na, part = c("body", "header"), bold = TRUE)
  expect_snapshot(error = TRUE, {
    style(spec, cells = c(TRUE, FALSE), bold = TRUE)
    style(spec, cells = \(x) nchar(x), cols = b, bold = TRUE)
    style(spec, cells = \(x) stop("no"), cols = b, bold = TRUE)
    style(spec, cells = is.na, part = "header", bold = TRUE)
  })
})
