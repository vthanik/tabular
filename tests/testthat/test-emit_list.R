# emit() on a list: several tables and figures in one file.

.portrait <- function(...) {
  tabular(cdisc_eff_resp, titles = "Table one", footnotes = "Note one") |>
    define_cols(c(row_type, groupid, group_label), visible = FALSE) |>
    preset(orientation = "portrait", ...)
}

.landscape <- function(...) {
  tabular(cdisc_eff_resp, titles = "Table two", footnotes = "Note two") |>
    define_cols(c(row_type, groupid, group_label), visible = FALSE) |>
    style(rows = 1, cols = placebo, color = "#C00000") |>
    preset(orientation = "landscape", ...)
}

.fig <- function(...) {
  figure(\() plot(1:3), titles = "Figure three", footnotes = "Note three") |>
    preset(orientation = "portrait", ...)
}

.emit_text <- function(x, ext) {
  dir <- withr::local_tempdir()
  file <- file.path(dir, paste0("out", ext))
  emit(x, file)
  text <- paste(readLines(file, warn = FALSE), collapse = "\n")
  # RTF skips a line end, so a section break may stand on its own line.
  gsub("\\sect\n", "\\sect", text, fixed = TRUE)
}

# Parts of a .docx as one string each.
.docx_parts <- function(x) {
  dir <- withr::local_tempdir()
  file <- file.path(dir, "out.docx")
  emit(x, file)
  utils::unzip(file, exdir = dir)
  xml <- list.files(dir, "[.](xml|rels)$", recursive = TRUE, all.files = TRUE)
  out <- lapply(file.path(dir, xml), \(f) {
    paste(readLines(f, warn = FALSE), collapse = "\n")
  })
  names(out) <- xml
  out$media <- list.files(file.path(dir, "word", "media"))
  out
}

.count <- function(pattern, text, ...) {
  lengths(regmatches(text, gregexpr(pattern, text, ...)))
}

# The text of each page of a PDF, and its width and height in points.
.pdf_pages <- function(file) {
  list(
    text = pdftools::pdf_text(file),
    size = pdftools::pdf_pagesize(file)[c("width", "height")]
  )
}

# ---- arguments -------------------------------------------------------------

test_that("emit() names the item of a list it cannot save", {
  f <- withr::local_tempfile(fileext = ".rtf")
  expect_error(emit(list(), f), class = "tabular_error_input")
  expect_error(
    emit(list(.portrait(), mtcars), f),
    class = "tabular_error_input"
  )
  expect_error(emit(mtcars, f), class = "tabular_error_input")
  expect_snapshot(error = TRUE, {
    emit(list(), "x.rtf")
    emit(list(.portrait(), mtcars), "x.rtf")
    emit(list(.portrait(), .fig()), "x.rtf", data_file = "x.csv")
    emit(list(.portrait(), .fig()), "x.rtf", manifest = TRUE)
  })
  expect_false(file.exists(f))
})

test_that("a list of one item gives the file of that item", {
  for (ext in c(".rtf", ".typ", ".tex", ".html", ".md")) {
    expect_identical(
      .emit_text(list(.landscape()), ext),
      .emit_text(.landscape(), ext),
      label = ext
    )
  }
})

# ---- RTF -------------------------------------------------------------------

test_that("RTF gives each item its own section, orientation and font", {
  rtf <- .emit_text(
    list(
      .portrait(font_family = "serif", font_size = 9),
      .landscape(font_family = "sans", font_size = 8),
      .fig()
    ),
    ".rtf"
  )
  expect_identical(.count("{\\rtf1", rtf, fixed = TRUE), 1L)
  expect_identical(.count("{\\fonttbl", rtf, fixed = TRUE), 1L)
  expect_identical(.count("\\sect\\sectd", rtf, fixed = TRUE), 2L)
  sections <- strsplit(rtf, "\\sectd", fixed = TRUE)[[1L]][-1L]
  expect_length(sections, 3L)
  expect_identical(
    grepl("\\lndscpsxn", sections, fixed = TRUE),
    c(FALSE, TRUE, FALSE)
  )
  expect_identical(
    vapply(sections, grepl, TRUE, pattern = "\\pict", fixed = TRUE) |>
      unname(),
    c(FALSE, FALSE, TRUE)
  )
  # \plain goes back to the first item's font, so the second one names its own.
  expect_match(rtf, "{\\f2\\fswiss", fixed = TRUE)
  expect_no_match(sections[[1L]], "\\f2", fixed = TRUE)
  expect_match(sections[[2L]], "\\plain\\intbl\\f2\\fs16", fixed = TRUE)
  expect_match(sections[[2L]], "\\cf1", fixed = TRUE)
  # Braces still balance.
  bare <- gsub("\\\\[{}]", "", rtf)
  expect_identical(.count("[{]", bare), .count("[}]", bare))
})

test_that("RTF finds the colours of every item in the shared table", {
  red <- .portrait() |> style(rows = 1, cols = placebo, color = "#C00000")
  blue <- .portrait() |> style(rows = 1, cols = placebo, color = "#0000C0")
  rtf <- .emit_text(list(red, blue), ".rtf")
  expect_match(
    rtf,
    "{\\colortbl;\\red192\\green0\\blue0;\\red0\\green0\\blue192;}",
    fixed = TRUE
  )
  second <- strsplit(rtf, "\\sect\\sectd", fixed = TRUE)[[1L]][[2L]]
  expect_match(second, "\\cf2", fixed = TRUE)
  expect_no_match(second, "\\cf1", fixed = TRUE)
})

test_that("RTF does not carry a page header into an item without one", {
  with_head <- .portrait(pagehead = list(left = "Protocol X"))
  rtf <- .emit_text(list(with_head, .landscape()), ".rtf")
  second <- strsplit(rtf, "\\sect\\sectd", fixed = TRUE)[[1L]][[2L]]
  expect_match(second, "{\\header", fixed = TRUE)
  expect_no_match(second, "Protocol X", fixed = TRUE)
})

# ---- DOCX ------------------------------------------------------------------

test_that("DOCX gives each item its own section and page parts", {
  p <- .docx_parts(list(
    .portrait(pagehead = list(right = "Page {page} of {npages}")),
    .landscape(font_family = "sans", font_size = 8),
    .fig(),
    figure(\() plot(4:9), titles = "Figure four")
  ))
  doc <- p[["word/document.xml"]]
  expect_identical(.count("<w:sectPr>", doc, fixed = TRUE), 4L)
  sect <- regmatches(doc, gregexpr("<w:sectPr>.*?</w:sectPr>", doc))[[1L]]
  expect_match(sect[[2L]], "w:orient=\"landscape\"", fixed = TRUE)
  expect_no_match(sect[[1L]], "w:orient", fixed = TRUE)
  # Word copies the header of the section before when a section names none.
  expect_true(all(grepl("<w:headerReference", sect, fixed = TRUE)))
  expect_length(p$media, 2L)

  expect_identical(.count("<w:body>", doc, fixed = TRUE), 1L)

  # Only the last section may stand on its own; Word wants the others inside
  # the paragraph that ends them.
  tree <- xml2::read_xml(doc)
  expect_length(xml2::xml_find_all(tree, "/w:document/w:body/w:sectPr"), 1L)
  expect_length(
    xml2::xml_find_all(tree, "/w:document/w:body/w:p/w:pPr/w:sectPr"),
    3L
  )

  # Every id the document uses is defined once, and every part is declared.
  rels <- p[["word/_rels/document.xml.rels"]]
  ids <- regmatches(rels, gregexpr("Id=\"rId[0-9]+\"", rels))[[1L]]
  expect_identical(anyDuplicated(ids), 0L)
  used <- regmatches(doc, gregexpr("r:(id|embed)=\"rId[0-9]+\"", doc))[[1L]]
  expect_in(sub("r:(id|embed)", "Id", used), ids)
  targets <- regmatches(rels, gregexpr("Target=\"[^\"]+\"", rels))[[1L]]
  targets <- sub("Target=\"(.*)\"", "\\1", targets)
  expect_in(
    targets,
    c(sub("^word/", "", names(p)), paste0("media/", p$media))
  )
  ct <- p[["[Content_Types].xml"]]
  bands <- grep("(header|footer)[0-9]+[.]xml$", names(p), value = TRUE)
  for (b in bands) {
    expect_match(ct, paste0("PartName=\"/", b, "\""), fixed = TRUE)
  }
  drawing <- regmatches(doc, gregexpr("<wp:docPr id=\"[0-9]+\"", doc))[[1L]]
  expect_identical(anyDuplicated(drawing), 0L)
  # An item with another font has paragraph styles of its own.
  expect_match(p[["word/styles.xml"]], "w:styleId=\"Tabular2\"", fixed = TRUE)
  expect_match(doc, "<w:pStyle w:val=\"TabularTitle2\"/>", fixed = TRUE)
  for (part in setdiff(names(p), "media")) {
    expect_no_error(xml2::read_xml(p[[part]]))
  }
})

# ---- HTML and Markdown -----------------------------------------------------

test_that("HTML stacks the items, each under its own styles", {
  skip_if_not_installed("xml2")
  html <- .emit_text(
    list(
      .portrait(pagehead = list(right = "Page {page} of {npages}")),
      .portrait(pagehead = list(right = "Page {page} of {npages}")),
      .fig()
    ),
    ".html"
  )
  doc <- xml2::read_html(html)
  items <- xml2::xml_find_all(doc, "/html/body/section")
  expect_length(items, 3L)
  ids <- xml2::xml_attr(items, "id")
  expect_identical(anyDuplicated(ids), 0L)
  for (id in ids) {
    expect_match(html, paste0("#", id, " .tabular-table"), fixed = TRUE)
  }
  # In print each item has its own running header, on a page of its name.
  for (id in ids[1:2]) {
    expect_match(html, paste0("@page ", id, " {"), fixed = TRUE)
    expect_match(html, paste0("page: ", id, ";"), fixed = TRUE)
  }
  expect_match(html, "Page 1 of 3", fixed = TRUE)
  expect_match(html, "Page 2 of 3", fixed = TRUE)
  expect_identical(.count("<!DOCTYPE", html, fixed = TRUE), 1L)
  at <- vapply(
    c("Table one", "Figure three"),
    \(x) regexpr(paste0("<p[^>]*>", x), html)[[1L]],
    1L
  )
  expect_false(is.unsorted(at))
})

test_that("Markdown stacks the items and numbers the image files", {
  dir <- withr::local_tempdir()
  f <- file.path(dir, "out.md")
  suppressMessages(emit(list(.fig(), .portrait(), .fig()), f))
  md <- paste(readLines(f), collapse = "\n")
  expect_setequal(
    list.files(dir),
    c("out.md", "out-fig1.png", "out-fig2.png")
  )
  at <- c(
    regexpr("out-fig1.png", md, fixed = TRUE),
    regexpr("Table one", md, fixed = TRUE),
    regexpr("out-fig2.png", md, fixed = TRUE)
  )
  expect_true(all(at > 0L))
  expect_false(is.unsorted(at))
})

# ---- PDF -------------------------------------------------------------------

.expect_mixed_pdf <- function(format) {
  f <- withr::local_tempfile(fileext = ".pdf")
  band <- list(right = "Page {page} of {npages}")
  suppressMessages(emit(
    list(
      .portrait(pagehead = band, font_size = 10),
      .landscape(pagehead = band, font_family = "sans", font_size = 8),
      .fig()
    ),
    f,
    format = format
  ))
  p <- .pdf_pages(f)
  expect_length(p$text, 3L)
  expect_identical(p$size$width > p$size$height, c(FALSE, TRUE, FALSE))
  expect_match(p$text[[1L]], "Page 1 of 3", fixed = TRUE)
  expect_match(p$text[[2L]], "Page 2 of 3", fixed = TRUE)
  expect_no_match(p$text[[3L]], "Page 3", fixed = TRUE)
  # The header ends at the right margin of its own page, 1in from the edge.
  for (i in 1:2) {
    words <- pdftools::pdf_data(f)[[i]]
    first_line <- words[words$y == min(words$y), ]
    right <- max(first_line$x + first_line$width)
    expect_equal(right, p$size$width[[i]] - 72, tolerance = 0.01)
  }
  expect_match(p$text[[1L]], "Table one", fixed = TRUE)
  expect_match(p$text[[2L]], "Table two", fixed = TRUE)
  expect_match(p$text[[3L]], "Figure three", fixed = TRUE)
  expect_match(p$text[[3L]], "Note three", fixed = TRUE)
}

test_that("a Typst PDF mixes orientations and numbers pages throughout", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "typst is not available")
  .expect_mixed_pdf("typst")
})

test_that("a LaTeX PDF mixes orientations and numbers pages throughout", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not_installed("tinytex")
  skip_if_not(nzchar(Sys.which("xelatex")), "xelatex is not available")
  .expect_mixed_pdf("latex")
})

test_that("LaTeX changes to the font, size and margins of each item", {
  tex <- .emit_text(
    list(
      .portrait(font_family = "serif", font_size = 10),
      .landscape(font_family = "sans", font_size = 8, margins = 2)
    ),
    ".tex"
  )
  expect_identical(.count("\\begin{document}", tex, fixed = TRUE), 1L)
  second <- strsplit(tex, "\\newgeometry", fixed = TRUE)[[1L]][[2L]]
  expect_match(second, "margin=2in", fixed = TRUE)
  expect_match(second, "\\setmainfont{Arial}", fixed = TRUE)
  expect_match(second, "\\fontsize{8bp}", fixed = TRUE)
})
