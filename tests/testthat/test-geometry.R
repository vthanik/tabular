# geometry.R — internal twips / inches / row-height helpers shared
# by engine_paginate (and the upcoming engine_decimal). Helpers are
# dot-prefixed and unexported; tests reach them via tabular:::.

test_that(".inches_to_twips converts 1in to 1440 twips", {
  expect_identical(tabular:::.inches_to_twips(1), 1440L)
  expect_identical(tabular:::.inches_to_twips(0.5), 720L)
  expect_identical(tabular:::.inches_to_twips(0), 0L)
})

test_that(".pt_to_twips converts 1pt to 20 twips", {
  expect_identical(tabular:::.pt_to_twips(1), 20L)
  expect_identical(tabular:::.pt_to_twips(9), 180L)
  expect_identical(tabular:::.pt_to_twips(72), 1440L)
})

test_that(".paper_dims_twips returns portrait letter by default", {
  d <- tabular:::.paper_dims_twips("letter", "portrait")
  expect_identical(unname(d[["width"]]), 12240L)
  expect_identical(unname(d[["height"]]), 15840L)
})

test_that(".paper_dims_twips swaps width and height for landscape", {
  p <- tabular:::.paper_dims_twips("letter", "portrait")
  l <- tabular:::.paper_dims_twips("letter", "landscape")
  expect_identical(unname(l[["width"]]), unname(p[["height"]]))
  expect_identical(unname(l[["height"]]), unname(p[["width"]]))
})

test_that(".paper_dims_twips supports a4 and legal", {
  expect_identical(
    unname(tabular:::.paper_dims_twips("a4", "portrait")[["width"]]),
    11906L
  )
  expect_identical(
    unname(tabular:::.paper_dims_twips("legal", "portrait")[["height"]]),
    20163L
  )
})

test_that(".paper_dims_twips aborts on unknown paper", {
  expect_error(
    tabular:::.paper_dims_twips("foo", "portrait"),
    class = "tabular_error_input"
  )
})

test_that(".row_height_twips scales with font size", {
  small <- tabular:::.row_height_twips(9)
  large <- tabular:::.row_height_twips(18)
  expect_gt(large, small)
})

test_that(".row_height_twips honours array_stretch", {
  one <- tabular:::.row_height_twips(9, array_stretch = 1.0)
  two <- tabular:::.row_height_twips(9, array_stretch = 2.0)
  expect_gt(two, one)
})

test_that(".margin_top_bottom_twips handles scalar margin", {
  m <- tabular:::.margin_top_bottom_twips(1)
  expect_equal(m[["top"]], 1440)
  expect_equal(m[["bottom"]], 1440)
})

test_that(".margin_top_bottom_twips handles length-4 margin", {
  m <- tabular:::.margin_top_bottom_twips(c(1, 0.5, 0.75, 0.5))
  expect_equal(m[["top"]], 1440)
  expect_equal(m[["bottom"]], 1080)
})

test_that(".margin_top_bottom_twips handles character cm + mm units", {
  m <- tabular:::.margin_top_bottom_twips(c("2.54cm", "1cm"))
  # 2.54cm == 1in == 1440 twips (both top and bottom use the
  # vertical value in length-2 shorthand).
  expect_equal(m[["top"]], 1440, tolerance = 0.5)
  expect_equal(m[["bottom"]], 1440, tolerance = 0.5)
})

test_that(".effective_preset returns the spec's preset when set", {
  spec <- tabular(data.frame(x = 1))
  preset <- preset_spec(font_size = 14)
  spec <- S7::set_props(spec, preset = preset)
  out <- tabular:::.effective_preset(spec)
  expect_true(is_preset_spec(out))
  expect_identical(out@font_size, 14)
})

test_that(".effective_preset returns defaults when no preset attached", {
  spec <- tabular(data.frame(x = 1))
  out <- tabular:::.effective_preset(spec)
  expect_true(is_preset_spec(out))
  expect_identical(out@font_size, 10)
  expect_identical(out@orientation, "landscape")
})

test_that("a body row is single-spaced and equally high in every paged format", {
  spec <- tabular(data.frame(term = c("Any event", "Headache"))) |>
    preset(font_size = 10)
  source <- function(ext) {
    file <- withr::local_tempfile(fileext = ext)
    emit(spec, file)
    paste(readLines(file, warn = FALSE), collapse = "\n")
  }
  # 11.33pt, what Word gives a line of Courier New: what page breaks count on.
  expect_identical(tabular:::.row_height_twips(10), 227L)
  # Word finds that height itself, and the PDF engines are told it.
  expect_no_match(source(".rtf"), "\\trrh", fixed = TRUE)
  expect_match(source(".tex"), "{\\tabularline}{1.1328bp}", fixed = TRUE)
  expect_match(source(".tex"), "rowsep=0bp", fixed = TRUE)
  expect_match(source(".typ"), "top-edge: 0.793em", fixed = TRUE)
  expect_match(source(".typ"), "top: 0pt, bottom: 0pt", fixed = TRUE)
})

# Word, RTF and PDF end their pages at the same row --------------------

written <- function(spec, ext, part = "word/document.xml") {
  file <- withr::local_tempfile(fileext = ext)
  emit(spec, file)
  if (ext == ".docx") {
    dir <- withr::local_tempdir()
    utils::unzip(file, part, exdir = dir)
    file <- file.path(dir, part)
  }
  paste(readLines(file, warn = FALSE), collapse = "\n")
}

long_table <- function(...) {
  tabular(
    data.frame(id = sprintf("P%03d", 1:70), a = "1"),
    titles = "T",
    footnotes = "A note."
  ) |>
    preset(...)
}

test_that("a PDF page holds as many rows as a Word page (#112)", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  rows <- function(bottom, ...) {
    f <- withr::local_tempfile(fileext = ".pdf")
    spec <- long_table(margins = c(1, 1, bottom / 72, 1), ...)
    suppressMessages(emit(spec, f, format = "typst"))
    words <- pdftools::pdf_data(f)[[1L]]$text
    sum(grepl("^P[0-9]{3}$", words))
  }
  # The bottom margins in pt between which Word for Mac lost a row.
  thick <- brdr(width = 3)
  expect_identical(c(rows(79.2), rows(79.7)), c(35L, 34L))
  header <- list(toprule = thick, midrule = thick)
  expect_identical(
    c(rows(74.2, rules = header), rows(74.7, rules = header)),
    c(35L, 34L)
  )
  between <- list(rowrule = thick)
  expect_identical(
    c(rows(77.5, rules = between), rows(78, rules = between)),
    c(28L, 27L)
  )
  # The rule below the header runs into the padding of the first row.
  padded <- function(bottom) {
    f <- withr::local_tempfile(fileext = ".pdf")
    spec <- long_table(
      margins = c(1, 1, bottom / 72, 1),
      rules = list(midrule = thick)
    )
    spec <- style(spec, padding = c(top = 2))
    suppressMessages(emit(spec, f, format = "typst"))
    sum(grepl("^P[0-9]{3}$", pdftools::pdf_data(f)[[1L]]$text))
  }
  expect_identical(c(padded(75.4), padded(75.9)), c(30L, 29L))
  note <- list(footnoterule = thick)
  expect_identical(
    c(rows(74.2, rules = note), rows(74.7, rules = note)),
    c(35L, 34L)
  )
})

test_that("a row is as high as its rule, its text and the most padding in it (#112)", {
  expect_identical(tabular:::.line_ratio("mono"), 1.1328)
  expect_identical(tabular:::.line_ratio("Arial"), 1.1499)
  # 1pt of the bottom padding belongs to the text of its own cell.
  pads <- list(c(top = 8, bottom = 4), c(top = 0, bottom = 0))
  expect_identical(
    tabular:::.even_padding(pads),
    list(c(top = 8, bottom = 4), c(top = 8, bottom = 3))
  )
  expect_identical(tabular:::.rule_pt(NULL), 0)
  expect_identical(tabular:::.rule_pt(list(style = "none", width = 2)), 0)
  expect_identical(tabular:::.rule_pt(list(style = "solid", width = 2)), 2)
  expect_identical(tabular:::.rule_pt(list(style = "double", width = 2)), 6)
})

test_that("Word adds the padding to a row height, so a file leaves it out (#112)", {
  high <- style(
    long_table(),
    row_height = 20,
    padding = c(top = 3, bottom = 4)
  )
  # 20 - 3 - 4, and the 1pt of the bottom padding in the paragraph.
  expect_match(
    written(high, ".docx"),
    "<w:trHeight w:val=\"280\"",
    fixed = TRUE
  )
  expect_match(written(high, ".rtf"), "\\trrh280", fixed = TRUE)
  low <- style(long_table(), row_height = 6, padding = 5)
  expect_no_match(written(low, ".docx"), "trHeight")
  expect_no_match(written(low, ".rtf"), "\\trrh", fixed = TRUE)
})

test_that("no row of an RTF file runs over two pages or squeezes its spaces (#112)", {
  rtf <- written(long_table(), ".rtf")
  rows <- regmatches(rtf, gregexpr("\\\\trowd[^\n]*", rtf))[[1L]]
  expect_gt(length(rows), 70L)
  expect_true(all(grepl("\\trkeep", rows, fixed = TRUE)))
  expect_match(rtf, "\\jexpand", fixed = TRUE)
})

test_that("the paragraph after a table is too low to start a page (#112)", {
  thin <- "</w:tbl><w:p><w:pPr><w:spacing w:line=\"20\" w:lineRule=\"exact\"/>"
  expect_match(written(long_table(), ".docx"), thin, fixed = TRUE)
  expect_match(
    written(long_table(), ".rtf"),
    "\\row\n\\pard\\plain\\sl-1\\slmult0\\fs2\\par",
    fixed = TRUE
  )
})

test_that("the page footer stands in the bottom margin in Word and RTF (#112)", {
  spec <- long_table(pagefoot = list(left = c("One", "Two")))
  # 1in, less two lines of 10pt.
  expect_match(written(spec, ".docx"), "w:footer=\"986\"", fixed = TRUE)
  expect_match(written(spec, ".rtf"), "\\footery986", fixed = TRUE)
  # Two lines of the page header stand in the top margin, not over the table.
  spec <- long_table(pagehead = list(left = c("One", "Two")))
  expect_match(written(spec, ".docx"), "w:header=\"880\"", fixed = TRUE)
})

test_that("the rule above the notes is no blank line in Word and RTF (#112)", {
  spec <- long_table(rules = list(footnoterule = brdr(width = 1)))
  docx <- written(spec, ".docx", "word/footer1.xml")
  expect_match(docx, "<w:spacing w:line=\"40\" w:lineRule=\"exact\"/>")
  expect_no_match(docx, "<w:p/>", fixed = TRUE)
  expect_match(written(spec, ".rtf"), "\\sl-40\\slmult0\\fs2", fixed = TRUE)
})

test_that("every kind of row makes room for the rule above it in Typst (#112)", {
  thick <- brdr(width = 3)
  d <- data.frame(g = rep(c("A", "B"), each = 2), x = 1:4, y = 5:8)
  spec <- tabular(d) |>
    row_groups(by = "g", display = "section", skip = "g") |>
    spanners(Upper = list(Lower = c("x", "y")))
  heights <- function(spec) {
    lines <- strsplit(written(spec, ".typ"), "\n")[[1L]]
    lines <- grep("^  .*(\\[|\\()", lines, value = TRUE)
    list(
      group = grep("weight: \"bold\")[B]", lines, fixed = TRUE, value = TRUE),
      row = grep("[7]", lines, fixed = TRUE, value = TRUE),
      blank = grep("#hide[X]", lines, fixed = TRUE, value = TRUE)
    )
  }
  ruled <- heights(preset(spec, rules = list(rowrule = thick)))
  for (kind in names(ruled)) {
    expect_length(ruled[[kind]], 1L)
    expect_match(ruled[[kind]], "top: 3pt", fixed = TRUE)
  }
  expect_no_match(heights(spec)$group, "top: 3pt", fixed = TRUE)

  # Only the upper one of two spanner rows is below the rule of the header.
  header <- strsplit(written(spec, ".typ"), "\n")[[1L]]
  upper <- grep("[Upper]", header, fixed = TRUE, value = TRUE)
  lower <- grep("[Lower]", header, fixed = TRUE, value = TRUE)
  expect_match(upper, "inset: (top: 3.5pt", fixed = TRUE)
  expect_match(lower, "inset: (top: 3pt", fixed = TRUE)

  # A cell without a padding of its own.
  expect_identical(
    tabular:::.typst_cell_inset(
      tabular:::style_node(),
      c(top = 2, bottom = 0),
      tabular:::preset_spec()
    ),
    "(top: 2pt)"
  )

  # The frame stands where the rule above the header was: only it counts.
  frame <- brdr(width = 5)
  framed <- written(
    style(tabular(d), part = "table", border = frame),
    ".typ"
  )
  expect_match(framed, "inset: (top: 8pt, bottom: 3.5pt)", fixed = TRUE)
})

test_that("a rule between rows is also at group headings and blank rows (#112)", {
  d <- data.frame(g = rep(c("A", "B"), each = 2), x = 1:4, y = 5:8)
  spec <- tabular(d) |>
    row_groups(by = "g", display = "section", skip = "g") |>
    preset(rules = list(rowrule = brdr(width = 3)))
  tops <- function(spec) {
    page <- as_grid(spec)@pages[[1L]]
    vapply(
      seq_len(nrow(page$cells_text)),
      \(i) {
        tabular:::.rule_pt(
          tabular:::.effective_border("top", page$cells_style[[i, 1L]])
        )
      },
      numeric(1L)
    )
  }
  # A, 1, 2, blank, B, 3, 4: all but the first, under the header.
  expect_identical(tops(spec), c(0, rep(3, 6)))
  # A group heading keeps the rule that the user gave it.
  own <- style(spec, part = "group", border_top = brdr(style = "none"))
  expect_identical(tops(own), c(0, 3, 3, 3, 0, 3, 3))

  count <- function(text, what) {
    lengths(regmatches(text, gregexpr(what, text)))
  }
  # Two cells in each row; Word has one in the blank row and in the heading.
  expect_equal(count(written(spec, ".docx"), "<w:top [^>]*w:sz=\"24\""), 10)
  expect_equal(
    count(written(spec, ".rtf"), "clbrdrt\\\\brdrs\\\\brdrw60"),
    12
  )
  html <- written(spec, ".html")
  expect_match(
    html,
    "tabular-blank-row\"><td colspan=\"2\" style=\"border-top"
  )
})
