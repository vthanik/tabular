# Text runs: one plain text and one set of runs per cell, always in step.

flat <- function(ast) tabular:::.ast_flatten_text(ast)
parse <- function(x) tabular:::.parse_inline(x)
nb <- "\u00a0"

one_cell <- function(value, ...) {
  tabular(data.frame(stat = "n", a = value)) |>
    define_cols(label = c(stat = "Stat", a = "A")) |>
    define_cols(a, ...)
}
render <- function(spec, ext) {
  f <- withr::local_tempfile(fileext = paste0(".", ext))
  emit(spec, f)
  if (ext == "docx") {
    d <- withr::local_tempdir()
    utils::unzip(f, "word/document.xml", exdir = d)
    f <- file.path(d, "word/document.xml")
  }
  paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that(".ast_weave puts padding back and keeps it out of the formatting", {
  ast <- parse(text_md("**12** (3.0)"))
  text <- paste0(nb, nb, "12 ", nb, "(3.0)", nb)
  out <- tabular:::.ast_weave(ast, text)
  expect_identical(flat(out), text)
  types <- vapply(out@runs, `[[`, character(1L), "type")
  expect_identical(types, c("plain", "bold", "plain", "plain"))
  expect_identical(out@runs[[2L]]$children[[1L]]$text, "12")
})

test_that(".ast_weave turns a footnote marker into a superscript", {
  text <- paste0("12", tabular:::.fn_sentinel("a"))
  out <- tabular:::.ast_weave(parse(text_md("**12**")), text)
  expect_identical(out@runs[[2L]]$type, "sup")
  expect_identical(flat(out), "12a")
})

test_that(".ast_weave follows spaces the aligner removed", {
  ast <- parse(text_html(" <b>1</b>  (  2.0)"))
  text <- paste0(nb, "1 (2.0)")
  out <- tabular:::.ast_weave(ast, text)
  expect_identical(flat(out), text)
  expect_identical(out@runs[[2L]]$type, "bold")
})

test_that(".ast_weave leaves runs alone when the text is another text", {
  ast <- parse(text_md("**12**"))
  expect_identical(tabular:::.ast_weave(ast, "99"), ast)
  expect_identical(tabular:::.ast_weave(ast, "1x2"), ast)
  expect_identical(tabular:::.ast_weave(ast, "123"), ast)
})

test_that(".ast_weave accepts a space that became non-breaking", {
  ast <- parse(text_md("a **b**"))
  text <- paste0("a", nb, "b")
  expect_identical(flat(tabular:::.ast_weave(ast, text)), text)
})

test_that(".body_text strips the indent of data rows, not of group headers", {
  text <- matrix(c("  Sex", "  F"), ncol = 1L)
  body <- tabular:::.body_text(
    text,
    cells_indent = matrix(1L, 2L, 1L),
    is_header_row = c(TRUE, FALSE),
    indent_unit = 2L
  )
  expect_identical(body$text[, 1L], c("  Sex", "F"))
  expect_identical(body$host, c(1L, NA))
})

test_that("rich cells survive on every page of a long table", {
  d <- data.frame(stat = sprintf("row %d", 1:90), a = "1")
  d$stat[[90L]] <- text_md("**last**")
  s <- tabular(d) |> preset(paper_size = "letter")
  pages <- as_grid(s)@pages
  expect_gt(length(pages), 1L)
  joined <- tabular:::.concat_panel_body(pages)
  expect_identical(dim(joined$cells_ast), dim(joined$cells_text))
  expect_match(render(s, "rtf"), "{\\b last}", fixed = TRUE)
  expect_match(render(s, "tex"), "\\textbf{last}", fixed = TRUE)
})

test_that(".ast_weave pads an empty rich cell", {
  ast <- parse(text_html("<b></b>"))
  expect_identical(flat(tabular:::.ast_weave(ast, nb)), nb)
})

test_that(".ast_trim cuts across runs from both ends", {
  ast <- parse(text_md("ab**cd**ef"))
  expect_identical(flat(tabular:::.ast_trim(ast, 3L, 1L)), "de")
})

test_that("code text is measured, not dropped", {
  expect_identical(flat(parse(text_md("a `bc` d"))), "a bc d")
})

test_that("inline CSS keeps the allowed properties and drops the rest", {
  node <- tabular:::.css_to_node(c(
    "color" = "red",
    "background-color" = "rgb(255, 255, 0)",
    "font-weight" = "700",
    "font-style" = "italic",
    "text-decoration" = "underline line-through",
    "font-size" = "16px",
    "font-family" = "Arial\"><script>, serif",
    "position" = "fixed"
  ))
  expect_identical(node@color, "#FF0000")
  expect_identical(node@highlight, "#FFFF00")
  expect_true(node@bold && node@italic && node@underline && node@strike)
  expect_identical(node@font_size, 12)
  expect_identical(node@font_family, "Arialscript")
  off <- tabular:::.css_to_node(c(
    "font-weight" = "normal",
    "color" = "inherit"
  ))
  expect_false(off@bold)
  expect_true(is.na(off@color))
})

test_that("two tildes strike and one tilde is a subscript", {
  runs <- parse(text_md("~~old~~ H~2~O"))@runs
  expect_true(runs[[1L]]$node@strike)
  expect_true("sub" %in% vapply(runs, `[[`, character(1L), "type"))
})

test_that("a styled span reaches every writer with all its properties", {
  s <- one_cell(text_html(paste0(
    "x <span style='color:#112233;background-color:#445566;",
    "font-family:Arial;font-size:7pt'>y</span> <s>z</s> <u>u</u>"
  )))
  want <- list(
    html = c(
      "color: #112233",
      "background-color: #445566",
      "font-size: 7pt",
      "line-through",
      "underline"
    ),
    rtf = c(
      "\\red17\\green34\\blue51",
      "\\red68\\green85\\blue102",
      "\\chcbpat",
      "\\fs14 ",
      "\\strike ",
      "\\ul ",
      "\\f2 "
    ),
    tex = c(
      "\\textcolor[HTML]{112233}",
      "\\colorbox[HTML]{445566}",
      "\\fontsize{7bp}",
      "\\rlap{\\rule",
      "\\underline{u}"
    ),
    typ = c(
      "112233",
      "#highlight(",
      "size: 7pt",
      "#strike[z]",
      "#underline[u]"
    ),
    docx = c(
      "<w:color w:val=\"112233\"/>",
      "w:fill=\"445566\"/>",
      "<w:sz w:val=\"14\"/>",
      "<w:strike/>",
      "<w:u w:val=\"single\"/>",
      "w:ascii=\"Arial\""
    )
  )
  for (ext in names(want)) {
    out <- render(s, ext)
    for (token in want[[ext]]) {
      expect_true(grepl(token, out, fixed = TRUE), label = paste(ext, token))
    }
  }
})

test_that("Markdown keeps what it can and says what it cannot", {
  s <- one_cell(text_html("<s>a</s> <span style='color:red'><b>b</b></span>"))
  expect_warning(out <- render(s, "md"), "color|colour")
  expect_match(out, "~~a~~", fixed = TRUE)
  expect_match(out, "**b**", fixed = TRUE)
})

test_that("a span can switch bold off inside bold text", {
  s <- one_cell(
    text_html("<b>a <span style='font-weight:normal'>b</span></b>")
  )
  expect_match(render(s, "rtf"), "\\b0 b", fixed = TRUE)
  expect_match(render(s, "html"), "font-weight: normal", fixed = TRUE)
  expect_match(render(s, "tex"), "\\textmd{b}", fixed = TRUE)
  expect_match(render(s, "typ"), "weight: \"regular\"", fixed = TRUE)
  # One <w:b> per run: the schema allows no second one.
  expect_match(
    render(s, "docx"),
    "<w:rPr><w:b w:val=\"0\"/></w:rPr><w:t xml:space=\"preserve\">b<",
    fixed = TRUE
  )
})

test_that("strike and highlight are cell styles in every writer", {
  s <- one_cell("v") |>
    style(cols = a, strike = TRUE, highlight = "yellow")
  expect_match(render(s, "html"), "line-through", fixed = TRUE)
  expect_match(
    render(s, "html"),
    "<span style=\"background-color: #FFFF00\">v</span>",
    fixed = TRUE
  )
  expect_match(render(s, "rtf"), "\\strike \\chshdng0\\chcbpat", fixed = TRUE)
  expect_match(render(s, "tex"), "\\colorbox[HTML]{FFFF00}", fixed = TRUE)
  expect_match(render(s, "typ"), "#highlight(fill:", fixed = TRUE)
  expect_match(render(s, "docx"), "<w:strike/>", fixed = TRUE)
})

test_that("a rich cell keeps its indent and its footnote mark", {
  d <- data.frame(
    stat = c("n", text_html("<b>Mean</b>")),
    a = c("1", "2"),
    k = 0:1
  )
  s <- tabular(d) |>
    define_cols(label = c(stat = "Stat", a = "A")) |>
    define_cols(stat, indent = "k") |>
    define_cols(k, visible = FALSE) |>
    footnote("Note.", rows = 2L, cols = stat)
  expect_match(render(s, "html"), "><strong>Mean</strong><sup>a</sup>")
  expect_match(render(s, "html"), "padding-left: calc", fixed = TRUE)
  expect_match(
    render(s, "rtf"),
    "\\\\li[1-9][^{}]*\\{\\\\b Mean\\}\\{\\\\super a"
  )
  expect_match(render(s, "docx"), "<w:ind w:left=\"[1-9]")
})

test_that("a rich group header prints its formatting", {
  d <- data.frame(stat = c("F", "M"), a = c("1", "2"))
  d$g <- rep(as.character(text_md("Sex *(both)*")), 2L)
  s <- tabular(d) |> row_groups(by = "g", display = "section")
  expect_match(render(s, "html"), "Sex <em>(both)</em>", fixed = TRUE)
  expect_match(render(s, "rtf"), "{\\i (both)}", fixed = TRUE)
  expect_match(render(s, "tex"), "\\textit{(both)}", fixed = TRUE)
  expect_match(
    render(s, "typ"),
    "#text(style: \"italic\")[\\(both)]",
    fixed = TRUE
  )
})

test_that("links in cells work in Word and unsafe ones keep only text", {
  s <- one_cell(text_md("[site](https://example.com/a_(b))"))
  expect_match(render(s, "docx"), "<w:hyperlink r:id=", fixed = TRUE)
  expect_match(render(s, "md"), "a_%28b%29)", fixed = TRUE)
  for (bad in c("javascript:x()", "JavaScript:x()", "file:///etc/x")) {
    expect_warning(
      ast <- parse(text_html(sprintf("<a href='%s'>t</a>", bad))),
      class = "tabular_warning_input"
    )
    expect_identical(ast@runs[[1L]]$type, "plain")
  }
})

test_that("a link address cannot break out of LaTeX or RTF", {
  expect_identical(
    tabular:::.latex_escape_url("https://x.org/a}\\input{b"),
    "https://x.org/a\\%7D\\%5Cinput\\%7Bb"
  )
  ast <- tabular:::inline_ast(
    runs = list(list(
      type = "link",
      href = "https://x.org/\" \\\\o",
      children = list(list(type = "plain", text = "t"))
    ))
  )
  expect_match(tabular:::.render_rtf_inline(ast), "org/%22", fixed = TRUE)
})

# ---- PDF text is the text that was typed ---------------------------------

typed <- "\"Y\" 'x' `z` it's -- --- << >> ,, ?` !` ... 1/2"

test_that("LaTeX and Typst source keep typed punctuation from changing", {
  tex <- tabular:::.latex_escape(typed)
  expect_no_match(tex, "[\"'`]|--|<<|>>|,,")
  typ <- tabular:::.typst_escape(typed)
  expect_no_match(typ, "(^|[^\\\\])[\"']", perl = TRUE)
  expect_no_match(typ, "..", fixed = TRUE)
  # Typst reads "1. " at the start of a text as a numbered list.
  expect_identical(tabular:::.typst_escape("12. Foo 3.5"), "12\\. Foo 3.5")
  expect_identical(tabular:::.typst_escape("12.5"), "12.5")
})

test_that("both PDF engines print the text that was typed", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  skip_if(is.null(tabular:::.typst_bin()), "no typst binary")
  spec <- tabular(data.frame(a = c(typed, "1. Foo")), titles = typed) |>
    define_cols(a, label = typed, width = 5)
  for (engine in c("latex", "typst")) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = engine)
    text <- paste(pdftools::pdf_text(f), collapse = "\n")
    hits <- gregexpr(typed, text, fixed = TRUE)[[1L]]
    expect_identical(sum(hits > 0L), 3L, info = engine)
    expect_match(text, "1. Foo", fixed = TRUE, info = engine)
  }
})

test_that("Typst keeps a semicolon that follows formatted text", {
  spec <- tabular(
    data.frame(a = "1"),
    footnotes = text_md("kg/m^2^; n = count")
  )
  # A bare `;` would end the `#super[2]` command and vanish.
  expect_match(render(spec, "typ"), "#super[2]\\;", fixed = TRUE)
})

test_that("Typst breaks no word that fits its column", {
  box <- tabular:::.typst_box_words
  expect_identical(box("p\\-value"), "#box[p\\-value]")
  expect_identical(box("a (U\\/L), b"), "a #box[(U\\/L),] b")
  expect_identical(
    box("#text(weight: \"bold\")[p\\-v]"),
    "#text(weight: \"bold\")[#box[p\\-v]]"
  )
  expect_identical(box("x\\-y \\ z"), "#box[x\\-y] \\ z")
  expect_identical(box("\\-2.31~\\[1\\]"), "\\-2.31~\\[1\\]")
  spec <- tabular(data.frame(a = "NON-CR/NON-PD", b = "0.5")) |>
    define_cols(b, label = "p-value")
  typ <- render(spec, "typ")
  expect_match(typ, "#box[p\\-value]", fixed = TRUE)
  expect_match(typ, "#box[NON\\-CR\\/NON\\-PD]", fixed = TRUE)
  # A label too long for its column may still break.
  narrow <- define_cols(spec, b, label = "p-value", width = 0.4)
  expect_no_match(render(narrow, "typ"), "#box[p\\-value]", fixed = TRUE)
})

test_that("Typst breaks no short word in titles, notes, banners and bands", {
  d <- data.frame(g = "ALT (U/L)", a = "1")
  spec <- tabular(
    d,
    titles = "Follow-up",
    footnotes = text_md("**p-value**")
  ) |>
    subgroup(by = "g") |>
    preset(pagefoot = list(left = "a/b", right = "{page}-A"))
  typ <- render(spec, "typ")
  expect_match(typ, "#box[Follow\\-up]", fixed = TRUE)
  expect_match(typ, "[#box[p\\-value]]", fixed = TRUE)
  expect_match(typ, "ALT #box[(U\\/L)]", fixed = TRUE)
  expect_match(typ, "#box[a\\/b]", fixed = TRUE)
  expect_match(typ, "#box[#counter(page).display()\\-A]", fixed = TRUE)
})

test_that("padding before a line break stays in a styled cell", {
  nb <- "\u00a0"
  ast <- tabular:::.parse_inline(text_html("<b>22.5</b><br>3.75"))
  woven <- tabular:::.ast_weave(ast, paste0("22.5", nb, "\n", nb, "3.75"))
  expect_identical(
    paste(tabular:::.leaf_text(woven@runs), collapse = ""),
    paste0("22.5", nb, "\n", nb, "3.75")
  )
  # An empty first line has no text before its break to hold the padding.
  ast <- tabular:::.parse_inline(text_html("<b>1</b><br><br>2"))
  woven <- tabular:::.ast_weave(ast, paste0("1\n", nb, "\n2"))
  expect_identical(
    paste(tabular:::.leaf_text(woven@runs), collapse = ""),
    "1\n\n2"
  )
})
