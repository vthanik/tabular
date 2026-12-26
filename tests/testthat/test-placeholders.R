# Tests for `{name}` in typed text (R/placeholders.R).

test_that("only the values handed over are filled in, once", {
  fill <- function(.text, ...) tabular:::.fill_text(.text, list(...))
  expect_identical(fill("Safety Population"), "Safety Population")
  expect_identical(
    fill("{a}-{b}\n37\u00b0C", a = "1", b = 2L),
    "1-2\n37\u00b0C"
  )
  expect_identical(fill("{{x}} a{{b }}", x = 9), "{x} a{b }")
  expect_identical(fill("{{{x}}}", x = 9), "{9}")
  expect_identical(
    fill("N={n}", n = "{stop('ran')} \\1 {{"),
    "N={stop('ran')} \\1 {{"
  )
  expect_identical(
    fill(c(first = "{a}", lit = "plain", na = NA), a = 5),
    c(first = "5", lit = "plain", na = NA)
  )
  expect_identical(fill(character()), character())
  expect_identical(
    tabular:::.fill_text("{a} {page}", list(a = 1), "page"),
    "1 {page}"
  )
})

test_that("values print in full and as their labels", {
  fill <- function(v) tabular:::.fill_text("{v}", list(v = v))
  expect_identical(fill(100000), "100000")
  expect_identical(fill(1234567.891), "1234567.891")
  expect_identical(fill(NA), "NA")
  expect_identical(fill(factor("High", c("Low", "High"))), "High")
  expect_identical(fill(as.Date("2026-05-22")), "2026-05-22")
  expect_error(fill(1:2), class = "tabular_error_input")
  expect_error(fill(list(1)), class = "tabular_error_input")
})

test_that("a value cannot add markup to text_md() or text_html() text", {
  text <- function(x, v) {
    tabular:::.ast_flatten_text(
      tabular:::.parse_inline(tabular:::.fill_text(x, list(v = v)))
    )
  }
  for (v in c("<b>x</b>", "a*b*c", "< 65", "x^2^ & [y](z)", "&lt;", "`{{")) {
    expect_identical(text(text_html("<i>Age</i> {v}"), v), paste("Age", v))
    expect_identical(text(text_md("*Age* {v}"), v), paste("Age", v))
  }
})

test_that("every verb rejects a name, code or a single brace in its text", {
  ran <- FALSE
  n <- c(placebo = 86)
  df <- data.frame(x = 1, g = "a")
  spec <- tabular(df)
  plots <- list(\() plot(1), \() plot(2))
  verbs <- list(
    \(x) tabular(df, titles = c("ok", x)),
    \(x) tabular(df, footnotes = x),
    \(x) tabular(df, empty_text = x),
    \(x) define_cols(spec, x, label = x),
    \(x) footnote(spec, x),
    \(x) spanners(spec, !!x := "x"),
    \(x) subgroup(spec, "g", label = x),
    \(x) preset(spec, pagehead = list(left = x)),
    \(x) preset(spec, empty_text = x),
    \(x) figure(\() plot(1), titles = x),
    \(x) figure(plots, footnotes = x, meta = data.frame(a = 1:2))
  )
  for (verb in verbs) {
    for (x in c("N={n['placebo']}", "{n}", "{ran <<- TRUE}", "{}")) {
      expect_error(verb(x), class = "tabular_error_input")
      expect_error(verb(text_md(x)), class = "tabular_error_input")
      expect_error(verb(text_html(x)), class = "tabular_error_input")
    }
    expect_no_error(verb("a {{b}}"))
  }
  expect_error(tabular(df, titles = "a{b"), class = "tabular_error_input")
  expect_error(tabular(df, titles = "a}b"), class = "tabular_error_input")
  expect_false(ran)
  # Data cells are never read for braces.
  expect_no_error(as_grid(tabular(data.frame(x = "{stop('ran')}"))))
})

test_that("the messages say what to do instead", {
  df <- data.frame(x = 1)
  plots <- list(\() plot(1), \() plot(2))
  expect_snapshot(error = TRUE, tabular(df, titles = "N={n['placebo']}"))
  expect_snapshot(
    error = TRUE,
    figure(
      plots,
      titles = "{amr}",
      meta = data.frame(arm = c("A", "B"), n = 1)
    )
  )
})

test_that("one text marked by another package's md() or html() keeps its mark", {
  # The classes that other table packages give marked text.
  md <- structure("**A** b", class = "from_markdown")
  html <- structure("<b>A</b> b", html = TRUE, class = c("html", "character"))
  shown <- function(spec) {
    paste(
      readLines(emit(spec, withr::local_tempfile(fileext = ".md"))),
      collapse = "\n"
    )
  }
  df <- data.frame(x = "1", y = "2")
  for (text in list(md, html)) {
    specs <- list(
      title = tabular(df, titles = text),
      footnote = tabular(df, footnotes = text),
      note = footnote(tabular(df), text),
      label = define_cols(tabular(df), x, label = text),
      named = define_cols(
        tabular(df),
        label = structure(text, names = "x")
      ),
      subgroup = subgroup(tabular(df), "x", label = text)
    )
    for (where in names(specs)) {
      expect_match(
        shown(specs[[where]]),
        "**A** b",
        fixed = TRUE,
        info = where
      )
    }
  }
})
