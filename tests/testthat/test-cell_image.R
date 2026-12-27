# Images inside table cells.

.png_bytes <- function(hex) {
  at <- seq(1L, nchar(hex), 2L)
  as.raw(strtoi(substring(hex, at, at + 1L), 16L))
}

# Two PNG files of 4 by 2 pixels, one red and one blue.
.red <- .png_bytes(paste0(
  "89504e470d0a1a0a0000000d4948445200000004000000020802000000f0caea34",
  "0000001049444154789c6338c0c000470cc81c00541a0601a7a6e13a",
  "0000000049454e44ae426082"
))
.blue <- .png_bytes(paste0(
  "89504e470d0a1a0a0000000d4948445200000004000000020802000000f0caea34",
  "0000000f49444154789c636060388084903800481a0601501d56bb",
  "0000000049454e44ae426082"
))

# The red image twice, the blue one once, with and without words.
.with_images <- function() {
  new_tabular(
    rbind(
      list(
        "Up",
        list(list(image = .red, height = 0.2, alt = "a <b> \"dot\""))
      ),
      list(
        "Down",
        list(list(image = .blue, width = 1), list(text = " fell"))
      ),
      list("Same", list(list(image = .red, height = 0.5)))
    ),
    header = rbind(c("Arm", "Trend"))
  )
}

.save_in <- function(x, ext, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  suppressMessages(suppressWarnings(emit(
    x,
    file.path(dir, paste0("t", ext))
  )))
  dir
}

.read_all <- function(dir, file) {
  paste(readLines(file.path(dir, file), warn = FALSE), collapse = "\n")
}

.n <- function(pattern, text) {
  lengths(regmatches(text, gregexpr(pattern, text)))
}

test_that("one given side keeps the shape of the image", {
  run <- tabular:::.image_run(.red, height = 0.2)
  expect_equal(c(run$width, run$height), c(0.4, 0.2))
  run <- tabular:::.image_run(.red, width = 1)
  expect_equal(c(run$width, run$height), c(1, 0.5))
  run <- tabular:::.image_run(.red)
  expect_equal(c(run$width, run$height), c(4, 2) / 96)
  run <- tabular:::.image_run(.red, 3, 3)
  expect_equal(c(run$width, run$height), c(3, 3))
})

test_that("an image is known by its bytes, not its file name", {
  file <- withr::local_tempfile(fileext = ".jpg")
  writeBin(.red, file)
  expect_identical(tabular:::.image_run(file)$ext, "png")
  jpeg <- as.raw(c(0xFF, 0xD8, 0xFF, 0xE0))
  expect_identical(tabular:::.image_ext(jpeg), "jpeg")
})

test_that("a file that is no image, or a size of 0, is an error", {
  file <- withr::local_tempfile(fileext = ".png")
  writeLines("<svg/>", file)
  expect_error(tabular:::.image_run(file), class = "tabular_error_input")
  expect_error(tabular:::.image_run(raw()), class = "tabular_error_input")
  expect_error(
    tabular:::.image_run(.red, width = 0),
    class = "tabular_error_input"
  )
  expect_error(
    tabular:::.image_run(.red, height = NA_real_),
    class = "tabular_error_input"
  )
})

test_that("the column is as wide as its widest image", {
  widths <- vapply(
    as_grid(.with_images())@metadata$cols,
    \(col) as.numeric(col@width),
    0
  )
  expect_gt(widths[[2L]], 1)
  expect_lt(widths[[1L]], 1)
})

test_that("DOCX holds each image once and points every cell at it", {
  dir <- .save_in(.with_images(), ".docx")
  utils::unzip(file.path(dir, "t.docx"), exdir = dir)
  expect_length(list.files(file.path(dir, "word", "media")), 2L)
  doc <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  ids <- xml2::xml_text(xml2::xml_find_all(doc, "//a:blip/@r:embed"))
  expect_identical(ids[[1L]], ids[[3L]])
  expect_false(ids[[1L]] == ids[[2L]])
  rels <- xml2::read_xml(file.path(dir, "word/_rels/document.xml.rels"))
  known <- xml2::xml_attr(xml2::xml_children(rels), "Id")
  expect_true(all(ids %in% known))
  # Word calls a file with an undeclared image type damaged.
  types <- xml2::read_xml(file.path(dir, "[Content_Types].xml"))
  expect_true(
    "png" %in% xml2::xml_attr(xml2::xml_children(types), "Extension")
  )
  alt <- xml2::xml_attr(
    xml2::xml_find_all(doc, "//wp:docPr"),
    "descr"
  )
  expect_identical(alt[[1L]], "a <b> \"dot\"")
  # 914400 units to the inch.
  cx <- xml2::xml_attr(xml2::xml_find_all(doc, "//wp:extent"), "cx")
  expect_equal(as.numeric(cx), c(0.4, 1, 1) * 914400)
})

test_that("RTF holds the bytes of each image at its size", {
  rtf <- .read_all(.save_in(.with_images(), ".rtf"), "t.rtf")
  expect_identical(.n("\\\\pngblip", rtf), 3L)
  goal <- regmatches(rtf, gregexpr("\\\\picwgoal[0-9]+", rtf))[[1L]]
  expect_identical(goal, paste0("\\picwgoal", c(576, 1440, 1440)))
})

test_that("HTML holds the images and escapes the description", {
  html <- .read_all(.save_in(.with_images(), ".html"), "t.html")
  expect_identical(.n("src=\"data:image/png;base64,", html), 3L)
  expect_match(html, "alt=\"a &lt;b&gt; &quot;dot&quot;\"", fixed = TRUE)
})

test_that("text formats put each image beside the file once", {
  for (ext in c(".tex", ".typ", ".md")) {
    dir <- .save_in(.with_images(), ext)
    images <- list.files(dir, "[.]png$")
    expect_length(images, 2L)
    text <- .read_all(dir, paste0("t", ext))
    for (one in images) {
      expect_match(text, one, fixed = TRUE)
    }
  }
})

test_that("a PDF shows the images and leaves no files behind", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  for (engine in c("typst", "latex")) {
    skip_if(engine == "typst" && is.null(tabular:::.typst_bin()))
    skip_if(engine == "latex" && !nzchar(Sys.which("xelatex")))
    dir <- withr::local_tempdir()
    file <- file.path(dir, "t.pdf")
    suppressMessages(emit(.with_images(), file, format = engine))
    expect_identical(list.files(dir), "t.pdf")
    page <- pdftools::pdf_render_page(file, dpi = 72, numeric = TRUE)
    expect_true(any(page[,, 1] > 0.7 & page[,, 2] < 0.1 & page[,, 3] < 0.1))
    expect_true(any(page[,, 3] > 0.7 & page[,, 1] < 0.1 & page[,, 2] < 0.1))
  }
})

test_that("an image in a title, a note and a label is saved too", {
  at <- list(list(list(image = .red, width = 0.3)))
  x <- new_tabular(
    matrix("a"),
    header = matrix(at),
    titles = at,
    footnotes = list(list(list(image = .blue, width = 0.3)))
  )
  dir <- .save_in(x, ".docx")
  utils::unzip(file.path(dir, "t.docx"), exdir = dir)
  expect_length(list.files(file.path(dir, "word", "media")), 2L)
  html <- .read_all(.save_in(x, ".html"), "t.html")
  expect_identical(.n("<img ", html), 3L)
  dir <- .save_in(x, ".typ")
  expect_length(list.files(dir, "[.]png$"), 2L)
})

test_that("tables with images and a figure go in one file", {
  fig <- figure(\() plot(1:3), titles = "Plot")
  items <- list(
    .with_images() |> preset(orientation = "portrait"),
    fig,
    .with_images() |> preset(orientation = "landscape")
  )
  dir <- .save_in(items, ".docx")
  utils::unzip(file.path(dir, "t.docx"), exdir = dir)
  # The two cell images once each, and the figure.
  expect_length(list.files(file.path(dir, "word", "media")), 3L)
  doc <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  expect_length(xml2::xml_find_all(doc, "//a:blip"), 7L)
  expect_length(xml2::xml_find_all(doc, "//w:sectPr"), 3L)
  # Word needs a different number on each drawing.
  ids <- xml2::xml_attr(xml2::xml_find_all(doc, "//wp:docPr"), "id")
  expect_false(anyDuplicated(ids) > 0L)
})

test_that("a row with a picture is as tall as the picture in Typst", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  # From the row above to the row below the one that holds `cell`.
  gap <- function(cell) {
    x <- new_tabular(rbind(list("first"), list(cell), list("last")))
    words <- pdftools::pdf_data(file.path(.save_in(x, ".pdf"), "t.pdf"))[[1L]]
    words$y[words$text == "last"] - words$y[words$text == "first"]
  }
  # The picture takes the place of a line of text, which is 1.2 em high.
  tall <- gap("mid") + 72 - 1.2 * 10
  picture <- list(image = .red, height = 1)
  expect_lte(abs(gap(list(picture)) - tall), 1)
  expect_lte(abs(gap(list(picture, list(text = " beside"))) - tall), 1)
})

test_that("a picture under its text adds nothing to the column width (#83)", {
  width <- function(cell) {
    x <- new_tabular(rbind(list(cell), list("x")))
    as.numeric(as_grid(x)@metadata$cols[[1L]]@width)
  }
  picture <- list(image = .red, width = 0.5)
  label <- "A label over its picture"
  expect_equal(
    width(list(list(text = paste0(label, "\n")), picture)),
    width(label)
  )
  expect_equal(width(list(list(text = label), picture)), width(label) + 0.5)
  # Of several lines the widest counts, with its own picture.
  expect_equal(
    width(list(picture, list(text = "\nab"), picture)),
    width("ab") + 0.5
  )
})

test_that("a small picture stands on the line of its text in Typst (#83)", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not_installed("png")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  x <- new_tabular(rbind(list(list(
    list(image = .red, height = 0.1),
    list(text = "H")
  ))))
  file <- file.path(.save_in(x, ".pdf"), "t.pdf")
  page <- pdftools::pdf_render_page(file, dpi = 288, numeric = TRUE)
  red <- page[,, 1L] - page[,, 2L] > 0.4
  black <- page[,, 1L] < 0.3
  bottom <- \(x) max(which(rowSums(x) > 0))
  # Four pixels are one point.
  expect_lte(abs(bottom(red) - bottom(black)), 3)
})
