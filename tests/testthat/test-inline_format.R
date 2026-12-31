# text_md() / text_html() inline-format wrappers and the .parse_inline()
# dispatcher. Tests cover the S3-class round-trip, the input
# validators, the Markdown parser (commonmark + ^sup^ / ~sub~
# pre-processing), the HTML parser (xml2 + tag whitelist), the
# inline CSS parser, and the plain-string \n splitter.

# ---------------------------------------------------------------------
# text_md() / text_html() wrappers
# ---------------------------------------------------------------------

test_that("text_md() wraps a string with from_markdown class", {
  x <- text_md("**bold**")
  expect_s3_class(x, "from_markdown")
  expect_s3_class(x, "character")
  expect_identical(tabular:::.strip_inline_marker(unclass(x)), "**bold**")
})

test_that("text_html() wraps a string with from_html class", {
  x <- text_html("<b>bold</b>")
  expect_s3_class(x, "from_html")
  expect_s3_class(x, "character")
  expect_identical(tabular:::.strip_inline_marker(unclass(x)), "<b>bold</b>")
})

test_that("text_md() / text_html() markers survive c() concatenation", {
  # Critical contract: c("plain", text_md("**bold**")) preserves the md
  # flag via the internal marker prefix, even though c() strips the
  # S3 class.
  v <- c("Table 14.3.1", text_md("**Drug A**"), text_html("<i>x</i>"))
  expect_identical(length(v), 3L)
  # Round-trip via .parse_inline detects each element correctly:
  asts <- lapply(v, .parse_inline)
  expect_identical(asts[[1L]]@runs[[1L]]$type, "plain")
  expect_identical(asts[[2L]]@runs[[1L]]$type, "bold")
  expect_identical(asts[[3L]]@runs[[1L]]$type, "italic")
})

test_that("text_md() / text_html() reject non-character input", {
  expect_error(text_md(123), class = "tabular_error_input")
  expect_error(text_html(TRUE), class = "tabular_error_input")
})

test_that("text_md() / text_html() reject length != 1", {
  expect_error(text_md(c("a", "b")), class = "tabular_error_input")
  expect_error(text_html(character()), class = "tabular_error_input")
})

test_that("text_md() / text_html() reject NA", {
  expect_error(text_md(NA_character_), class = "tabular_error_input")
  expect_error(text_html(NA_character_), class = "tabular_error_input")
})

test_that("text_md() / text_html() accept empty string", {
  expect_s3_class(text_md(""), "from_markdown")
  expect_s3_class(text_html(""), "from_html")
})

# ---------------------------------------------------------------------
# .parse_inline() — dispatcher
# ---------------------------------------------------------------------

test_that(".parse_inline() returns an inline_ast", {
  ast <- .parse_inline("Hello")
  expect_true(is_inline_ast(ast))
})

test_that(".parse_inline() is idempotent on inline_ast input", {
  ast1 <- .parse_inline("Hello")
  ast2 <- .parse_inline(ast1)
  expect_identical(ast1, ast2)
})

test_that(".parse_inline(NULL) returns an empty inline_ast", {
  ast <- .parse_inline(NULL)
  expect_identical(length(ast@runs), 0L)
})

test_that(".parse_inline(NA) returns an empty inline_ast", {
  ast <- .parse_inline(NA_character_)
  expect_identical(length(ast@runs), 0L)
})

test_that('.parse_inline("") returns an empty inline_ast', {
  ast <- .parse_inline("")
  expect_identical(length(ast@runs), 0L)
})

test_that(".parse_inline() rejects non-scalar input", {
  expect_error(.parse_inline(c("a", "b")), class = "tabular_error_input")
  expect_error(.parse_inline(123), class = "tabular_error_input")
})

# ---------------------------------------------------------------------
# Plain-text parser
# ---------------------------------------------------------------------

test_that("plain string yields a single plain run", {
  ast <- .parse_inline("Hello world")
  expect_identical(length(ast@runs), 1L)
  expect_identical(ast@runs[[1L]]$type, "plain")
  expect_identical(ast@runs[[1L]]$text, "Hello world")
})

test_that("plain string with \\n splits into plain + newline + plain", {
  ast <- .parse_inline("line1\nline2")
  expect_identical(length(ast@runs), 3L)
  expect_identical(ast@runs[[1L]]$type, "plain")
  expect_identical(ast@runs[[1L]]$text, "line1")
  expect_identical(ast@runs[[2L]]$type, "newline")
  expect_identical(ast@runs[[3L]]$type, "plain")
  expect_identical(ast@runs[[3L]]$text, "line2")
})

test_that("multiple consecutive \\n yield multiple newline runs", {
  ast <- .parse_inline("a\n\n\nb")
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_identical(
    types,
    c("plain", "newline", "newline", "newline", "plain")
  )
})

test_that("trailing \\n still emits the newline", {
  ast <- .parse_inline("a\n")
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_identical(types, c("plain", "newline"))
})

# ---------------------------------------------------------------------
# Markdown parser
# ---------------------------------------------------------------------

test_that("text_md(**bold**) parses to a bold run", {
  ast <- .parse_inline(text_md("**bold**"))
  expect_identical(length(ast@runs), 1L)
  expect_identical(ast@runs[[1L]]$type, "bold")
  expect_identical(ast@runs[[1L]]$children[[1L]]$type, "plain")
  expect_identical(ast@runs[[1L]]$children[[1L]]$text, "bold")
})

test_that("text_md(*italic*) parses to an italic run", {
  ast <- .parse_inline(text_md("*italic*"))
  expect_identical(ast@runs[[1L]]$type, "italic")
})

test_that("text_md(`code`) parses to a code run", {
  ast <- .parse_inline(text_md("`code`"))
  expect_identical(ast@runs[[1L]]$type, "code")
})

test_that("text_md([link](url)) parses to a link run", {
  ast <- .parse_inline(text_md("see [docs](https://example.com)"))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("link", types)
  link_run <- ast@runs[[which(types == "link")[1L]]]
  expect_identical(link_run$href, "https://example.com")
})

test_that("text_md() converts ^sup^ to superscript", {
  ast <- .parse_inline(text_md("E=mc^2^"))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("sup", types)
})

test_that("text_md() converts ~sub~ to subscript", {
  ast <- .parse_inline(text_md("H~2~O"))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("sub", types)
})

test_that("text_md() passes inline HTML through (subset)", {
  ast <- .parse_inline(text_md('a <b>bold</b> b'))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("bold", types)
})

test_that("text_md() preserves a hard line break (linebreak)", {
  ast <- .parse_inline(text_md("a  \nb"))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("newline", types)
})

# ---------------------------------------------------------------------
# HTML parser
# ---------------------------------------------------------------------

test_that("text_html(<b>) parses to a bold run", {
  ast <- .parse_inline(text_html("<b>bold</b>"))
  expect_identical(ast@runs[[1L]]$type, "bold")
})

test_that("text_html(<strong>) parses to a bold run", {
  ast <- .parse_inline(text_html("<strong>bold</strong>"))
  expect_identical(ast@runs[[1L]]$type, "bold")
})

test_that("text_html(<em>) parses to an italic run", {
  ast <- .parse_inline(text_html("<em>x</em>"))
  expect_identical(ast@runs[[1L]]$type, "italic")
})

test_that("text_html(<sup>) and <sub> parse to sup / sub runs", {
  ast_sup <- .parse_inline(text_html("<sup>1</sup>"))
  ast_sub <- .parse_inline(text_html("<sub>2</sub>"))
  expect_identical(ast_sup@runs[[1L]]$type, "sup")
  expect_identical(ast_sub@runs[[1L]]$type, "sub")
})

test_that("text_html(<code>) parses to a code run", {
  ast <- .parse_inline(text_html("<code>x</code>"))
  expect_identical(ast@runs[[1L]]$type, "code")
})

test_that("text_html(<br>) parses to a newline run", {
  ast <- .parse_inline(text_html("a<br>b"))
  types <- vapply(ast@runs, function(r) r$type, character(1L))
  expect_in("newline", types)
})

test_that("a hard line break starts one new line, not two (#91)", {
  types <- function(x) {
    vapply(.parse_inline(x)@runs, function(r) r$type, character(1L))
  }
  one_break <- c("plain", "newline", "plain")
  expect_identical(types(text_md("one  \ntwo")), one_break)
  expect_identical(types(text_md("one\\\ntwo")), one_break)
  expect_identical(types(text_md("one<br/>\ntwo")), one_break)
  expect_identical(types(text_html("one<br>\ntwo")), one_break)
  # Two breaks stay two.
  expect_identical(
    types(text_html("one<br>\n<br>two")),
    c("plain", "newline", "newline", "plain")
  )
})

test_that("the space between two styled words is kept (#92)", {
  types <- function(x) {
    vapply(.parse_inline(x)@runs, function(r) r$type, character(1L))
  }
  expect_identical(types(text_md("^2^ **b**")), c("sup", "plain", "bold"))
  expect_identical(types(text_md("~2~ *i*")), c("sub", "plain", "italic"))
  expect_identical(
    types(text_html("<sup>2</sup> <b>b</b>")),
    c("sup", "plain", "bold")
  )
})

test_that("text_html(<a href=...>) parses to a link run with href", {
  ast <- .parse_inline(text_html('<a href="https://example.com">x</a>'))
  expect_identical(ast@runs[[1L]]$type, "link")
  expect_identical(ast@runs[[1L]]$href, "https://example.com")
})

test_that("text_html(<span style=...>) parses to a span run with CSS", {
  ast <- .parse_inline(text_html(
    '<span style="color: red; font-weight: bold">x</span>'
  ))
  expect_identical(ast@runs[[1L]]$type, "span")
  expect_identical(ast@runs[[1L]]$style[["color"]], "red")
  expect_identical(ast@runs[[1L]]$style[["font-weight"]], "bold")
})

test_that("text_html() unknown tags drop wrapper, keep text content", {
  ast <- .parse_inline(text_html("<blink>x</blink>"))
  expect_identical(ast@runs[[1L]]$type, "plain")
  expect_identical(ast@runs[[1L]]$text, "x")
})

# ---------------------------------------------------------------------
# Inline CSS parser (tested via the public span entry point)
# ---------------------------------------------------------------------

test_that("CSS parser handles multiple declarations", {
  ast <- .parse_inline(text_html(
    '<span style="color: red; background: yellow">x</span>'
  ))
  style <- ast@runs[[1L]]$style
  expect_identical(length(style), 2L)
  expect_identical(style[["color"]], "red")
  expect_identical(style[["background"]], "yellow")
})

test_that("CSS parser handles empty style", {
  ast <- .parse_inline(text_html('<span style="">x</span>'))
  expect_identical(length(ast@runs[[1L]]$style), 0L)
})

test_that("CSS parser handles missing style attribute", {
  ast <- .parse_inline(text_html("<span>x</span>"))
  expect_identical(length(ast@runs[[1L]]$style), 0L)
})

test_that("CSS parser handles value with embedded colon (e.g. URL)", {
  expect_warning(
    ast <- .parse_inline(text_html(
      '<span style="background: url(https://x.com/i.png)">x</span>'
    )),
    class = "tabular_warning_input"
  )
  style <- ast@runs[[1L]]$style
  expect_identical(style[["background"]], "url(https://x.com/i.png)")
})

# ---------------------------------------------------------------------
# Predicate
# ---------------------------------------------------------------------

test_that("is_inline_ast() detects inline_ast objects", {
  expect_true(is_inline_ast(.parse_inline("Hello")))
  expect_false(is_inline_ast("Hello"))
  expect_false(is_inline_ast(NULL))
  expect_false(is_inline_ast(list()))
})

# ---------------------------------------------------------------------
# inline_ast class validation
# ---------------------------------------------------------------------

test_that("inline_ast() with empty runs is valid", {
  ast <- inline_ast(runs = list())
  expect_true(is_inline_ast(ast))
})

test_that("inline_ast() rejects unknown run types", {
  expect_error(
    inline_ast(runs = list(list(type = "frobnicate", text = "x"))),
    "unknown type"
  )
})

test_that("inline_ast() rejects malformed runs (non-list or missing type)", {
  expect_error(
    inline_ast(runs = list("not_a_list")),
    "unknown type"
  )
  expect_error(
    inline_ast(runs = list(list(text = "missing type"))),
    "unknown type"
  )
})

# ---------------------------------------------------------------------
# Snapshot the canonical 25 representative strings
# ---------------------------------------------------------------------

test_that(".parse_inline snapshot suite (25 strings)", {
  cases <- list(
    plain = "Hello world",
    plain_newline = "first\nsecond",
    md_bold = text_md("**bold**"),
    md_italic = text_md("*italic*"),
    md_code = text_md("`code`"),
    md_link = text_md("[link](https://example.com)"),
    md_sup = text_md("x^2^"),
    md_sub = text_md("H~2~O"),
    md_mixed = text_md("**a** *b* `c` ^d^ ~e~"),
    md_link_title = text_md('[link](https://x.com "Title")'),
    md_inline_html = text_md('a <b>b</b> c'),
    md_hard_break = text_md("a  \nb"),
    md_empty = text_md(""),
    html_b = text_html("<b>bold</b>"),
    html_strong = text_html("<strong>bold</strong>"),
    html_em = text_html("<em>x</em>"),
    html_i = text_html("<i>x</i>"),
    html_sup = text_html("<sup>1</sup>"),
    html_sub = text_html("<sub>2</sub>"),
    html_code = text_html("<code>x</code>"),
    html_a = text_html('<a href="https://x.com">x</a>'),
    html_span = text_html('<span style="color: red">x</span>'),
    html_br = text_html("a<br/>b"),
    html_unknown = text_html("<blink>x</blink>"),
    html_empty = text_html("")
  )

  # Reduce each AST to a compact, snapshot-friendly summary: types
  # and depths. Full structure tested by individual cases above.
  summarise_ast <- function(ast) {
    types <- vapply(
      ast@runs,
      function(r) {
        if (!is.null(r$children) && length(r$children) > 0L) {
          inner <- vapply(
            r$children,
            function(c) c$type %||% "?",
            character(1L)
          )
          paste0(r$type, "(", paste(inner, collapse = ","), ")")
        } else {
          r$type
        }
      },
      character(1L)
    )
    paste(types, collapse = " | ")
  }
  summary_table <- vapply(
    cases,
    function(x) summarise_ast(.parse_inline(x)),
    character(1L)
  )
  expect_snapshot(summary_table)
})

# ---------------------------------------------------------------------
# Snapshot errors
# ---------------------------------------------------------------------

test_that(".strip_inline_marker passes non-character through", {
  expect_identical(tabular:::.strip_inline_marker(42L), 42L)
  expect_null(tabular:::.strip_inline_marker(NULL))
})

test_that(".parse_inline defensive S3 fallback parses classed-but-unmarked input", {
  # Construct a string that has the from_markdown class but no
  # marker prefix (the constructor would always add one; this
  # exercises the defensive branch).
  x <- structure("**bold**", class = c("from_markdown", "character"))
  ast <- .parse_inline(x)
  expect_identical(ast@runs[[1L]]$type, "bold")

  y <- structure("<b>bold</b>", class = c("from_html", "character"))
  ast2 <- .parse_inline(y)
  expect_identical(ast2@runs[[1L]]$type, "bold")
})

test_that(".walk_html_node ignores comment-type nodes", {
  # HTML comments parse to a comment node, type != "element"/"text".
  ast <- .parse_inline(text_html("a<!-- comment -->b"))
  texts <- vapply(
    ast@runs,
    function(r) if (!is.null(r$text)) r$text else "",
    character(1L)
  )
  expect_in("a", texts)
  expect_in("b", texts)
})

test_that(".parse_css_inline tolerates malformed declarations", {
  # Declaration without a colon should be dropped; declaration with
  # only a colon (no value) should yield an empty-string value.
  ast <- .parse_inline(text_html(
    '<span style="bad-decl; color: red; :no-key">x</span>'
  ))
  style <- ast@runs[[1L]]$style
  expect_identical(unname(style[["color"]]), "red")
})

test_that(".parse_css_inline returns empty for whitespace-only style", {
  ast <- .parse_inline(text_html('<span style="   ">x</span>'))
  expect_identical(length(ast@runs[[1L]]$style), 0L)
})

test_that(".parse_css_inline returns empty when all declarations malformed", {
  # No colons at all — every "declaration" is rejected by the
  # `length(parts) >= 2` filter; the result is empty.
  ast <- .parse_inline(text_html('<span style="bad1; bad2; bad3">x</span>'))
  expect_identical(length(ast@runs[[1L]]$style), 0L)
})

test_that("inline-format snapshot errors", {
  expect_snapshot(error = TRUE, text_md(NA_character_))
  expect_snapshot(error = TRUE, text_html(c("a", "b")))
  expect_snapshot(error = TRUE, .parse_inline(c("a", "b")))
})

test_that("<mark> and a slant or weight set by <span> reach every format", {
  df <- data.frame(a = "x")
  df$a <- list(text_html(paste0(
    "<mark>m</mark>",
    "<span style='font-style:italic;font-weight:bold'>on</span>",
    "<span style='font-style:normal'>off</span>"
  )))
  spec <- tabular(df) |> style(italic = TRUE)
  out <- function(ext) {
    f <- withr::local_tempfile(fileext = ext)
    suppressWarnings(emit(spec, f))
    paste(readLines(f, warn = FALSE), collapse = "\n")
  }
  expect_match(out(".md"), "***on***", fixed = TRUE)
  expect_match(out(".rtf"), "\\i0 off", fixed = TRUE)
  expect_match(out(".tex"), "\\textup{off}", fixed = TRUE)
  expect_match(out(".html"), "background-color: #FFFF00", ignore.case = TRUE)
})

test_that("a backslash before ^ or ~ prints the sign as typed (#100)", {
  shown <- function(x) {
    runs <- tabular:::.parse_inline(text_md(x))@runs
    vapply(
      runs,
      \(r) {
        words <- r$text %||%
          paste(vapply(r$children, \(k) k$text, ""), collapse = "")
        paste0(r$type, ":", words)
      },
      ""
    )
  }
  `%||%` <- rlang::`%||%`
  expect_identical(shown("x\\^2^"), "plain:x^2^")
  expect_identical(shown("H\\~2~O"), "plain:H~2~O")
  expect_identical(shown("\\~\\~x\\~\\~"), "plain:~~x~~")
  # Raised and lowered text still works, also with an escaped sign inside and
  # after a printed backslash.
  expect_identical(shown("x^2^"), c("plain:x", "sup:2"))
  expect_identical(shown("H~2~O"), c("plain:H", "sub:2", "plain:O"))
  expect_identical(shown("x^a\\^b^"), c("plain:x", "sup:a^b"))
  expect_identical(shown("a\\\\^2^"), c("plain:a\\", "sup:2"))
})
