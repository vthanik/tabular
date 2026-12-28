# Too slow for the time limit on CRAN; GitHub checks it on every change.
skip_on_cran()

# new_tabular(): a table from finished cells.

.looks <- data.frame(
  bold = c(TRUE, NA, NA, NA, NA),
  color = c(NA, "#C00000", NA, NA, NA),
  background = c("#003366", NA, "#FFFF99", NA, NA),
  align = c("center", NA, NA, NA, "right"),
  valign = c("middle", NA, NA, NA, NA),
  decimal = c(NA, NA, NA, TRUE, NA),
  border_bottom_style = c("solid", NA, "double", NA, NA),
  border_bottom_width = c(1, NA, 1, NA, NA),
  border_bottom_color = c("#00AA00", NA, "#0000FF", NA, NA)
)

# A stub head over two header rows, a spanner, a group row over all columns
# and a cell over two body rows.
.finished <- function(...) {
  new_tabular(
    body = list(
      text = rbind(
        c("Cardiac disorders", "", ""),
        c("Bradycardia", "4 (4.7)", "12.5 (14.3)"),
        c("", "10 (11.6)", "9.25 (10.7)")
      ),
      style = rbind(c(3, 3, 3), c(NA, 4, 4), c(NA, 4, 4)),
      merge = rbind(c(1, 1, 1), c(2, NA, NA), c(2, NA, NA))
    ),
    header = list(
      text = rbind(c("Term", "Treatment", ""), c("", "Placebo", "Drug 50")),
      style = matrix(1, 2, 3),
      merge = rbind(c(1, 2, 2), c(1, NA, NA))
    ),
    titles = list(text = c("Table one", "Safety set"), style = c(3, NA)),
    footnotes = list(text = c("Note one", "Note two"), style = c(NA, 3)),
    styles = .looks,
    ...
  )
}

.saved <- function(x, ext) {
  dir <- withr::local_tempdir()
  file <- file.path(dir, paste0("out", ext))
  suppressMessages(suppressWarnings(emit(x, file)))
  if (ext == ".docx") {
    utils::unzip(file, exdir = dir)
    file <- file.path(dir, "word", c("document.xml", "footer1.xml"))
    file <- file[file.exists(file)]
  }
  paste(unlist(lapply(file, readLines, warn = FALSE)), collapse = "\n")
}

.formats <- c(".rtf", ".docx", ".html", ".tex", ".typ", ".md")

# ---- arguments -------------------------------------------------------------

test_that("new_tabular() refuses parts of the wrong shape", {
  bad <- function(...) {
    expect_error(new_tabular(...), class = "tabular_error_input")
  }
  m <- matrix(c("a", "b"), 1L)
  bad("a")
  bad(list(txt = m))
  bad(list(style = m))
  bad(m, header = matrix("a", 1L, 3L))
  bad(m, header = matrix("a", 0L, 2L))
  bad(list(text = m, style = 1L))
  bad(list(text = m, style = matrix(1, 1L, 2L)))
  bad(list(text = m, merge = matrix(0.5, 1L, 2L)))
  bad(m, titles = list(text = "a", merge = 1))
  bad(m, titles = 1)
  bad(matrix(c("a", "b"), 1L, dimnames = list(NULL, c("p", "p"))))
  bad(matrix("a", 1L, 0L))
  bad(m, width = 1)
  bad(m, width = c(1, 0))
  bad(m, width = c("1", "2"))
  bad(m, keep = "a")
  bad(m, keep = c(TRUE, TRUE))
  bad(m, page = "portrait")
  bad(m, page = list(font_size = 8))
  bad(m, page = list("portrait"))
})

test_that("new_tabular() refuses styles it does not know", {
  bad <- function(styles) {
    expect_error(
      new_tabular(matrix("a"), styles = styles),
      class = "tabular_error_input"
    )
  }
  bad("bold")
  bad(data.frame(colour = "red"))
  bad(data.frame(color = "not a colour"))
  bad(data.frame(border_top_style = "solid", border_top_color = "nocolour"))
  bad(data.frame(decimal = "yes"))
  bad(data.frame(align = "middle"))
})

test_that("new_tabular() refuses pieces of text it cannot print", {
  bad <- function(piece, ...) {
    expect_error(
      new_tabular(matrix(list(list(piece))), ...),
      class = "tabular_error_input"
    )
  }
  bad(list(txt = "a"))
  bad(list("a"))
  bad(list(text = c("a", "b")))
  bad(list(text = "a", style = 1))
  bad(list(text = "a", script = "up"))
  bad(list(text = "a", link = "javascript:alert(1)"))
  bad(list(text = "a", link = 1))
  bad(list(image = "no-such-file.png"))
  expect_error(
    new_tabular(matrix(list(1:3))),
    class = "tabular_error_input"
  )
})

test_that("new_tabular() messages say what to change", {
  expect_snapshot(error = TRUE, {
    new_tabular(list(txt = matrix("a")))
    new_tabular(list(text = matrix("a"), style = matrix(2)))
    new_tabular(matrix("a"), styles = data.frame(colour = "red"))
    new_tabular(matrix("a"), header = matrix("a", 1L, 2L))
    new_tabular(list(
      text = matrix(c("a", "b"), 1L),
      merge = matrix(1, 1L, 2L)
    ))
    new_tabular(matrix(list(list(list(text = "a", link = "javascript:x")))))
    new_tabular(matrix("a")) |> style(bold = TRUE)
  })
})

test_that("text under a merged cell is an error, unless it repeats the first", {
  merge <- matrix(1, 1L, 2L)
  same <- new_tabular(list(text = matrix("a", 1L, 2L), merge = merge))
  expect_true(is_tabular_spec(same))
  expect_error(
    new_tabular(list(text = matrix(c("a", "b"), 1L), merge = merge)),
    class = "tabular_error_input"
  )
})

test_that("verbs that work on data refuse finished cells", {
  x <- .finished()
  col <- names(x@data)[[1L]]
  calls <- list(
    \() define_cols(x, dplyr_like, label = "x"),
    \() spanners(x, "A" = col),
    \() row_groups(x, col),
    \() sort_rows(x, col),
    \() style(x, bold = TRUE),
    \() subgroup(x, col)
  )
  for (one in calls) {
    expect_error(one(), "finished cells", class = "tabular_error_input")
  }
})

# ---- text ------------------------------------------------------------------

test_that("text prints as written and never acts as markup or code", {
  odd <- "**b** <i>x</i> {1+1} \\par #strong[y] $z$ `k`"
  x <- new_tabular(
    matrix(odd),
    header = matrix(odd),
    titles = odd,
    footnotes = odd
  )
  # Each writer's own escaping of the whole string, in all four places.
  want <- list(
    ".rtf" = "**b** <i>x</i> \\\\{1+1\\\\} \\\\\\\\par #strong[y] $z$ `k`",
    ".docx" = "**b** &lt;i&gt;x&lt;/i&gt; {1+1} \\par #strong[y] $z$ `k`",
    ".html" = "**b** &lt;i&gt;x&lt;/i&gt; {1+1} \\par #strong[y] $z$ `k`",
    ".md" = "\\*\\*b\\*\\* &lt;i>x&lt;/i> {1+1} \\par #strong[y] $z$ \\`k\\`"
  )
  want[[".rtf"]] <- "**b** <i>x</i> \\{1+1\\} \\\\par #strong[y] $z$ `k`"
  for (ext in names(want)) {
    text <- .saved(x, ext)
    hits <- gregexpr(want[[ext]], text, fixed = TRUE)[[1L]]
    expect_gte(sum(hits > 0L), 4L, label = paste("copies in", ext))
  }
  # Read back from the page for the two that are compiled.
  skip_if_not_installed("pdftools")
  skip_on_cran()
  dir <- withr::local_tempdir()
  for (engine in c("typst", "latex")) {
    skip_if(engine == "typst" && is.null(tabular:::.typst_bin()))
    skip_if(engine == "latex" && !nzchar(Sys.which("xelatex")))
    file <- file.path(dir, paste0(engine, ".pdf"))
    suppressMessages(emit(preset(x, font_size = 8), file, format = engine))
    page <- gsub("\\s+", " ", paste(pdftools::pdf_text(file), collapse = " "))
    hits <- gregexpr(odd, page, fixed = TRUE)[[1L]]
    expect_gte(sum(hits > 0L), 4L, label = paste("copies in", engine))
  }
})

test_that("pieces of a text keep their own look, script and link", {
  x <- new_tabular(
    matrix(list(list(
      list(text = "Rate"),
      list(text = "a", script = "super"),
      list(text = " red\nnext", style = 2),
      list(text = "site", link = "https://example.org")
    ))),
    styles = .looks
  )
  html <- .saved(x, ".html")
  expect_match(html, "Rate<sup>a</sup>", fixed = TRUE)
  expect_match(html, "color: #C00000[^>]*> red</span><br")
  expect_match(html, "<br ?/?><span[^>]*color: #C00000[^>]*>next")
  expect_match(html, "<a href=\"https://example.org\"[^>]*>site</a>")
  docx <- .saved(x, ".docx")
  expect_match(docx, "<w:vertAlign w:val=\"superscript\"/>", fixed = TRUE)
  expect_match(docx, "<w:color w:val=\"C00000\"/></w:rPr><w:t[^>]*> red<")
  expect_match(.saved(x, ".rtf"), "HYPERLINK \"https://example.org\"")
  expect_match(.saved(x, ".tex"), "\\href{https://example.org}", fixed = TRUE)
  expect_match(
    .saved(x, ".typ"),
    "#link(\"https://example.org\")",
    fixed = TRUE
  )
})

test_that("a piece of text ignores properties that belong to a cell", {
  x <- new_tabular(
    matrix(list(list(list(text = "a", style = 3)))),
    styles = .looks
  )
  run <- x@imported$cells_ast[[1L]]@runs[[1L]]
  expect_true(is.na(run$node@background))
  expect_false(grepl("FFFF99", .saved(x, ".html")))
})

test_that("missing text is blank and a data frame is read as text", {
  x <- new_tabular(data.frame(p = c("a", NA), q = 1:2))
  expect_identical(as.list(x@data), list(p = c("a", ""), q = c("1", "2")))
  y <- new_tabular(matrix(list(NULL, NA, 1.5), 1L))
  expect_identical(unlist(unname(y@data)), c("", "", "1.5"))
})

# ---- cells -----------------------------------------------------------------

test_that("merged cells, fills and borders reach every writer", {
  x <- .finished()
  docx <- .saved(x, ".docx")
  expect_match(docx, "<w:gridSpan w:val=\"3\"/><w:tcBorders>.*Cardiac")
  expect_match(docx, "<w:vMerge w:val=\"restart\"/>", fixed = TRUE)
  expect_match(docx, "w:fill=\"003366\"", fixed = TRUE)
  expect_match(docx, "w:val=\"double\" w:sz=\"8\" w:color=\"0000FF\"")

  html <- .saved(x, ".html")
  expect_match(html, "<th[^>]*rowspan=\"2\"[^>]*>Term</th>")
  expect_match(html, "<th[^>]*colspan=\"2\"[^>]*>Treatment</th>")
  expect_match(html, "<td[^>]*colspan=\"3\"[^>]*>Cardiac disorders</td>")
  expect_match(html, "<td[^>]*rowspan=\"2\"[^>]*>Bradycardia</td>")

  rtf <- .saved(x, ".rtf")
  expect_match(rtf, "\\clvmgf", fixed = TRUE)
  expect_match(rtf, "\\clvmrg", fixed = TRUE)
  expect_match(rtf, "\\brdrdb", fixed = TRUE)

  tex <- .saved(x, ".tex")
  expect_match(tex, "\\\\SetCell\\[r=2\\][^&]*Term")
  expect_match(tex, "\\\\SetCell\\[c=2\\][^&]*Treatment")
  expect_match(tex, "\\\\SetCell\\[c=3\\][^&]*Cardiac disorders")

  typ <- .saved(x, ".typ")
  expect_match(typ, "table.cell\\([^\n]*rowspan: 2[^\n]*Term")
  expect_match(typ, "table.cell\\([^\n]*colspan: 2[^\n]*Treatment")
  expect_match(typ, "table.cell\\([^\n]*colspan: 3[^\n]*Cardiac~disorders")

  md <- .saved(x, ".md")
  expect_match(
    md,
    "| Term | Treatment<br/>Placebo | Treatment<br/>Drug 50 |",
    fixed = TRUE
  )
})

test_that("decimal cells line up on their mark", {
  text <- as_grid(.finished())@pages[[1L]]$cells_text
  own <- unname(text[2:3, 3L])
  expect_identical(regexpr(".", own, fixed = TRUE)[1:2], c(3L, 3L))
})

test_that("valign is not lost to the general rules of the HTML table", {
  # A cell rule must be at least as specific as `.tabular-table thead th`.
  html <- .saved(.finished(), ".html")
  expect_match(html, "<th[^>]*class=\"[^\"]*valign-middle[^>]*>Term")
  expect_match(
    html,
    ".tabular-table thead th.valign-middle { vertical-align: middle; }",
    fixed = TRUE
  )
  expect_match(
    html,
    ".tabular-table td.valign-middle, ",
    fixed = TRUE
  )
})

test_that("a rotated header cell turns in every row of the header", {
  x <- new_tabular(
    matrix("a", 1L, 2L),
    header = list(
      text = rbind(c("Up", ""), c("Left", "Right")),
      style = matrix(1, 2L, 2L),
      merge = rbind(c(1, 1), NA)
    ),
    styles = data.frame(rotate = 90)
  )
  n <- function(ext, pattern) {
    lengths(regmatches(.saved(x, ext), gregexpr(pattern, .saved(x, ext))))
  }
  expect_identical(n(".docx", "<w:textDirection w:val=\"btLr\"/>"), 3L)
  expect_identical(n(".rtf", "\\\\cltxbtlr"), 3L)
  expect_identical(n(".typ", "#?rotate\\("), 3L)
  expect_identical(n(".tex", "\\\\rotatebox"), 3L)
})

test_that("rows marked keep stay with the next row", {
  x <- .finished(keep = c(TRUE, FALSE, FALSE))
  expect_identical(
    unname(as_grid(x)@pages[[1L]]$keep_with_next),
    c(TRUE, TRUE, FALSE)
  )
  # Row 2 is kept by its merged cell; without `keep`, row 1 is free.
  expect_false(as_grid(.finished())@pages[[1L]]$keep_with_next[[1L]])
})

test_that("given widths are used and the others fit the text", {
  x <- .finished(width = c(3, NA, 1))
  widths <- vapply(as_grid(x)@metadata$cols, \(col) col@width, 0)
  expect_equal(unname(widths[c(1L, 3L)]), c(3, 1))
  expect_gt(widths[[2L]], 0.5)
})

# ---- header, titles, notes -------------------------------------------------

test_that("a table without a header has no header row in any writer", {
  x <- new_tabular(matrix(c("a", "b"), 1L), titles = "T")
  expect_false(grepl("<thead", .saved(x, ".html"), fixed = TRUE))
  # Titles repeat with the header, so they are counted out.
  expect_match(.saved(x, ".tex"), "rowhead=0", fixed = TRUE)
  expect_match(
    .saved(x, ".md"),
    "|  |  |\n| :--- | :--- |\n| a",
    fixed = TRUE
  )
  typ <- .saved(x, ".typ")
  rows <- \(ext, mark) {
    text <- .saved(x, ext)
    lengths(gregexpr(mark, text, fixed = TRUE))
  }
  with <- new_tabular(matrix(c("a", "b"), 1L), rbind(c("", "")), titles = "T")
  plain <- x
  for (case in list(c(".rtf", "\\trowd"), c(".docx", "<w:tr>"))) {
    x <- plain
    none <- rows(case[[1L]], case[[2L]])
    x <- with
    expect_identical(rows(case[[1L]], case[[2L]]), none + 1L)
  }
  # Without titles nothing is left to repeat.
  bare <- .saved(new_tabular(matrix("a")), ".typ")
  expect_match(typ, "table.header(", fixed = TRUE)
  expect_false(grepl("table.header(", bare, fixed = TRUE))
})

test_that("each title and note line has its own fill and borders", {
  x <- .finished()
  html <- .saved(x, ".html")
  line <- function(what) {
    regmatches(html, regexpr(paste0("<p[^>]*>", what), html))
  }
  for (what in c("Table one", "Note two")) {
    expect_match(line(what), "background[^;]*: #FFFF99")
    expect_match(line(what), "border-bottom: [^;]*double #0000FF")
  }
  for (what in c("Safety set", "Note one")) {
    expect_false(grepl("FFFF99|border", line(what)))
  }

  docx <- .saved(x, ".docx")
  # Notes are rows as wide as the table, each with its own cell.
  for (what in c("Table one", "Note two")) {
    cell <- regmatches(
      docx,
      regexpr(paste0("<w:tcPr>(?:(?!<w:tcPr>).)*", what), docx, perl = TRUE)
    )
    expect_match(cell, "w:val=\"double\" w:sz=\"8\" w:color=\"0000FF\"")
    expect_match(cell, "w:fill=\"FFFF99\"")
  }

  tex <- .saved(x, ".tex")
  expect_match(tex, "\\\\colorbox\\[HTML\\]\\{FFFF99\\}[^\n]*Table one")
  expect_match(tex, "\\\\colorbox\\[HTML\\]\\{FFFF99\\}[^\n]*Note two")
  # Its rule needs a colour the table itself may never use.
  expect_match(tex, "\\definecolor{tabularrule0000FF}", fixed = TRUE)
})

.boxed <- function(style = "solid", background = NA) {
  new_tabular(
    list(text = matrix("a"), style = matrix(1)),
    titles = list(text = c("Title one", "Title two"), style = c(1, 1)),
    footnotes = list(text = "Note", style = 1),
    styles = data.frame(
      background = background,
      border_left_style = style,
      border_left_width = 1.5,
      border_left_color = "#12AB34",
      border_right_style = style,
      border_right_width = 2,
      border_right_color = "#12AB34"
    )
  )
}

test_that("lines beside titles and notes are drawn in every format (#81)", {
  typ <- .saved(.boxed(), ".typ")
  for (what in c("Title one", "Note")) {
    # The box around the words, and not a cell of the body.
    expect_match(
      typ,
      paste0(
        "#block\\(width: 100%, stroke: \\(left: 1.5pt \\+ rgb\\(\"#12AB34\"\\), ",
        "right: 2pt \\+ rgb\\(\"#12AB34\"\\)\\)\\)\\[\n[^\n]*",
        what
      )
    )
  }

  tex <- .saved(.boxed(), ".tex")
  for (what in c("Title one", "Title two", "Note")) {
    line <- regmatches(tex, regexpr(paste0("[^\n]*", what, "[^\n]*"), tex))
    expect_match(line, "\\kern-\\linewidth{\\color{", fixed = TRUE)
    expect_match(line, "\\vrule width1.5pt}", fixed = TRUE)
    expect_match(line, "\\kern-2pt{\\color{", fixed = TRUE)
    expect_match(line, "\\vrule width2pt}", fixed = TRUE)
  }
  double <- .boxed("double")
  expect_match(
    .saved(double, ".tex"),
    "\\vrule width1.5pt\\kern1.5pt\\vrule width1.5pt}",
    fixed = TRUE
  )
  typ <- .saved(double, ".typ")
  expect_match(
    typ,
    "outset: (left: 1.5pt, right: 2pt), stroke:",
    fixed = TRUE
  )
  expect_match(
    typ,
    "outset: (left: -1.5pt, right: -2pt), stroke:",
    fixed = TRUE
  )

  html <- .saved(.boxed(), ".html")
  expect_match(html, "<p[^>]*border-left: [^>]*#12AB34[^>]*>Title one")
  rtf <- .saved(.boxed(), ".rtf")
  expect_match(rtf, "\\clbrdrl\\brdrs\\brdrw30", fixed = TRUE)
})

test_that("a fill does not cover the rule above it in Typst (#81)", {
  x <- function(style) {
    new_tabular(
      matrix("a"),
      titles = list(text = "Title", style = 1),
      styles = data.frame(
        background = "#EEEEEE",
        border_top_style = style,
        border_top_width = 1,
        border_top_color = "#12AB34"
      )
    )
  }
  solid <- .saved(x("solid"), ".typ")
  expect_match(
    solid,
    "stroke: (top: 1pt + rgb(\"#12AB34\"))",
    fixed = TRUE
  )
  expect_no_match(solid, "#line(length: 100%", fixed = TRUE)
  # A double rule is made for a line and stays one.
  expect_match(
    .saved(x("double"), ".typ"),
    "#line(length: 100%",
    fixed = TRUE
  )
})

test_that("a box around titles and notes compiles with both engines (#81)", {
  skip_on_cran()
  file <- withr::local_tempfile(fileext = ".pdf")
  if (nzchar(Sys.which("xelatex"))) {
    suppressMessages(emit(
      .boxed(background = "#EEEEEE"),
      file,
      format = "latex"
    ))
    expect_gt(file.size(file), 1000)
  }
  skip_if(is.null(tabular:::.typst_bin()))
  suppressMessages(emit(.boxed("double"), file, format = "typst"))
  expect_gt(file.size(file), 1000)
})

test_that("a coloured note rule compiles though no cell uses the colour", {
  skip_on_cran()
  skip_if_not(nzchar(Sys.which("xelatex")))
  x <- new_tabular(
    matrix("a"),
    footnotes = list(text = "Note", style = 1),
    styles = data.frame(
      background = "#EEEEEE",
      border_top_style = "solid",
      border_top_color = "#12AB34"
    )
  )
  file <- withr::local_tempfile(fileext = ".pdf")
  suppressMessages(emit(x, file, format = "latex"))
  expect_gt(file.size(file), 1000)
})

test_that("a table without rows prints its header and no message", {
  x <- new_tabular(
    matrix(character(), 0L, 2L),
    header = rbind(c("P", "Q")),
    titles = "T"
  )
  for (ext in .formats) {
    text <- .saved(x, ext)
    expect_false(grepl("No data", text), label = ext)
    expect_match(text, "Q", fixed = TRUE)
  }
})

# ---- presets and later verbs -----------------------------------------------

test_that("the session gives page settings but no style", {
  withr::defer(set_preset(NULL))
  old <- set_preset(
    orientation = "portrait",
    paper_size = "a4",
    font_size = 14,
    colors = list(header = c(background = "#ABCDEF")),
    rules = "grid"
  )
  x <- .finished(page = list(paper_size = "letter"))
  expect_identical(x@preset@orientation, "portrait")
  expect_identical(x@preset@paper_size, "letter")
  expect_identical(x@imported$from_session, "orientation")
  rtf <- .saved(x, ".rtf")
  expect_match(rtf, "\\pgwsxn12240\\pghsxn15840", fixed = TRUE)
  html <- .saved(x, ".html")
  expect_false(grepl("ABCDEF|font-size: 14pt", html))
  # What the caller pipes on afterwards does count.
  y <- preset(x, font_size = 14)
  expect_match(.saved(y, ".html"), "font-size: 14pt", fixed = TRUE)
})

test_that("own fonts are used", {
  x <- .finished(font_family = "Arial", font_size = 7)
  html <- .saved(x, ".html")
  expect_match(html, "font-family: Arial")
  expect_match(html, "font-size: 7pt", fixed = TRUE)
})

test_that("footnote() marks finished cells and merged headers", {
  x <- .finished() |>
    footnote("Placebo note", rows = 2, cols = 2, part = NULL)
  text <- .saved(x, ".html")
  expect_match(text, "Placebo note")
  expect_match(text, "4 \\([^<]*<sup[^>]*>")
})

test_that("paginate() splits finished cells and repeats the header", {
  n <- 120L
  x <- new_tabular(
    cbind(paste("Row", seq_len(n)), "x"),
    header = rbind(c("Label", "Value")),
    titles = "Long"
  )
  pages <- as_grid(paginate(x))@pages
  expect_gt(length(pages), 1L)
  expect_identical(
    unlist(lapply(pages, \(p) unname(p$cells_text[, 1L]))),
    paste("Row", seq_len(n))
  )
})

test_that("print() and the manifest take finished cells", {
  x <- .finished()
  expect_output(print(x), "Bradycardia")
  dir <- withr::local_tempdir()
  suppressMessages(emit(x, file.path(dir, "t.rtf"), manifest = TRUE))
  expect_length(list.files(dir), 2L)
})

test_that("panels keep the same rows together, so they break alike", {
  group <- c("A", "", "", "B", "", "")
  x <- new_tabular(list(
    text = cbind(group, letters[1:6], LETTERS[1:6], 1:6),
    merge = cbind(rep(1:2, each = 3), NA, NA, NA)
  ))
  pages <- as_grid(paginate(x, panels = 2))@pages
  expect_length(pages, 2L)
  # Only the first panel holds the merged cells.
  for (page in pages) {
    expect_identical(
      unname(page$keep_with_next),
      c(TRUE, TRUE, FALSE, TRUE, TRUE, FALSE)
    )
  }
})

test_that("a title or note line keeps its own padding", {
  looks <- data.frame(
    padding_top = 7,
    padding_right = 3,
    padding_bottom = 11,
    padding_left = 5,
    background = c("#FFFF99", NA)
  )
  x <- new_tabular(
    rbind(c("a", "b")),
    titles = list(text = c("One", "Two"), style = c(1, 2)),
    footnotes = list(text = c("N1", "N2"), style = c(1, 2)),
    styles = looks
  )
  has <- function(ext, pattern, n) {
    text <- .saved(x, ext)
    found <- gregexpr(pattern, text, fixed = TRUE)[[1L]]
    expect_identical(sum(found > 0L), n, label = paste(ext, pattern))
  }
  # RTF names the top side "l" and the left side "t", and says it for each of
  # the two columns.
  has(".rtf", "\\clpadl140\\clpadfl3\\clpadr60\\clpadfr3", 8L)
  # 1 pt of the space below belongs to the paragraph (#101).
  has(".rtf", "\\clpadb200\\clpadfb3\\clpadt100\\clpadft3", 8L)
  has(".rtf", "\\intbl\\sa20", 4L)
  has(".docx", "<w:top w:w=\"140\" w:type=\"dxa\"/>", 4L)
  has(".docx", "<w:left w:w=\"100\" w:type=\"dxa\"/>", 4L)
  has(".docx", "<w:bottom w:w=\"200\" w:type=\"dxa\"/>", 4L)
  has(".docx", "<w:spacing w:after=\"20\"/>", 4L)
  has(".typ", "inset: (top: 7pt, right: 3pt, bottom: 11pt, left: 5pt)", 4L)
  # LaTeX holds the titles twice, for the first page and the later ones.
  has(".tex", "\\vspace*{7pt}", 6L)
  has(".tex", "\\vspace*{11pt}", 6L)
  has(".tex", "\\advance\\leftskip 5pt\\advance\\rightskip 3pt", 6L)
  has(".html", "padding-top: 7pt", 4L)
})

test_that("title lines that are paragraphs keep their padding too", {
  looks <- data.frame(padding_top = 7, padding_left = 5)
  x <- new_tabular(
    rbind(c("a", "b")),
    titles = list(text = "One", style = 1),
    styles = looks
  ) |>
    paginate(repeat_content = "headers")
  expect_match(.saved(x, ".rtf"), "\\sb140\\li100", fixed = TRUE)
  docx <- .saved(x, ".docx")
  expect_match(docx, "<w:spacing w:before=\"140\"/>", fixed = TRUE)
  expect_match(docx, "<w:ind w:left=\"100\"/>", fixed = TRUE)
})

test_that("finished cells get no blank lines of their own", {
  x <- new_tabular(rbind(c("a", "b")), titles = "One", footnotes = "N1")
  gaps <- gap_counts(as_grid(x)@metadata$preset@spacing)
  expect_identical(unname(gaps[c(1, 2, 5)]), c(0L, 0L, 0L))
  # A session or a later preset() may still ask for them.
  y <- preset(x, spacing = list(title = c(below = 1)))
  expect_identical(
    gap_counts(as_grid(y)@metadata$preset@spacing)[["title_to_body"]],
    1L
  )
})

test_that("a link without an underline stays so in DOCX", {
  # Word's link style underlines, so leaving the property out is not enough.
  text <- function(...) {
    file <- withr::local_tempfile(fileext = ".docx")
    style <- data.frame(...)
    piece <- list(text = "site", link = "https://example.org", style = 1L)
    new_tabular(matrix(list(list(piece))), styles = style) |> emit(file)
    dir <- withr::local_tempdir()
    utils::unzip(file, exdir = dir)
    paste(
      readLines(file.path(dir, "word", "document.xml"), warn = FALSE),
      collapse = ""
    )
  }
  expect_match(text(underline = FALSE), "<w:u w:val=\"none\"/>", fixed = TRUE)
  expect_no_match(text(color = "red"), "<w:u w:val=\"none\"/>", fixed = TRUE)
  # Struck text inside underlined text keeps both.
  both <- text_html("<u>a<s>b</s></u>")
  file <- withr::local_tempfile(fileext = ".docx")
  tabular(data.frame(x = 1), titles = both) |> emit(file)
  dir <- withr::local_tempdir()
  utils::unzip(file, exdir = dir)
  xml <- readLines(file.path(dir, "word", "document.xml"), warn = FALSE)
  expect_match(
    paste(xml, collapse = ""),
    "<w:strike/><w:u w:val=\"single\"/></w:rPr><w:t xml:space=\"preserve\">b<",
    fixed = TRUE
  )
})

test_that("panels repeat the first column unless told otherwise", {
  x <- new_tabular(rbind(c("Placebo", "86", "58"), c("Drug 100", "72", "27")))
  columns <- function(...) {
    pages <- as_grid(paginate(x, panels = 2, ...))@pages
    lapply(pages, \(page) unname(page$cells_text[1L, ]))
  }
  expect_identical(columns(), list(c("Placebo", "86"), c("Placebo", "58")))
  expect_identical(
    columns(repeat_cols = character()),
    list(c("Placebo", "86"), "58")
  )
})
