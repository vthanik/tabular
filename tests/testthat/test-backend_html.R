# Too slow for the time limit on CRAN; GitHub checks it on every change.
skip_on_cran()

# backend_html() — self-contained HTML backend.
#
# The backend self-registers at package-load time, so every test
# here can rely on `tabular:::.has_backend("html")` returning TRUE
# without setup.

# ---------------------------------------------------------------------
# Registry wiring
# ---------------------------------------------------------------------

test_that("html backend is registered at package load", {
  expect_true(tabular:::.has_backend("html"))
})

# ---------------------------------------------------------------------
# End-to-end via emit()
# ---------------------------------------------------------------------

test_that("emit(.html) writes a non-empty self-contained .html file", {
  spec <- tabular(
    data.frame(x = c(1L, 2L), y = c("a", "b")),
    titles = "T",
    footnotes = "F"
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  expect_gt(length(lines), 0L)
  expect_true(any(grepl("^<!DOCTYPE html>", lines)))
  expect_true(any(grepl("<style>", lines, fixed = TRUE)))
  expect_true(any(grepl(
    "<p class=\"tabular-title\">T</p>",
    lines,
    fixed = TRUE
  )))
  expect_true(any(grepl("<table class=\"tabular-table\"", lines)))
  expect_true(any(grepl(
    "<p class=\"tabular-footnote\">F</p>",
    lines,
    fixed = TRUE
  )))
})

test_that("emit(.htm) alias resolves to the html backend", {
  spec <- tabular(data.frame(x = 1L), titles = "T")
  out <- withr::local_tempfile(fileext = ".htm")
  emit(spec, out)
  expect_true(file.exists(out))
  expect_true(any(grepl(
    "<table class=\"tabular-table\"",
    readLines(out)
  )))
})

test_that("emit(.html) renders cdisc_saf_demo golden pipeline end to end", {
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics", "Safety Population"),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Low Dose\nN=96",
        drug_100 = "High Dose\nN=72",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl(">Demographics<", lines, fixed = TRUE)))
  expect_true(any(grepl("Placebo<br/>N=86", lines, fixed = TRUE)))
  expect_true(any(grepl(">Source: ADSL.<", lines, fixed = TRUE)))
})

# ---------------------------------------------------------------------
# Title + footnote blocks
# ---------------------------------------------------------------------

test_that("titles render as <p class=\"tabular-title\"> preserving order", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = c("First", "Second", "Third")
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  headings <- lines[grepl(
    "<p class=\"tabular-title\">",
    lines,
    fixed = TRUE
  )]
  expect_identical(
    headings,
    c(
      "<p class=\"tabular-title\">First</p>",
      "<p class=\"tabular-title\">Second</p>",
      "<p class=\"tabular-title\">Third</p>"
    )
  )
  # Titles must NOT be headings: multiple <h1> per table inherits the
  # host's heading margins (inflating the gaps) and pollutes pkgdown's
  # page outline.
  expect_no_match(paste(lines, collapse = "\n"), "<h1", fixed = TRUE)
})

test_that(".tabular-doc pins font-size + tight line-height so host metrics don't inflate gaps", {
  # Without a base font-size / line-height on the container, the title
  # pad spacers and body rows inherit pkgdown / Bootstrap's 16px / 1.65,
  # blowing out every gap between title lines, around footnotes, and
  # between rows. The container pins the table scale instead.
  spec <- tabular(data.frame(x = 1L), titles = "T")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # `.tabular-doc` collapses to the scope id (`#tabular-<hash>`) in the
  # emitted, scoped stylesheet.
  expect_match(
    txt,
    "#tabular-[0-9a-f]+ \\{[^}]*font-size:\\s*10pt;\\s*line-height:\\s*1\\.3;",
    perl = TRUE
  )
  expect_match(
    txt,
    ".tabular-pad { margin: 0; line-height: 1; }",
    fixed = TRUE
  )
})

test_that("title block is a semantic <figcaption> with engine-driven pad spacers", {
  # Titles ride a real `<figcaption>` (a caption, not a heading, so
  # pkgdown's "On this page" outline stays clean) and footnotes sit
  # after the table but inside the same `<figure>` -- the gt / tinytable
  # model. The title-to-table gap is NOT a backend-invented margin: the
  # caption adds no spacing of its own, and the blank line is the
  # engine's `title_to_body` count, rendered by a `<p class="tabular-pad">`
  # spacer that shows identically on screen and paper (one source of
  # truth).
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Caption line",
    footnotes = "Foot"
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out, warn = FALSE)
  txt <- paste(lines, collapse = "\n")

  # Semantic figure / figcaption wrapper (not a <div>).
  expect_match(txt, "<figure class=\"tabular-content\">", fixed = TRUE)
  expect_match(txt, "<figcaption class=\"tabular-caption\">", fixed = TRUE)
  expect_match(txt, "</figcaption>", fixed = TRUE)
  expect_no_match(txt, "<div class=\"tabular-content\">", fixed = TRUE)

  # Title sits inside the figcaption; footnote sits outside it but
  # inside the figure (figcaption opens before the title, closes
  # before the footnote, figure closes last).
  i_fig <- grep("<figure class=\"tabular-content\">", lines, fixed = TRUE)
  i_cap_open <- grep(
    "<figcaption class=\"tabular-caption\">",
    lines,
    fixed = TRUE
  )
  i_title <- grep(
    "<p class=\"tabular-title\">Caption line</p>",
    lines,
    fixed = TRUE
  )
  i_cap_close <- grep("</figcaption>", lines, fixed = TRUE)
  i_foot <- grep(
    "<p class=\"tabular-footnote\">Foot</p>",
    lines,
    fixed = TRUE
  )
  i_fig_close <- tail(grep("^</figure>", lines), 1L)
  expect_true(i_fig < i_cap_open)
  expect_true(i_cap_open < i_title && i_title < i_cap_close)
  expect_true(i_cap_close < i_foot && i_foot < i_fig_close)

  # The engine-driven blank-line spacer renders (NOT display:none) -- the
  # title-to-table gap follows the spec, not a hardcoded margin.
  expect_match(txt, "<p class=\"tabular-pad\">", fixed = TRUE)
  expect_match(
    txt,
    ".tabular-pad { margin: 0; line-height: 1; }",
    fixed = TRUE
  )
  expect_no_match(
    txt,
    ".tabular-pad { margin: 0; line-height: 1; display: none; }",
    fixed = TRUE
  )
  # The caption itself contributes no fixed gap (no hardcoded margin).
  expect_match(
    txt,
    ".tabular-caption { margin: 0; padding: 0; color: inherit; }",
    fixed = TRUE
  )
})

test_that("footnotes render as <p class=\"tabular-footnote\">", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = c("Foot A", "Foot B")
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl(
    "<p class=\"tabular-footnote\">Foot A</p>",
    lines,
    fixed = TRUE
  )))
  expect_true(any(grepl(
    "<p class=\"tabular-footnote\">Foot B</p>",
    lines,
    fixed = TRUE
  )))
})

test_that("no titles -> no .tabular-title; no footnotes -> no .tabular-footnote", {
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  expect_false(any(grepl(
    "<p class=\"tabular-title\">",
    lines,
    fixed = TRUE
  )))
  # `tabular-footnote` appears in the inlined <style> block; the
  # absence we care about is the actual <p ... tabular-footnote> tag.
  expect_false(any(grepl(
    "<p class=\"tabular-footnote\">",
    lines,
    fixed = TRUE
  )))
})

# ---------------------------------------------------------------------
# Inline AST rendering (text_md() / text_html() input)
# ---------------------------------------------------------------------

test_that("bold / italic / code marks map to <strong> / <em> / <code>", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = c(
      text_md("**Bold title**"),
      text_md("*italic title*"),
      text_md("`code title`")
    )
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl("<strong>Bold title</strong>", txt, fixed = TRUE))
  expect_true(grepl("<em>italic title</em>", txt, fixed = TRUE))
  expect_true(grepl("<code>code title</code>", txt, fixed = TRUE))
})

test_that("superscript / subscript / link map to <sup> / <sub> / <a href>", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = c(
      text_md("^a^ Marker"),
      text_md("~sub~ Marker"),
      text_md("[link](https://example.com)")
    )
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl("<sup>a</sup>", txt, fixed = TRUE))
  expect_true(grepl("<sub>sub</sub>", txt, fixed = TRUE))
  expect_true(grepl(
    "<a href=\"https://example.com\">link</a>",
    txt,
    fixed = TRUE
  ))
})

test_that("embedded \\n in cell text becomes <br/>", {
  spec <- tabular(
    data.frame(x = "line1\nline2"),
    titles = "T"
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl("line1<br/>line2", txt, fixed = TRUE))
})

# ---------------------------------------------------------------------
# HTML escaping
# ---------------------------------------------------------------------

test_that(".html_escape_cell HTML-escapes and converts \\n / \\r\\n to <br/>", {
  expect_identical(tabular:::.html_escape_cell("a\nb"), "a<br/>b")
  expect_identical(tabular:::.html_escape_cell("a\r\nb"), "a<br/>b")
  expect_identical(tabular:::.html_escape_cell("<&>"), "&lt;&amp;&gt;")
  expect_identical(tabular:::.html_escape_cell(NA_character_), "")
  expect_identical(tabular:::.html_escape_cell(NULL), "")
  expect_identical(tabular:::.html_escape_cell(character()), "")
})

test_that(".html_escape handles &, <, >, \", ' and NA / NULL", {
  expect_identical(tabular:::.html_escape("a & b"), "a &amp; b")
  expect_identical(tabular:::.html_escape("<x>"), "&lt;x&gt;")
  expect_identical(tabular:::.html_escape("\"q\""), "&quot;q&quot;")
  expect_identical(tabular:::.html_escape("'apos'"), "&#39;apos&#39;")
  expect_identical(tabular:::.html_escape(NA_character_), "")
  expect_identical(tabular:::.html_escape(NULL), "")
  expect_identical(tabular:::.html_escape(character()), "")
})

test_that("ampersand and angle brackets in cells escape into entities", {
  spec <- tabular(data.frame(x = "a & <b>"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl("a &amp; &lt;b&gt;", txt, fixed = TRUE))
  expect_false(grepl(">a & <b><", txt, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Alignment classes
# ---------------------------------------------------------------------

test_that("alignment classes map every align value to its CSS class", {
  expect_identical(tabular:::.html_align_class("left"), "text-left")
  expect_identical(tabular:::.html_align_class("center"), "text-center")
  expect_identical(tabular:::.html_align_class("right"), "text-right")
  expect_identical(tabular:::.html_align_class("decimal"), "text-center")
  expect_identical(tabular:::.html_align_class(NA_character_), "")
  expect_identical(tabular:::.html_align_class(NULL), "")
  expect_identical(tabular:::.html_align_class("garbage"), "")
})

test_that("col_spec align surfaces as a CSS class on body cells", {
  spec <- tabular(data.frame(L = "x", C = "x", R = "x", D = "x")) |>
    define_cols(L, align = "left") |>
    define_cols(C, align = "center") |>
    define_cols(R, align = "right") |>
    define_cols(D, align = "decimal")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # The single body row is also the last, so its cells additionally
  # carry the SSOT bottomrule style; match the alignment class loosely.
  expect_match(txt, "<td class=\"text-left\"[^>]*>x</td>")
  # `text-center` covers both center + decimal (decimal centres now).
  expect_match(txt, "<td class=\"text-center\"[^>]*>x</td>")
  expect_match(txt, "<td class=\"text-right\"[^>]*>x</td>")
})

test_that("body alignment classes carry a specificity-bumped td override (effective)", {
  # Regression: the baseline rule `.tabular-table td { text-align:left }`
  # has specificity (0,1,1), outranking the plain `.text-center` class
  # (0,1,0). Without a prefixed `.tabular-table td.text-center` override
  # the per-cell alignment class is emitted but DEFEATED -- every body
  # cell (decimal / centre / right) silently renders left. The override
  # lifts specificity to (0,2,1) so the class actually wins.
  spec <- tabular(data.frame(label = "x", val = "1.5")) |>
    define_cols(val, align = "decimal")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-table td.text-center { text-align: center; }",
    fixed = TRUE
  )
  expect_match(
    txt,
    ".tabular-table td.text-right { text-align: right; }",
    fixed = TRUE
  )
  expect_match(
    txt,
    ".tabular-table td.text-left { text-align: left; }",
    fixed = TRUE
  )
  # The decimal value cell carries the centre class that the override
  # now makes effective.
  expect_match(txt, "<td class=\"text-center tabular-value\"[^>]*>")
})

# ---------------------------------------------------------------------
# Column widths (<colgroup>)
# ---------------------------------------------------------------------

test_that(".html_colgroup emits one <col> per visible column with resolved widths", {
  cols <- list(
    a = tabular:::.col_spec_class(width = 1.5, width_user = 1.5),
    b = tabular:::.col_spec_class(width = 2.25, width_user = 2.25),
    c = tabular:::.col_spec_class(width = 0.75, width_user = 0.75)
  )
  out <- tabular:::.html_colgroup(c("a", "b", "c"), cols)
  expect_identical(out[[1L]], "<colgroup>")
  expect_identical(out[[length(out)]], "</colgroup>")
  expect_identical(out[[2L]], "<col style=\"width:1.500000in\"/>")
  expect_identical(out[[3L]], "<col style=\"width:2.250000in\"/>")
  expect_identical(out[[4L]], "<col style=\"width:0.750000in\"/>")
})

test_that(".html_colgroup emits a bare <col/> for columns with no col_spec entry", {
  # Defensive path — a visible column without an engine-resolved
  # col_spec (e.g. backend called outside the engine pipeline)
  # still gets a <col/> so the child count matches the visible-
  # column count for any CSS nth-child targeting.
  cols <- list(
    a = tabular:::.col_spec_class(width = 1.5, width_user = 1.5),
    c = tabular:::.col_spec_class(width = 2.0, width_user = 2.0)
  )
  out <- tabular:::.html_colgroup(c("a", "b", "c"), cols)
  expect_length(out, 5L)
  expect_identical(out[[2L]], "<col style=\"width:1.500000in\"/>")
  expect_identical(out[[3L]], "<col/>")
  expect_identical(out[[4L]], "<col style=\"width:2.000000in\"/>")
})

test_that(".html_colgroup returns character(0) when no column has a numeric width", {
  # Empty cols (e.g. no col_specs declared and engine resolution
  # skipped — defensive).
  expect_identical(
    tabular:::.html_colgroup(c("a", "b"), list()),
    character()
  )
})

test_that("HTML colgroup omits widths when the user wrote none (gt-style auto)", {
  # Per the gt convention: HTML only emits widths the user
  # explicitly set via `define_cols(width = ...)`. With no widths
  # set, no `<colgroup>` ships -- the browser auto-sizes columns
  # from cell content, and cells wrap responsively when the
  # viewport narrows. This is the "responsive by default"
  # guarantee that fixed the viewer-pane-not-reactive bug.
  spec <- tabular(data.frame(x = "x", y = "y"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # No colgroup at all -- engine-computed widths must not leak.
  expect_no_match(txt, "<colgroup>", fixed = TRUE)
  expect_no_match(txt, "<col style=\"width:", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Table width — HTML is unconditionally responsive
# ---------------------------------------------------------------------

test_that(".html_table_open_tag emits a width-less table (content-fitted, centred) regardless of widths or width_mode", {
  # gt / flextable model: the table carries NO inline width and is
  # centred via `.tabular-table { margin: 0 auto }` inside a
  # `fit-content` wrapper. width_mode is paper-backend-only.
  for (mode in c("content", "window", "fixed")) {
    ps <- tabular:::preset_spec(width_mode = mode)
    for (col_specs in list(
      list(
        tabular:::.col_spec_class(width = 1.5),
        tabular:::.col_spec_class(width = 2.25)
      ),
      list(
        tabular:::.col_spec_class(width = "40%"),
        tabular:::.col_spec_class(width = "60%")
      ),
      list(NULL, NULL)
    )) {
      tag <- tabular:::.html_table_open_tag(col_specs, ps)
      expect_identical(
        tag,
        "<table class=\"tabular-table\">",
        info = sprintf("mode = %s", mode)
      )
    }
  }
})

test_that("non-inch unit column widths pass through as CSS (end-to-end)", {
  # HTML is unconditionally responsive: a CSS unit width (cm / pt / px)
  # rides straight into <col style="width:..."> without inch conversion.
  spec <- tabular(data.frame(a = "x", b = "y")) |>
    define_cols(a, width = "2cm") |>
    define_cols(b, width = "3cm")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(html, "<col style=\"width:2cm\"/>", fixed = TRUE)
  expect_match(html, "<col style=\"width:3cm\"/>", fixed = TRUE)
})

test_that("a valign surfaces as CSS vertical-align (end-to-end)", {
  spec <- tabular(data.frame(a = c("x", "y"))) |>
    style(cols = a, valign = "top") |>
    style(cols = a, part = "header", valign = "top")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(html, "vertical-align: top", fixed = TRUE)
})

test_that("each <table> is wrapped in <div class=\"tabular-table-wrap\">", {
  spec <- tabular(data.frame(x = c(1L, 2L), y = c("a", "b")))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  # one wrap open + one wrap close immediately surrounding the
  # single panel `<table>`.
  expect_identical(
    length(grep("<div class=\"tabular-table-wrap\">", lines, fixed = TRUE)),
    1L
  )
  # wrap closes match wrap opens (single panel here).
  txt <- paste(lines, collapse = "\n")
  opens <- length(gregexpr(
    "<div class=\"tabular-table-wrap\">",
    txt,
    fixed = TRUE
  )[[1L]])
  closes <- length(gregexpr(
    "</table>\n</div>",
    txt,
    fixed = TRUE
  )[[1L]])
  expect_identical(opens, closes)
})

test_that("horizontal panels collapse to one scroll wrapper on HTML (continuous)", {
  d <- data.frame(
    grp = c("a", "b"),
    c1 = 1:2,
    c2 = 3:4,
    c3 = 5:6,
    c4 = 7:8
  )
  spec <- tabular(d) |>
    row_groups(by = "grp") |>
    paginate(panels = 2L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  # HTML has no page width, so the panels collapse to ONE table inside
  # ONE scroll wrapper (the browser scrolls if too wide).
  expect_identical(
    length(grep("<div class=\"tabular-table-wrap\">", lines, fixed = TRUE)),
    1L
  )
})

test_that("default preset emits a width-less content-fitted <table> end-to-end", {
  # gt / flextable model: the table carries no inline width and is
  # centred by the wrapper, regardless of preset @width_mode or any
  # per-column widths. width_mode drives paper backends only.
  spec <- tabular(
    cdisc_saf_demo,
    titles = "Demographics",
    footnotes = "Source: ADSL."
  ) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Low Dose\nN=96",
        drug_100 = "High Dose\nN=72",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    "<table class=\"tabular-table\">",
    fixed = TRUE
  )
  # No inline width style of any kind rides on the <table> itself.
  expect_no_match(
    txt,
    "<table class=\"tabular-table\" style=",
    fixed = TRUE
  )
})

test_that("width_mode = 'window' preserves the width-less table emit", {
  # width_mode is paper-backend-only; "window" doesn't change HTML
  # behaviour (table is always content-fitted and centred).
  spec <- tabular(
    data.frame(x = c(1L, 2L), y = c("a", "b"))
  ) |>
    preset(width_mode = "window")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    "<table class=\"tabular-table\">",
    fixed = TRUE
  )
})

test_that(".tabular-table CSS centres content-fitted tables and renders at preset@font_size", {
  # Default preset: font_size = 9pt. The CSS emits pt-units (not
  # rem / em / %) so the rendered cell width matches what the
  # engine's AFM measurement assumed — `<col>` widths land within
  # a pixel of the actual content box.
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }",
    fixed = TRUE
  )
})

test_that(".tabular-table font-size tracks preset(font_size = N)", {
  spec <- tabular(data.frame(x = 1L)) |>
    preset(font_size = 12)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-table { border-collapse: collapse; font-size: 12pt; margin: 0 auto; }",
    fixed = TRUE
  )
})

test_that(".tabular-title + .tabular-footnote also render at preset@font_size", {
  # Title / footnote share the body's pt size so the preview reads
  # at submission-grade consistency (canonical: title bold, footnote
  # plain, both same pt as body).
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }",
    fixed = TRUE
  )
  expect_match(
    txt,
    ".tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }",
    fixed = TRUE
  )
})

test_that("preset(font_size = N) cascades to title + footnote rules too", {
  spec <- tabular(data.frame(x = 1L)) |>
    preset(font_size = 12)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-title { font-size: 12pt; font-weight: 600; text-align: center; margin: 0; }",
    fixed = TRUE
  )
  expect_match(
    txt,
    ".tabular-footnote { font-size: 12pt; color: #495057; margin: 0; }",
    fixed = TRUE
  )
})

test_that("body content sits inside a single <figure class=\"tabular-content\"> wrapper", {
  # title + table(s) + footnote share one centred container so the
  # footnote aligns with the table's left edge instead of the page
  # gutter.
  spec <- tabular(
    data.frame(x = 1L),
    titles = "T",
    footnotes = "F"
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  # Exactly one wrapper open (no `--window` modifier at the default
  # `width_mode = "content"`).
  expect_identical(
    length(grep("<figure class=\"tabular-content\">", lines, fixed = TRUE)),
    1L
  )
  # Wrapper open precedes the title; wrapper close follows the
  # footnote. Both inside the document body.
  i_open <- grep("<figure class=\"tabular-content\">", lines, fixed = TRUE)
  i_title <- grep("<p class=\"tabular-title\">T</p>", lines, fixed = TRUE)
  i_foot <- grep("<p class=\"tabular-footnote\">F</p>", lines, fixed = TRUE)
  i_close <- tail(grep("^</figure>", lines), 1L)
  expect_true(i_open < i_title)
  expect_true(i_title < i_foot)
  expect_true(i_foot < i_close)
})

test_that("preset(width_mode = 'window') leaves the wrapper at the base .tabular-content (HTML always responsive)", {
  # width_mode is paper-backend-only; on HTML the wrapper is
  # always `.tabular-content` (which itself fills 100% width).
  # The `--window` modifier class no longer exists.
  spec <- tabular(data.frame(x = 1L)) |>
    preset(width_mode = "window")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(txt, "<figure class=\"tabular-content\">", fixed = TRUE)
  expect_no_match(
    txt,
    "<figure class=\"tabular-content tabular-content--window\">",
    perl = TRUE
  )
})

test_that(".tabular-content CSS rule is content-fitted and centred (gt / flextable model)", {
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    ".tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }",
    fixed = TRUE
  )
  # The legacy always-100% rule and the --window modifier are gone.
  expect_no_match(txt, ".tabular-content { width: 100%; }", fixed = TRUE)
  expect_no_match(txt, ".tabular-content--window", perl = TRUE)
})

test_that("HTML emits Bootstrap 5 neutralisation so pkgdown's class=\"table\" cannot bleed", {
  # pkgdown injects class="table" onto every <table>; Bootstrap's .table
  # rules add per-row borders, box-shadow bg, and width:100%. The scoped
  # stylesheet must zero the --bs-table-* vars + the blanket cell border /
  # box-shadow and pin width:auto so tabular's clinical look survives.
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(
    txt,
    "\\.tabular-table \\{ --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; \\}",
    perl = TRUE
  )
  expect_match(
    txt,
    "\\.tabular-table > :not\\(caption\\) > \\* > \\* \\{ border-bottom-width: 0; box-shadow: none; \\}",
    perl = TRUE
  )
})

test_that("empty-input emit still wraps content in .tabular-content", {
  # Zero-row data emits exactly one wrapper too — `total > 0` here
  # because a one-page empty table is still a page, but the wrapper
  # invariant must hold across both the early-return path and the
  # populated path.
  spec <- tabular(
    data.frame(x = integer()),
    titles = "T",
    footnotes = "F"
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  expect_identical(
    length(grep("<figure class=\"tabular-content\">", lines, fixed = TRUE)),
    1L
  )
})

test_that(".tabular-table-wrap CSS is present and resets under @media print", {
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # Screen rule: horizontal scroll fallback for narrow viewports.
  # Margin matches `.tabular-title`'s `.2rem` so the title-pad gap is
  # symmetric above and below the pad (variant α).
  expect_match(
    txt,
    ".tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }",
    fixed = TRUE
  )
  # Print rule: reset to visible overflow so paper output is
  # untouched by the screen-only scroll behaviour.
  expect_match(
    txt,
    ".tabular-table-wrap { overflow-x: visible; margin: 0; }",
    fixed = TRUE
  )
})

test_that("LaTeX / RTF / DOCX widths agree byte-for-byte; HTML is responsive (no inches)", {
  # Engine-resolved widths render identically across the three
  # PAPER backends (LaTeX / RTF / DOCX). HTML opts out of the
  # inch-width path entirely per the gt convention -- it's
  # unconditionally responsive (no `<col style="width:Xin">`,
  # no `<table style="width:Yin">`). HTML's responsive emit is
  # asserted separately by `'HTML <table> is always width:100%'`
  # and `'HTML colgroup omits widths when user wrote none'`.
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics", "Safety Population"),
    footnotes = "Source: ADSL."
  ) |>
    preset(orientation = "portrait") |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Low Dose\nN=96",
        drug_100 = "High Dose\nN=72",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable")
  html_file <- withr::local_tempfile(fileext = ".html")
  tex_file <- withr::local_tempfile(fileext = ".tex")
  rtf_file <- withr::local_tempfile(fileext = ".rtf")
  docx_file <- withr::local_tempfile(fileext = ".docx")
  # This wide demographics table overflows the portrait page under
  # content mode (no shrink); the overflow warning is incidental to
  # the cross-backend output checks below.
  suppressWarnings({
    emit(spec, html_file)
    emit(spec, tex_file)
    emit(spec, rtf_file)
    emit(spec, docx_file)
  })

  html_txt <- paste(readLines(html_file), collapse = "\n")
  tex_txt <- paste(readLines(tex_file), collapse = "\n")
  rtf_txt <- paste(readLines(rtf_file), collapse = "\n")
  docx_td <- withr::local_tempdir()
  utils::unzip(docx_file, files = "word/document.xml", exdir = docx_td)
  docx_txt <- paste(
    readLines(file.path(docx_td, "word/document.xml")),
    collapse = "\n"
  )

  # HTML: responsive, no inch widths anywhere.
  expect_no_match(
    html_txt,
    "<col style=\"width:[0-9.]+in\"/>",
    perl = TRUE
  )
  expect_no_match(
    html_txt,
    "<table[^>]*style=\"width:[0-9.]+in\"",
    perl = TRUE
  )

  # Paper-backend parity (LaTeX float vs RTF/DOCX twips).
  tex_in <- as.numeric(regmatches(
    tex_txt,
    gregexpr("(?<=wd=)[0-9.]+(?=in\\])", tex_txt, perl = TRUE)
  )[[1L]])
  rtf_cellx <- as.integer(regmatches(
    rtf_txt,
    gregexpr("(?<=\\\\cellx)[0-9]+", rtf_txt, perl = TRUE)
  )[[1L]])
  ncol_vis <- length(tex_in)
  rtf_in <- diff(c(0L, rtf_cellx[seq_len(ncol_vis)])) / 1440
  docx_tw <- as.integer(regmatches(
    docx_txt,
    gregexpr("(?<=<w:gridCol w:w=\")[0-9]+(?=\"/>)", docx_txt, perl = TRUE)
  )[[1L]])
  docx_in <- docx_tw / 1440

  expect_gt(length(tex_in), 0L)
  # RTF and DOCX both snap to integer twips at cumulative
  # boundaries so they are byte-for-byte identical as twip vectors.
  expect_identical(round(rtf_in * 1440), round(docx_in * 1440))
  # LaTeX `wd` is the CONTENT width: tabularray adds leftsep + rightsep
  # (0.14944in default) outside it, so the rendered LaTeX column total
  # (wd + sep) agrees with the RTF/DOCX total cell width to twip
  # granularity. (Asserting wd == docx_in directly would re-encode the
  # bug where the LaTeX table ran sep-per-column wider than the page.)
  sep_in <- 10.8 / 72.27
  expect_true(all(abs((tex_in + sep_in) - docx_in) <= 1 / 1440))
})

# ---------------------------------------------------------------------
# Multi-level headers (real HTML colspan)
# ---------------------------------------------------------------------

test_that("header band labels emit as <th colspan=\"N\"> above the column-labels row", {
  spec <- tabular(
    data.frame(
      grp = "x",
      placebo = "1",
      active_low = "2",
      active_high = "3"
    )
  ) |>
    spanners("Treatment Arm" = c("placebo", "active_low", "active_high"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # The band covers the 3 arm columns, which end at the last column, so
  # it carries the flush-right edge modifier (its underline runs to the
  # table edge rather than being inset there).
  expect_true(grepl(
    "<th colspan=\"3\" class=\"tabular-band tabular-band-flush-right\"[^>]*>Treatment Arm</th>",
    txt
  ))
  # The leftmost unbanded column emits an empty <th colspan="1">.
  expect_true(grepl("<th colspan=\"1\"[^>]*></th>", txt))
  # Band row must come before the column-labels row (look for `grp`
  # column label coming after the band line).
  band_pos <- regexpr("Treatment Arm", txt, fixed = TRUE)
  label_pos <- regexpr(">grp<", txt, fixed = TRUE)
  expect_lt(band_pos, label_pos)
})

test_that(".group_contiguous_runs preserves order and handles NA", {
  out <- tabular:::.group_contiguous_runs(c("A", "A", NA, NA, "B"))
  expect_length(out, 3L)
  expect_identical(out[[1L]], list(value = "A", length = 2L))
  expect_true(is.na(out[[2L]]$value))
  expect_identical(out[[2L]]$length, 2L)
  expect_identical(out[[3L]], list(value = "B", length = 1L))
})

test_that(".group_contiguous_runs handles single-element and empty inputs", {
  expect_identical(tabular:::.group_contiguous_runs(character()), list())
  expect_identical(
    tabular:::.group_contiguous_runs("only"),
    list(list(value = "only", length = 1L))
  )
})

# ---------------------------------------------------------------------
# Pagination
# ---------------------------------------------------------------------

test_that("multi-page emit produces a single continuous table with print-only page-break rows", {
  d <- data.frame(
    grp = rep(letters[1:6], each = 4L),
    x = seq_len(24L)
  )
  spec <- tabular(d) |>
    row_groups(by = "grp") |>
    paginate(keep_together = "grp") |>
    preset(font_size = 24L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  txt <- paste(lines, collapse = "\n")
  # Exactly one continuous <table> / <thead> / <tbody>. Per gt
  # convention, no <colgroup> is emitted when the user wrote no
  # per-column widths (browser auto-sizes responsively).
  expect_identical(
    length(grep("<table class=\"tabular-table\"", lines)),
    1L
  )
  expect_identical(
    length(grep("<colgroup>", lines, fixed = TRUE)),
    0L
  )
  expect_identical(length(grep("<thead>", lines, fixed = TRUE)), 1L)
  expect_identical(length(grep("<tbody>", lines, fixed = TRUE)), 1L)
  # One or more invisible page-break rows between vertical pages.
  break_rows <- length(grep(
    "<tr class=\"tabular-page-break-row\"",
    lines,
    fixed = TRUE
  ))
  expect_gt(break_rows, 0L)
  # No per-page section wrappers, no <hr> separator, no page-N comment.
  expect_false(any(grepl(
    "<section class=\"tabular-page\">",
    lines,
    fixed = TRUE
  )))
  expect_false(grepl(
    "<hr class=\"tabular-page-break\"/>",
    txt,
    fixed = TRUE
  ))
  expect_false(any(grepl("<!-- page 2", lines, fixed = TRUE)))
})

test_that("continuation marker is a no-op for HTML output", {
  d <- data.frame(
    grp = rep(letters[1:6], each = 4L),
    x = seq_len(24L)
  )
  spec <- tabular(d) |>
    row_groups(by = "grp") |>
    paginate(keep_together = "grp", continuation = "(continued)") |>
    preset(font_size = 24L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_false(grepl("tabular-continuation", txt, fixed = TRUE))
  expect_false(grepl("(continued)", txt, fixed = TRUE))
})

test_that("horizontal panels collapse to one <table> with a panel-spanner note (#docx-c)", {
  d <- data.frame(
    grp = c("a", "b"),
    c1 = 1:2,
    c2 = 3:4,
    c3 = 5:6,
    c4 = 7:8
  )
  spec <- tabular(d) |>
    row_groups(by = "grp", display = "collapse") |>
    paginate(panels = 2L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  txt <- paste(lines, collapse = "\n")
  # Continuous media never split: ONE table / thead / tbody.
  expect_identical(length(grep("<table class=\"tabular-table\"", lines)), 1L)
  expect_identical(length(grep("<thead>", lines, fixed = TRUE)), 1L)
  expect_identical(length(grep("<tbody>", lines, fixed = TRUE)), 1L)
  # The would-be panel boundaries surface as a header spanner note
  # above the column labels.
  expect_match(txt, "tabular-panel-note")
  expect_match(txt, "Panel 1")
  expect_match(txt, "Panel 2")
  # The stub (group) column shows once, not repeated per panel.
  expect_identical(length(grep(">grp</th>", lines, fixed = TRUE)), 1L)
})

test_that("the panel note does not look like a column header", {
  spec <- tabular(data.frame(c1 = 1, c2 = 2, c3 = 3, c4 = 4)) |>
    style(part = "header", background = "#ff0000") |>
    paginate(panels = 2L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  note <- grep(">Panel 1<", lines, value = TRUE, fixed = TRUE)
  expect_length(note, 1L)
  # Neither the class nor the fill of a spanner.
  expect_no_match(note, "tabular-band")
  expect_no_match(note, "ff0000")
  # The top rule of the table is drawn under the note, not above it.
  css <- grep("tabular-panel-row", lines, value = TRUE, fixed = TRUE)
  expect_match(css, "tabular-panel-row th \\{ border-top: none", all = FALSE)
  expect_match(
    css,
    "tabular-panel-row \\+ tr th \\{ border-top: ",
    all = FALSE
  )
})

test_that("panel note spans the chunks when there is no stub column", {
  # No grouping keys and no repeat_cols: panels split all columns,
  # so the note spans each chunk with no leading blank stub cell.
  d <- data.frame(c1 = 1:2, c2 = 3:4, c3 = 5:6, c4 = 7:8)
  spec <- tabular(d) |> paginate(panels = 2L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_identical(length(grep("<table class=\"tabular-table\"", txt)), 1L)
  expect_match(txt, "tabular-panel-note")
  expect_match(txt, "Panel 1")
  expect_match(txt, "Panel 2")
})

test_that(".tabular-page-break-row CSS hides on screen and breaks pages in print", {
  spec <- tabular(data.frame(x = 1L), titles = "T")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl(
    ".tabular-page-break-row { display: none; }",
    txt,
    fixed = TRUE
  ))
  expect_true(grepl(
    ".tabular-page-break-row { display: table-row; page-break-before: always",
    txt,
    fixed = TRUE
  ))
})

test_that("removed CSS rules and elements do not appear", {
  spec <- tabular(data.frame(x = 1L), titles = "T", footnotes = "F")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  # Removed CSS rules
  expect_false(grepl(".tabular-page { margin-bottom", txt, fixed = TRUE))
  expect_false(grepl(
    ".tabular-page-break { border:",
    txt,
    fixed = TRUE
  ))
  expect_false(grepl(".tabular-continuation", txt, fixed = TRUE))
  # Removed DOM elements
  expect_false(grepl("<section class=\"tabular-page\"", txt, fixed = TRUE))
  expect_false(grepl(
    "<hr class=\"tabular-page-break\"/>",
    txt,
    fixed = TRUE
  ))
})

# ---------------------------------------------------------------------
# Targeted helper coverage — border / valign / chrome counters / link
# (these helpers exist in `backend_html.R` but were only weakly exercised
# by the existing tests; explicit coverage keeps them above the 95%
# coverage gate without leaning on integration paths)
# ---------------------------------------------------------------------

test_that(".html_border_decl maps style triples to border-<side> declarations", {
  brd <- list(style = "solid", width = 1, color = "#000")
  expect_identical(
    tabular:::.html_border_decl("top", brd),
    "border-top: 1pt solid #000;"
  )
  brd2 <- list(style = "dashed", width = 2, color = "red")
  expect_identical(
    tabular:::.html_border_decl("bottom", brd2),
    "border-bottom: 2pt dashed red;"
  )
  brd3 <- list(style = "dashdot", width = 1, color = "blue")
  expect_match(
    tabular:::.html_border_decl("left", brd3),
    "dashed",
    fixed = TRUE
  )
  # `none` style yields NULL
  expect_null(tabular:::.html_border_decl(
    "top",
    list(style = "none", width = 1, color = "#000")
  ))
  expect_null(tabular:::.html_border_decl("top", NULL))
})

test_that(".html_valign_class maps every valign value to its CSS class", {
  expect_identical(tabular:::.html_valign_class("top"), "valign-top")
  expect_identical(tabular:::.html_valign_class("middle"), "valign-middle")
  expect_identical(tabular:::.html_valign_class("bottom"), "valign-bottom")
  expect_identical(tabular:::.html_valign_class(NA_character_), "")
  expect_identical(tabular:::.html_valign_class(NULL), "")
  expect_identical(tabular:::.html_valign_class("garbage"), "")
})

test_that("cell border styling surfaces as inline style attribute on <td>", {
  spec <- tabular(data.frame(x = 1:3)) |>
    style(
      rows = 1L,
      border_top = brdr(style = "solid", width = 1, color = "#cc0000")
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(html, "border-top: 1pt solid #cc0000", fixed = TRUE)
})

test_that("link without title emits the no-title <a href> branch", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = text_md("[link](https://example.com)")
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(
    html,
    "<a href=\"https://example.com\">link</a>",
    fixed = TRUE
  )
})

test_that("pagehead chrome with {page}/{npages} renders text + counter substitution", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = "Protocol",
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # On-screen header substitutes {page} -> 1, {npages} -> 1.
  expect_match(html, "Page 1 of 1", fixed = TRUE)
  # @page rules carry CSS counter calls.
  expect_match(html, "counter(page)", fixed = TRUE)
  expect_match(html, "counter(pages)", fixed = TRUE)
})

test_that("subgroup banner row emits inline inside the single <tbody>", {
  d <- data.frame(
    g = c("A", "A", "B", "B"),
    x = 1:4
  )
  spec <- tabular(d) |> subgroup("g")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  lines <- readLines(out)
  txt <- paste(lines, collapse = "\n")
  # Each subgroup partition produces its own grid; emit handles the
  # first partition by default. The body must carry a banner <tr>.
  expect_true(grepl("tabular-subgroup", txt, fixed = TRUE))
  # The single-<tbody> contract still holds.
  expect_identical(length(grep("<tbody>", lines, fixed = TRUE)), 1L)
})

# ---------------------------------------------------------------------
# Edge: zero-row data + empty grid
# ---------------------------------------------------------------------

test_that("empty grid (zero pages) renders titles + empty message + footnotes", {
  fake <- tabular_grid(
    pages = list(),
    metadata = list(
      titles_ast = list(.parse_inline("Title")),
      footnotes_ast = list(.parse_inline("Foot")),
      empty_text_ast = .parse_inline("Nothing here")
    )
  )
  lines <- tabular:::.render_html_grid(fake)
  expect_true(any(grepl(">Title<", lines, fixed = TRUE)))
  expect_true(any(grepl(">Foot<", lines, fixed = TRUE)))
  # The message wording comes from metadata$empty_text_ast (user-set).
  expect_true(any(grepl(">Nothing here<", lines, fixed = TRUE)))
  expect_false(any(grepl("<section", lines, fixed = TRUE)))
})

test_that("zero-row spec renders chrome + headers + centred empty message row", {
  spec <- tabular(data.frame(x = integer(0L), y = character(0L)))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_true(grepl("<thead>", txt, fixed = TRUE))
  expect_true(grepl(">x</th>", txt, fixed = TRUE))
  # The empty body is one full-span message row, horizontally centred in flow
  # under the column header -- text-align only, no vertical placement.
  expect_match(
    txt,
    "colspan=\"2\"[^>]*text-align:center"
  )
  expect_no_match(txt, "tabular-empty[^>]*vertical-align")
  expect_match(txt, "No data available to report")
})

test_that("zero-row empty message honours empty_text", {
  spec <- tabular(
    data.frame(x = integer(0L), y = character(0L)),
    empty_text = text_md("**None** to report")
  )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_match(txt, "<strong>None</strong> to report")
})

test_that("zero-row spec with all columns hidden renders standalone message", {
  spec <- tabular(data.frame(x = integer(0L), y = character(0L))) |>
    define_cols(c(x, y), visible = FALSE)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_false(grepl("<thead>", txt, fixed = TRUE))
  expect_match(
    txt,
    "<p class=\"tabular-empty\">No data available to report</p>"
  )
})

# ---------------------------------------------------------------------
# Renderer fallbacks
# ---------------------------------------------------------------------

test_that(".render_html_inline returns '' on non-inline_ast input", {
  expect_identical(tabular:::.render_html_inline("not an ast"), "")
})

test_that(".render_html_run falls through to (escaped) text for unknown types", {
  fake_run <- list(type = "totally_unknown_type", text = "fall<back>")
  expect_identical(
    tabular:::.render_html_run(fake_run),
    "fall&lt;back&gt;"
  )
})

test_that(".render_html_run renders a span with its styles", {
  ast <- .parse_inline(text_html("<span style='color:red'>red</span>"))
  expect_identical(
    tabular:::.render_html_inline(ast),
    "<span style=\"color: #FF0000\">red</span>"
  )
})

test_that(".render_html_children returns '' on empty children list", {
  expect_identical(tabular:::.render_html_children(list()), "")
})

test_that(".render_html_col_labels_row falls back to column name on missing AST", {
  out <- tabular:::.render_html_col_labels_row(
    col_labels_ast = list(),
    col_names_visible = c("x", "y"),
    cols = list()
  )
  expect_identical(out, "<tr><th>x</th><th>y</th></tr>")
})

test_that(".render_html_link emits the title attribute when set", {
  run <- list(
    type = "link",
    href = "https://x.com",
    title = "Tip",
    children = list(list(type = "plain", text = "hi"))
  )
  expect_identical(
    tabular:::.render_html_link(run),
    "<a href=\"https://x.com\" title=\"Tip\">hi</a>"
  )
})

test_that(".html_doc_title falls back to 'tabular' when no titles", {
  expect_identical(tabular:::.html_doc_title(list()), "tabular")
  expect_identical(
    tabular:::.html_doc_title(list(titles_ast = list())),
    "tabular"
  )
})

test_that(".html_doc_title strips tags and entities from the first title", {
  meta <- list(
    titles_ast = list(.parse_inline(text_md("**Bold &amp; Big**")))
  )
  out <- tabular:::.html_doc_title(meta)
  expect_false(grepl("<", out, fixed = TRUE))
  expect_false(grepl("&", out, fixed = TRUE))
})

test_that("backend_html() is callable directly with a grid + file", {
  spec <- tabular(data.frame(x = 1L), titles = "T")
  grid <- as_grid(spec)
  out <- withr::local_tempfile(fileext = ".html")
  tabular:::backend_html(grid, out)
  expect_true(file.exists(out))
  expect_true(any(grepl(">T<", readLines(out), fixed = TRUE)))
})

# ---------------------------------------------------------------------
# Snapshot pin on the golden pipeline
# ---------------------------------------------------------------------

test_that("cdisc_saf_demo golden pipeline matches the pinned .html snapshot", {
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics", "Safety Population"),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Low Dose\nN=96",
        drug_100 = "High Dose\nN=72",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  # The CSS scope id is substr(rlang::hash(body), 1, 10); rlang::hash embeds
  # R's serialization metadata, so the value drifts across R versions and
  # platforms while the body stays byte-identical. Normalize it so the
  # snapshot pins the output, not the volatile hash.
  norm <- withr::local_tempfile(fileext = ".html")
  writeLines(
    gsub(
      "tabular-[0-9a-f]{10}",
      "tabular-SCOPEID",
      readLines(out, warn = FALSE)
    ),
    norm
  )
  expect_snapshot_file(norm, "saf_demo_golden.html")
})

# ---------------------------------------------------------------------
# Page bands — @page margin-box rules
# ---------------------------------------------------------------------

test_that("empty pagehead / pagefoot emits no @page rules", {
  spec <- tabular(data.frame(x = 1:3))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_false(grepl("@page", html, fixed = TRUE))
})

# ---- On-screen chrome (<header> / <footer>) ------------------------

test_that("populated pagehead emits on-screen <header> band", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = "Protocol: XYZ",
        center = "Draft",
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl(
    "<header class=\"tabular-page-header\">",
    html,
    fixed = TRUE
  ))
  expect_true(grepl("Protocol: XYZ", html, fixed = TRUE))
  expect_true(grepl("Page 1 of 1", html, fixed = TRUE))
  # @page rules still emitted for print parity.
  expect_true(grepl("@page", html, fixed = TRUE))
})

test_that("populated pagefoot emits on-screen <footer> band", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagefoot = list(left = "Footer left", right = "Footer right"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl(
    "<footer class=\"tabular-page-footer\">",
    html,
    fixed = TRUE
  ))
  expect_true(grepl("Footer left", html, fixed = TRUE))
  expect_true(grepl("Footer right", html, fixed = TRUE))
})

test_that("chrome bands wrap with the body in a fit-content container (width parity)", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = "Protocol: XYZ",
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Header, body and footer share one fit-content wrapper, and the bands
  # fill it at width:100% so they align to the body width, not the page.
  expect_match(html, "<div class=\"tabular-chrome-wrap\">", fixed = TRUE)
  expect_match(
    html,
    ".tabular-chrome-wrap { width: fit-content;",
    fixed = TRUE
  )
  expect_match(html, "width: 100%;", fixed = TRUE)
})

test_that("a table without running chrome emits no chrome wrapper (byte-stable)", {
  spec <- tabular(data.frame(x = 1:3), titles = "T")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_no_match(html, "<div class=\"tabular-chrome-wrap\">", fixed = TRUE)
})

test_that("chrome_onscreen = 'off' suppresses on-screen bands but keeps @page", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(left = "Protocol: XYZ"),
      chrome_onscreen = "off"
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_false(grepl(
    "<header class=\"tabular-page-header\">",
    html,
    fixed = TRUE
  ))
  # @page rules still emitted for print parity.
  expect_true(grepl("@page", html, fixed = TRUE))
  expect_true(grepl("@top-left", html, fixed = TRUE))
})

test_that("CSS custom properties emitted in inline stylesheet", {
  spec <- tabular(data.frame(x = 1:3))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl("--tabular-border-color", html, fixed = TRUE))
  expect_true(grepl("--tabular-border-color-muted", html, fixed = TRUE))
})

test_that("populated pagehead emits @page top-* rules in REVERSE row order", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = c("Body edge", "Far row"),
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl("@page", html, fixed = TRUE))
  expect_true(grepl("@top-left", html, fixed = TRUE))
  expect_true(grepl("@top-right", html, fixed = TRUE))
  # Reverse order: "Far row" appears before "Body edge" in the
  # @top-left content string (so visually "Body edge" ends up at
  # the bottom of the header zone, closest to the table).
  m <- regmatches(
    html,
    regexpr(
      "@top-left \\{ content: [^;]+; \\}",
      html
    )
  )
  expect_true(grepl("Far row", m, fixed = TRUE))
  expect_true(grepl("Body edge", m, fixed = TRUE))
  expect_lt(regexpr("Far row", m), regexpr("Body edge", m))
})

test_that("populated pagefoot emits @page bottom-* rules in FORWARD row order", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagefoot = list(left = c("Body edge", "Far row"))
    )
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl("@bottom-left", html, fixed = TRUE))
  m <- regmatches(
    html,
    regexpr(
      "@bottom-left \\{ content: [^;]+; \\}",
      html
    )
  )
  # Forward order: "Body edge" first, "Far row" second.
  expect_lt(regexpr("Body edge", m), regexpr("Far row", m))
})

test_that("{page} / {npages} become counter(page) / counter(pages)", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagehead = list(right = "Page {page} of {npages}"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(grepl("counter(page)", html, fixed = TRUE))
  expect_true(grepl("counter(pages)", html, fixed = TRUE))
})

# ---------------------------------------------------------------------
# chrome_style cascade — `style(part = )`
# must reach the HTML output. Tests target the inline-style attribute
# emitted on the surface element.
# ---------------------------------------------------------------------

test_that("style(part = 'header', color = ...) emits inline color on header band cells", {
  spec <- tabular(data.frame(x = 1:2)) |>
    style(part = "header", color = "#cc0000")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(html, "color: #cc0000", fixed = TRUE)
})

test_that("style(part = 'title', align = 'left') drives title h1 alignment", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Demographics"
  ) |>
    style(part = "title", align = "left")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # The title h1 picks up the left-alignment class.
  expect_match(html, "tabular-title.*text-left.*Demographics", fixed = FALSE)
})

test_that("style(part = 'footnote', italic = TRUE) puts inline font-style on footnote", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = "Source: ADSL"
  ) |>
    style(part = "footnote", italic = TRUE)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(html, "font-style: italic", fixed = TRUE)
})

test_that("style(part = 'title', blank_above = 3) emits three pad paragraphs", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Demo"
  ) |>
    style(part = "title", blank_above = 3L)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  pad_count <- length(gregexpr("tabular-pad", html, fixed = TRUE)[[1]])
  expect_gte(pad_count, 3L)
})

# ---------------------------------------------------------------------
# CSS scoping — body-level rules must bind to `.tabular-doc`, not the
# host page's <body>. Tabular fragments embed into Quarto chunks,
# Shiny UIs, pkgdown reference pages, and htmltools viewer-pane
# wrappers; a bare `body { ... }` selector would rewrite the host's
# font-family / color / margin.
# ---------------------------------------------------------------------

test_that(".html_inline_style scopes every rule to the container id", {
  spec <- tabular(data.frame(x = 1:3))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  payload <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # No top-level `body { ... }` rule — tabular fragments must not
  # mutate the host page's body styling when embedded.
  expect_false(grepl("\\bbody\\s*\\{", payload, perl = TRUE))

  # The container rule is scoped to the unique `#tabular-<hash>` id, not a
  # bare `.tabular-doc` selector the host theme (Bootstrap / pkgdown /
  # Quarto) could cascade over.
  expect_match(payload, "#tabular-[0-9a-f]+ \\{[^}]*font-family", perl = TRUE)
  expect_false(grepl("(^|\\n)\\.tabular-doc\\s*\\{", payload, perl = TRUE))

  # Descendant rules carry the same id prefix.
  expect_match(
    payload,
    "#tabular-[0-9a-f]+ \\.tabular-table \\{",
    perl = TRUE
  )

  # The full-document body carries the matching scope id.
  expect_match(
    payload,
    "<body class=\"tabular-doc\" id=\"tabular-[0-9a-f]+\">",
    perl = TRUE
  )
})

test_that("as.tags.tabular_spec wrapping div carries .tabular-doc class", {
  spec <- tabular(data.frame(x = 1:3))
  rendered <- htmltools::renderTags(htmltools::as.tags(spec))$html

  # No top-level `body { ... }` rule reaches the embedded fragment.
  expect_false(grepl("\\bbody\\s*\\{", rendered, perl = TRUE))

  # Wrapping div has the scoping class.
  expect_match(rendered, "class=\"tabular-doc\"", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Regression: title-block padding paragraph margin
#
# Bug: `<p class="tabular-pad">&nbsp;</p>` spacers around the title
# block had no CSS rule, so the browser default `<p>` margin (16px 0)
# applied -- stacking with the &nbsp; line-height to ~48 px per spacer.
# Fix zeroes the pad margin so each `<p class="tabular-pad">` collapses
# to exactly one preset-driven line of height.
# ---------------------------------------------------------------------

test_that(".tabular-pad has margin: 0 so title spacer is one line tall", {
  spec <- tabular(data.frame(x = 1L), titles = "Demo")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # CSS rule is present in the inline stylesheet.
  expect_match(
    html,
    "\\.tabular-pad\\s*\\{[^}]*margin:\\s*0",
    perl = TRUE
  )

  # The spacer paragraph still emits (preset blank-line count drives
  # how many appear); only its margin is collapsed.
  expect_match(html, "<p class=\"tabular-pad\">&nbsp;</p>", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Regression: visible indent on `indent` columns in HTML
#
# Bug: the engine prepends `preset@indent_size` spaces per depth level
# to cell text, but browsers collapse runs of leading whitespace inside
# `<td>` -- so the indent was invisible. Fix: HTML backend strips the
# engine prefix and re-expresses the indent as CSS `padding-left`.
# ---------------------------------------------------------------------

test_that("HTML indent cells emit padding-left and strip engine prefix", {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC", "GI", "GI"),
    label = c("CARDIAC", "Atrial fib", "GI", "Nausea"),
    row_type = c("soc", "pt", "soc", "pt"),
    indent_level = c(0L, 1L, 0L, 1L),
    n = c(5L, 3L, 10L, 6L),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df, titles = "AE") |>
    define_cols(label = c(label = "Category", n = "N")) |>
    define_cols(label, indent = "indent_level") |>
    define_cols(c(indent_level, row_type), visible = FALSE) |>
    row_groups(by = "soc")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # PT rows: padding-left present at depth-1, text de-prefixed. The
  # value is AFM-derived from the default body font (Liberation Mono
  # / Courier): "  " is 1200/1000-em -> 1.2em per depth level. The
  # CSS `calc(.6rem + 1.2em)` is ADDITIVE over the baseline
  # `.tabular-table td { padding: 0 .6rem }` left slot so the
  # PT cell sits a full 1.2em beyond the SOC cell (not just
  # 1.2em - .6rem). `%g` format trims trailing zeros.
  expect_true(grepl(
    "<td style=\"padding-left: calc(.6rem + 1.2em);\">Atrial fib</td>",
    txt,
    fixed = TRUE
  ))
  # Nausea is the last body row, so it also carries the SSOT
  # bottomrule; match the indent prefix loosely.
  expect_match(
    txt,
    "padding-left: calc\\(\\.6rem \\+ 1\\.2em\\);[^>]*>Nausea</td>"
  )

  # Bug condition (engine prefix surviving into the rendered cell)
  # must NOT recur.
  expect_false(grepl("<td>  Atrial fib", txt, fixed = TRUE))
  expect_false(grepl("<td>  Nausea", txt, fixed = TRUE))

  # Depth-0 rows do NOT get a padding-left style.
  expect_true(grepl("<td>CARDIAC</td>", txt, fixed = TRUE))
  expect_true(grepl("<td>GI</td>", txt, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Regression: title-pad vertical symmetry
#
# Bug: the gap below the title's <p class="tabular-pad"> was visibly
# larger than the gap above it, because `.tabular-table-wrap` had a
# `.75rem` top margin while `.tabular-title` had only a `.2rem` bottom
# margin. Symmetry-around-the-pad requires `wrap.margin-top ==
# title.margin-bottom`, and the user constraint requires `wrap.margin-
# top == wrap.margin-bottom`. Variant α picks `.2rem` for all three.
# ---------------------------------------------------------------------

test_that(".tabular-table-wrap top + bottom margins are symmetric (variant α)", {
  spec <- tabular(data.frame(x = 1L), titles = "Demo")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # Symmetric wrap margins (user constraint).
  expect_match(
    html,
    "\\.tabular-table-wrap \\{ overflow-x: auto; margin: \\.2rem 0; \\}",
    perl = TRUE
  )

  # The old asymmetric .75rem top must not be re-emerging.
  expect_false(grepl(
    ".tabular-table-wrap { overflow-x: auto; margin: .75rem 0; }",
    html,
    fixed = TRUE
  ))
})

# ---------------------------------------------------------------------
# Regression: AFM-true padding-left for indented cells
#
# Bug: padding-left was hardcoded to `depth × 1.5em` — accurate for no
# font in particular. Fix: read the AFM glyph-advance width of
# `strrep(" ", preset@indent_size)` for the active body font and use
# that as the per-level em unit. Liberation Mono / Courier:
# space = 600/1000 em, so `indent_size = 2L` at depth 1 = 1.2em (not
# 1.5em). Helvetica: space = 278/1000 em, so the same at depth 1 is
# ~0.556em.
# ---------------------------------------------------------------------

test_that("indent padding-left is AFM-derived per preset font", {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC", "GI", "GI"),
    label = c("CARDIAC", "Atrial fib", "GI", "Nausea"),
    row_type = c("soc", "pt", "soc", "pt"),
    indent_level = c(0L, 1L, 0L, 1L),
    n = c(5L, 3L, 10L, 6L),
    stringsAsFactors = FALSE
  )
  make_spec <- function(font_family) {
    tabular(df, titles = "AE") |>
      preset(font_family = font_family) |>
      define_cols(label = c(label = "Category", n = "N")) |>
      define_cols(label, indent = "indent_level") |>
      define_cols(c(indent_level, row_type), visible = FALSE) |>
      row_groups(by = "soc")
  }

  # Courier: "  " is 1200/1000-em -> 1.2em at depth 1, additive
  # over the baseline `.6rem` cell pad.
  out <- withr::local_tempfile(fileext = ".html")
  emit(make_spec("Courier"), out)
  txt_courier <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(
    txt_courier,
    "<td style=\"padding-left: calc\\(\\.6rem \\+ 1\\.2em\\);\">Atrial fib</td>",
    perl = TRUE
  )

  # Helvetica: "  " is 556/1000-em -> 0.556em at depth 1.
  out2 <- withr::local_tempfile(fileext = ".html")
  emit(make_spec("Helvetica"), out2)
  txt_helv <- paste(readLines(out2, warn = FALSE), collapse = "\n")
  expect_match(
    txt_helv,
    "<td style=\"padding-left: calc\\(\\.6rem \\+ 0\\.556em\\);\">Atrial fib</td>",
    perl = TRUE
  )

  # The old hardcoded 1.50em and the non-additive 1.2000em are
  # both gone from both renderings.
  expect_false(grepl("padding-left: 1.50em", txt_courier, fixed = TRUE))
  expect_false(grepl("padding-left: 1.50em", txt_helv, fixed = TRUE))
  expect_false(grepl("padding-left: 1.2000em", txt_courier, fixed = TRUE))
  expect_false(grepl("padding-left: 0.5560em", txt_helv, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Regression: header alignment via tabular:::.col_spec_class(align = ...) on <th>
#
# Bug: the baseline `.tabular-table thead th { text-align: center }`
# (specificity 0,1,2) was overriding the per-cell `.text-left` /
# `.text-right` classes (specificity 0,1,0) — so every `<th>` rendered
# centered regardless of what `col_spec.align` said. Fix:
#   (3a) Add `.tabular-table thead th.text-*` rules to bump specificity
#        to (0,2,2) so per-cell classes win.
#   (3b) Change the header-side projection for `decimal` from "right"
#        to "center" — decimal-aligned body has its visual centroid
#        around the decimal point, so the header centers (TFL
#        convention).
# ---------------------------------------------------------------------

test_that("define_cols(align) routes through to <th> per the convention rule", {
  df <- data.frame(
    L = "left body",
    C = "center body",
    R = "right body",
    D = "1.23",
    stringsAsFactors = FALSE
  )
  spec <- tabular(df) |>
    define_cols(label = c(L = "L", C = "C", R = "R", D = "D")) |>
    define_cols(L, align = "left") |>
    define_cols(C, align = "center") |>
    define_cols(R, align = "right") |>
    define_cols(D, align = "decimal")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # Specificity-bump CSS rules exist.
  expect_match(
    txt,
    "\\.tabular-table thead th\\.text-left\\s*\\{[^}]*text-align:\\s*left",
    perl = TRUE
  )
  expect_match(
    txt,
    "\\.tabular-table thead th\\.text-center\\s*\\{[^}]*text-align:\\s*center",
    perl = TRUE
  )
  expect_match(
    txt,
    "\\.tabular-table thead th\\.text-right\\s*\\{[^}]*text-align:\\s*right",
    perl = TRUE
  )

  # Header <th> classes match the rule table. The cells are emitted in
  # column order; pull each <th class="..."> by its label text.
  thead <- regmatches(txt, regexpr("<thead>.*?</thead>", txt))
  expect_match(thead, "<th[^>]*class=\"text-left[^\"]*\"[^>]*>L</th>")
  expect_match(thead, "<th[^>]*class=\"text-center[^\"]*\"[^>]*>C</th>")
  expect_match(thead, "<th[^>]*class=\"text-right[^\"]*\"[^>]*>R</th>")
  # decimal projects to CENTER on the header (clinical-TFL centroid
  # convention; matches gt's default for numeric columns). The body
  # cells are right-aligned with engine_decimal NBSP padding; the
  # visible content's centre of mass sits inside the cell, not at
  # the right edge. Centered header sits over that centroid.
  expect_match(thead, "<th[^>]*class=\"text-center[^\"]*\"[^>]*>D</th>")
  expect_no_match(thead, "<th[^>]*class=\"text-right[^\"]*\"[^>]*>D</th>")
})

# ---------------------------------------------------------------------
# Regression: indent padding-left is ADDITIVE over the baseline cell
# pad, and emits with `%g`-trimmed format (no trailing zeros).
#
# Bug: `padding-left: 1.2000em` REPLACED the `.tabular-table td
# { padding: 0 .6rem }` left slot, so a PT cell visually sat
# only `1.2em - .6rem` (~4.8px in 12px Courier) further right than
# its parent SOC cell -- sub-character, basically invisible. Fix:
# emit `padding-left: calc(.6rem + Xem)` so the AFM-derived indent
# ADDS to the baseline. Also switch `%.4f` -> `%g` to strip noise.
# ---------------------------------------------------------------------

test_that("indent padding-left is additive via calc + uses %g format", {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC", "GI", "GI"),
    label = c("CARDIAC", "Atrial fib", "GI", "Nausea"),
    row_type = c("soc", "pt", "soc", "pt"),
    indent_level = c(0L, 1L, 0L, 1L),
    n = c(5L, 3L, 10L, 6L),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df, titles = "AE") |>
    preset(font_family = "Courier") |>
    define_cols(label = c(label = "Category", n = "N")) |>
    define_cols(label, indent = "indent_level") |>
    define_cols(c(indent_level, row_type), visible = FALSE) |>
    row_groups(by = "soc")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # PT cells now ADD the AFM indent on top of the baseline `.6rem`
  # left pad. `%g` trims trailing zeros: `1.2em`, not `1.2000em`.
  expect_true(grepl(
    "<td style=\"padding-left: calc(.6rem + 1.2em);\">Atrial fib</td>",
    txt,
    fixed = TRUE
  ))
  # Nausea is the last body row, so it also carries the SSOT
  # bottomrule; match the indent prefix loosely.
  expect_match(
    txt,
    "padding-left: calc\\(\\.6rem \\+ 1\\.2em\\);[^>]*>Nausea</td>"
  )

  # The non-additive hardcoded variants must NOT recur.
  expect_false(grepl("padding-left: 1.2000em", txt, fixed = TRUE))
  expect_false(grepl("padding-left: 1.2em;\"", txt, fixed = TRUE))

  # Depth-0 SOC cells carry NO padding-left override (baseline wins).
  expect_true(grepl("<td>CARDIAC</td>", txt, fixed = TRUE))
  expect_true(grepl("<td>GI</td>", txt, fixed = TRUE))
})

test_that("indent calc trims trailing zeros for proportional fonts too", {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC"),
    label = c("CARDIAC", "Atrial fib"),
    row_type = c("soc", "pt"),
    indent_level = c(0L, 1L),
    n = c(5L, 3L),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df, titles = "AE") |>
    preset(font_family = "Helvetica") |>
    define_cols(label = c(label = "Category", n = "N")) |>
    define_cols(label, indent = "indent_level") |>
    define_cols(c(indent_level, row_type), visible = FALSE) |>
    row_groups(by = "soc")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # Helvetica space = 556/1000em -> `0.556em` per depth (NOT 0.5560).
  # Match loosely: the row may also carry the SSOT bottomrule style.
  expect_match(
    txt,
    "padding-left: calc\\(\\.6rem \\+ 0\\.556em\\);[^>]*>Atrial fib</td>"
  )
  expect_false(grepl("0.5560em", txt, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Regression: width_user S7 property preserves the user's width spec
# through the engine pipeline.
#
# Bug: `.resolve_col_widths()` (R/col_width.R:240) mutates `col@width`
# from the user's string ("40%") to inch-resolved numeric via
# `S7::set_props()`, so by HTML emit time the percent intent is gone
# and `<col style="width:40%"/>` can never land. Fix: add a parallel
# S7 property `width_user` on `col_spec` that mirrors the constructor
# input and is never touched by resolve. HTML reads `width_user`;
# paper backends keep reading `width` (inch-resolved).
# ---------------------------------------------------------------------

test_that("col_spec.width_user survives .resolve_col_widths mutation", {
  spec <- tabular(data.frame(a = 1, b = 2)) |>
    define_cols(a, width = "40%") |>
    define_cols(b, width = "60%")
  g <- as_grid(spec)
  cols_post <- g@metadata$cols
  # `width` is now numeric inches (engine resolved).
  expect_type(cols_post$a@width, "double")
  expect_type(cols_post$b@width, "double")
  # `width_user` retains the user's original string.
  expect_identical(cols_post$a@width_user, "40%")
  expect_identical(cols_post$b@width_user, "60%")
})

# ---------------------------------------------------------------------
# Regression: percent col widths trigger gt-style responsive layout.
#
# Bug: `define_cols(width = "X%")` was silently converted to inches by
# `.distribute_widths()`, so the rendered HTML was locked to fixed
# pixel widths and couldn't wrap or shrink with the viewport. Fix:
# HTML emit reads `col@width_user`; when any visible column is a
# percent, emit verbatim `<col style="width:X%"/>`, set table
# `width:100%`, and auto-promote the wrapper to the `--window`
# modifier (which the existing CSS already drives to 100% wide).
# ---------------------------------------------------------------------

test_that("percent widths emit verbatim in colgroup + width-less table + plain wrapper", {
  spec <- tabular(data.frame(a = 1, b = 2)) |>
    define_cols(a, width = "40%") |>
    define_cols(b, width = "60%")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # <col> widths emit verbatim as percentages (gt convention).
  expect_match(txt, "<col style=\"width:40%\"/>", fixed = TRUE)
  expect_match(txt, "<col style=\"width:60%\"/>", fixed = TRUE)
  # No inch-resolved widths leak into the <colgroup>.
  expect_no_match(txt, "<col style=\"width:[0-9.]+in\"/>", perl = TRUE)

  # Table carries no inline width, regardless of column units.
  expect_match(
    txt,
    "<table class=\"tabular-table\">",
    fixed = TRUE
  )
  # Wrapper is always plain `.tabular-content` (no --window).
  expect_match(txt, "<figure class=\"tabular-content\">", fixed = TRUE)
  expect_no_match(
    txt,
    "<figure class=\"tabular-content tabular-content--window\">",
    perl = TRUE
  )
})

test_that("inch widths emit verbatim in HTML per gt convention", {
  # CSS supports `in` natively; HTML emits whatever the user wrote.
  # Same gt-style pass-through as percent / px / pt / cm / mm.
  spec <- tabular(data.frame(a = 1, b = 2)) |>
    define_cols(a, width = "2.5in") |>
    define_cols(b, width = "3.0in")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # User's inch values land in the <col> verbatim.
  expect_match(txt, "<col style=\"width:2.5in\"/>", fixed = TRUE)
  expect_match(txt, "<col style=\"width:3.0in\"/>", fixed = TRUE)
  # Table carries no inline width (the old sum-of-inches `width:5.5in`
  # is gone; column widths ride the <colgroup> only).
  expect_match(
    txt,
    "<table class=\"tabular-table\">",
    fixed = TRUE
  )
  expect_no_match(
    txt,
    "<table[^>]*style=\"width:[0-9.]+in\"",
    perl = TRUE
  )
  # Wrapper plain (no --window modifier).
  expect_match(txt, "<figure class=\"tabular-content\">", fixed = TRUE)
  expect_no_match(
    txt,
    "<figure class=\"tabular-content tabular-content--window\">",
    perl = TRUE
  )
})

test_that("percent widths flow through to LaTeX as resolved INCHES, not %", {
  # Paper backends still need a concrete dimension. width_user is the
  # HTML-only channel; LaTeX (and RTF/PDF/DOCX) keep reading
  # col@width, which .resolve_col_widths() has converted to inches.
  spec <- tabular(data.frame(a = 1, b = 2)) |>
    define_cols(a, width = "40%") |>
    define_cols(b, width = "60%")
  out <- withr::local_tempfile(fileext = ".tex")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # No literal `%` width tokens leak into the .tex source.
  expect_no_match(txt, "40%", perl = TRUE)
  expect_no_match(txt, "60%", perl = TRUE)
  # Inch-resolved widths are present (tabularray uses `in` or
  # converts to pt; both forms are numeric, never `%`).
  expect_match(txt, "[0-9]\\.[0-9]+(in|pt)", perl = TRUE)
})

# ---------------------------------------------------------------------
# Regression: decimal header centers over the body's visible centroid
# (clinical-TFL convention; matches gt's default for numeric columns).
#
# Body cells in a decimal column render as `class="text-right"` PLUS
# engine_decimal NBSP padding that aligns decimal points across rows.
# The visible content occupies a fixed-width padded block; its centre
# sits INSIDE the cell, not at the cell's right edge. A centered
# header sits roughly over that visible centroid (matches the
# dominant clinical-TFL convention). A right-aligned header would
# match only the cell's right padding, not the visible centroid.
#
# This rule has flip-flopped across sessions. The current decision
# is "center"; both positive (text-center present) AND negative
# (text-right absent) assertions are pinned so any silent revert
# fails RED.
# ---------------------------------------------------------------------

test_that("decimal header projects to center (TFL centroid convention)", {
  spec <- tabular(data.frame(N = c(1.23, 4.56))) |>
    define_cols(N, label = "N", align = "decimal")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # Header <th> projects decimal -> center.
  expect_match(
    txt,
    "<th[^>]*class=\"text-center[^\"]*\"[^>]*>N</th>",
    perl = TRUE
  )
  # The previous (now-reverted) right projection must not recur.
  expect_no_match(
    txt,
    "<th[^>]*class=\"text-right[^\"]*\"[^>]*>N</th>",
    perl = TRUE
  )
  # Body <td>s now centre too: the engine_decimal NBSP padding makes every
  # cell a uniform column width, so the block centres under the centred
  # header (cross-backend parity) rather than hugging the right edge.
  expect_match(
    txt,
    "<td[^>]*class=\"text-center[^\"]*\"[^>]*>",
    perl = TRUE
  )
  expect_no_match(
    txt,
    "<td[^>]*class=\"text-right[^\"]*\"[^>]*>",
    perl = TRUE
  )
})

# ---------------------------------------------------------------------
# Regression: HTML table is content-fitted and centred, regardless
# of unit.
#
# Bug: previous design had `if (any_pct)` / `if (mode == "window")`
# branches that gated whether the wrapper / table emitted at 100%
# or at fixed engine-computed inches. That made HTML's responsive
# behaviour opt-in via percent widths only -- the user's
# `col_spec()` with no width fell through to inches and locked the
# viewer pane. Fix: the <table> carries no inline width (natural
# content width) and is centred via the `fit-content` /
# `margin: 0 auto` `.tabular-content` wrapper (gt / flextable
# model), regardless of any column's unit. Per-column widths still
# ride the <colgroup>.
#
# The tests below loop over EVERY CSS-supported unit so the
# guarantee is unit-agnostic; no special-casing of inches or pct.
# ---------------------------------------------------------------------

.test_html_for_width <- function(width_value) {
  spec <- tabular(data.frame(a = 1, b = 2)) |>
    define_cols(c(a, b), width = width_value)
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  paste(readLines(out, warn = FALSE), collapse = "\n")
}

.css_width_units <- c(
  "40%",
  "2.5in",
  "200px",
  "180pt",
  "5cm",
  "60mm"
)

test_that("HTML <table> carries no inline width across every CSS unit", {
  for (w in .css_width_units) {
    txt <- .test_html_for_width(w)
    expect_match(
      txt,
      "<table class=\"tabular-table\">",
      fixed = TRUE,
      info = sprintf("user width = %s", w)
    )
    expect_no_match(
      txt,
      "<table class=\"tabular-table\" style=",
      fixed = TRUE,
      info = sprintf("user width = %s", w)
    )
  }
  # And the same when the user wrote no widths at all.
  spec_blank <- tabular(data.frame(a = 1, b = 2))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec_blank, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(
    txt,
    "<table class=\"tabular-table\">",
    fixed = TRUE
  )
})

test_that("HTML <col> emits user width verbatim across every CSS unit", {
  for (w in .css_width_units) {
    txt <- .test_html_for_width(w)
    expected <- sprintf("<col style=\"width:%s\"/>", w)
    expect_true(
      grepl(expected, txt, fixed = TRUE),
      info = sprintf("user width = %s; expected %s", w, expected)
    )
  }
})

test_that("HTML colgroup omits widths when user wrote none (responsive by default)", {
  spec <- tabular(data.frame(a = 1, b = 2, c = 3))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  # No engine-computed inch widths leak into the colgroup.
  expect_no_match(txt, "<col style=\"width:[0-9.]+in\"/>", perl = TRUE)
  # And no other unit appears either (the "all bare" check
  # collapses the colgroup so nothing ships, OR bare <col/> only).
  expect_no_match(txt, "<col style=", fixed = TRUE)
})

test_that("HTML wrapper is always .tabular-content (no --window) across every CSS unit", {
  for (w in c(.css_width_units, NA_character_)) {
    spec <- if (is.na(w)) {
      tabular(data.frame(a = 1, b = 2))
    } else {
      tabular(data.frame(a = 1, b = 2)) |>
        define_cols(c(a, b), width = w)
    }
    out <- withr::local_tempfile(fileext = ".html")
    emit(spec, out)
    txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

    expect_match(
      txt,
      "<figure class=\"tabular-content\">",
      fixed = TRUE,
      info = sprintf("user width = %s", w %||% "<none>")
    )
    # The --window modifier class must not appear on the wrapper
    # DIV anywhere in the emitted HTML.
    expect_no_match(
      txt,
      "<figure class=\"tabular-content tabular-content--window\">",
      perl = TRUE,
      info = sprintf("user width = %s", w %||% "<none>")
    )
  }
})

test_that("CSS drops .tabular-content--window rule; .tabular-content is fit-content and centred", {
  spec <- tabular(data.frame(a = 1, b = 2))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")

  expect_match(
    txt,
    "\\.tabular-content\\s*\\{\\s*width:\\s*fit-content;\\s*max-width:\\s*100%;\\s*margin:\\s*0 auto;",
    perl = TRUE
  )
  expect_no_match(txt, "\\.tabular-content--window", perl = TRUE)
})

test_that("paper backend (LaTeX) cross-format check across every CSS unit", {
  # We don't pin specific output units (LaTeX backend owns its
  # conversion via gt-style convert_to_pt). Just confirm the
  # paper-side pipeline still produces a well-formed .tex file
  # regardless of what unit the user picked on the HTML side.
  for (w in .css_width_units) {
    spec <- tabular(data.frame(a = 1, b = 2)) |>
      define_cols(c(a, b), width = w)
    out <- withr::local_tempfile(fileext = ".tex")
    expect_silent(emit(spec, out))
    expect_true(
      file.exists(out) && file.info(out)$size > 0L,
      info = sprintf("user width = %s; .tex empty", w)
    )
  }
})

# ---------------------------------------------------------------------
# Change C: cells_indent sidecar -> CSS padding-left
#
# Shared 4-row fixture: 2 synthesised header rows (depth 0), 2 indented
# data rows (depth 1), narrow `width = "1in"` on the indented column +
# a wrapping label so the rendered cell wraps. Asserts the native
# padding marker lands on data rows only.
# ---------------------------------------------------------------------

mk_wrap_indent_spec <- function() {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC", "GI", "GI"),
    label = c(
      "CARDIAC",
      "Atrial fibrillation with rapid ventricular response",
      "GI",
      "Nausea and vomiting episodes"
    ),
    row_type = c("soc", "pt", "soc", "pt"),
    indent_level = c(0L, 1L, 0L, 1L),
    n = c(5L, 3L, 10L, 6L),
    stringsAsFactors = FALSE
  )
  tabular(df, titles = "AE") |>
    define_cols(label = c(label = "Category", n = "N")) |>
    define_cols(label, width = "1in", indent = "indent_level") |>
    define_cols(c(indent_level, row_type), visible = FALSE) |>
    row_groups(by = "soc")
}

test_that("HTML emits padding-left on data rows but NOT on header rows (Change C)", {
  out <- withr::local_tempfile(fileext = ".html")
  emit(mk_wrap_indent_spec(), out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Data rows (depth 1) carry `padding-left: calc(.6rem + Xem)`.
  expect_match(
    txt,
    "padding-left: calc\\(\\.6rem \\+ [0-9.]+em\\);[^>]*>Atrial",
    perl = TRUE
  )
  # Header rows (depth 0, the synthesised CARDIAC / GI rows) carry
  # the plain group value with NO padding-left declaration.
  header_cell <- sub(".*(<td[^>]*>CARDIAC</td>).*", "\\1", txt)
  expect_false(grepl("padding-left", header_cell, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Change D: is_header_row / is_blank_row branching in HTML
# ---------------------------------------------------------------------

test_that("HTML emits <tr class='tabular-group-header'> with bold spanning cell (Change D)", {
  df <- data.frame(
    group_label = c(
      "Best Overall Response",
      "Best Overall Response",
      "Objective Response Rate",
      "Objective Response Rate"
    ),
    stat_label = c("CR", "PR", "ORR (CR + PR)", "95% CI"),
    placebo = c("1 (1.2)", "1 (1.2)", "2 (2.3)", "(0.3, 8.1)"),
    drug_50 = c("1 (1.2)", "0", "1 (1.2)", "(0.0, 6.5)"),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df, titles = "Eff") |>
    define_cols(
      label = c(
        stat_label = "Response",
        placebo = "Placebo",
        drug_50 = "Drug 50"
      )
    ) |>
    define_cols(stat_label, indent = 1) |>
    define_cols(c(placebo, drug_50), align = "decimal") |>
    row_groups(by = "group_label")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Section bands emit as `<tr class="tabular-group-header"><td colspan="N"><strong>...</strong></td></tr>`.
  expect_match(
    txt,
    "<tr class=\"tabular-group-header\"><td colspan=\"3\"><strong>Best Overall Response</strong></td></tr>",
    fixed = TRUE
  )
  expect_match(
    txt,
    "<tr class=\"tabular-group-header\"><td colspan=\"3\"><strong>Objective Response Rate</strong></td></tr>",
    fixed = TRUE
  )
  # Blank-gap row between sections.
  expect_match(
    txt,
    "<tr class=\"tabular-blank-row\"><td colspan=\"3\">&nbsp;</td></tr>",
    fixed = TRUE
  )
  # CSS rules for both classes ship in the inline stylesheet.
  expect_match(
    txt,
    ".tabular-group-header td { font-weight: 600;",
    fixed = TRUE
  )
})

# ---------------------------------------------------------------------
# Change D: nested band headers render with depth-aware padding-left
# ---------------------------------------------------------------------

test_that("HTML nested bands: band-1 header flush, band-2 header indented (Change D)", {
  df <- data.frame(
    section = c("Safety", "Safety", "Efficacy", "Efficacy"),
    subsection = c("AE", "AE", "ORR", "ORR"),
    label = c("Any", "SAE", "Confirmed", "Unconfirmed"),
    n = c("100", "10", "20", "15"),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df, titles = "Nested") |>
    define_cols(label = c(label = "Item", n = "N")) |>
    row_groups(by = c("section", "subsection"))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Band 1 ("Safety", depth 0) has NO inline padding-left style on
  # the spanning cell.
  expect_match(
    html,
    "<tr class=\"tabular-group-header\"><td colspan=\"2\"><strong>Safety</strong>",
    fixed = TRUE
  )
  # Band 2 ("AE", depth 1) HAS padding-left calc on the spanning cell.
  expect_match(
    html,
    "<tr class=\"tabular-group-header\"><td colspan=\"2\" style=\"padding-left: calc\\(\\.6rem \\+ [0-9.]+em\\)\"><strong>AE</strong>",
    perl = TRUE
  )
})

# --- header-band rule scope (cmidrule(lr) semantics) ----------------

test_that("HTML scenario G: band underline scopes to .tabular-band cells only", {
  html <- band_emit("G", "html")
  # Band cell exists with colspan over the two drug columns.
  expect_match(
    html,
    "<th colspan=\"2\" class=\"tabular-band\"[^>]*>Active Treatment</th>"
  )
  # Run-grouping collapses contiguous NA runs: three blanks on the
  # left (label, soc_n, placebo), one on the right (Total).
  expect_match(html, "<th colspan=\"3\"[^>]*></th>")
  expect_match(html, "<th colspan=\"1\"[^>]*></th>")
  # CSS: old blanket rule gone, new band-scoped rule present. The band
  # underline is trimmed at both ends (booktabs cmidrule(lr) parity), so
  # it is painted as an inset background gradient, not a full-width
  # border-bottom (which would abut adjacent spanners into one line).
  expect_no_match(
    html,
    ".tabular-table thead tr:not\\(:last-child\\) th \\{ border-bottom"
  )
  expect_match(html, "\\.tabular-band \\{ background-image: linear-gradient")
  expect_match(html, "calc\\(100% - 0\\.5em\\)")
})

test_that("HTML band: top rule scopes to first thead row only (col-labels row has no extra border-top)", {
  # Regression: a blanket `.tabular-table thead th { border-top: ... }`
  # rule applied a heavy 1px rule to every <th> in <thead>, including
  # the col-labels row that sits BELOW the band row. The col-labels
  # row's border-top extended full width and masked the scoped
  # .tabular-band cmidrule(lr) underline — the band appeared to span
  # the whole table left-to-right instead of just the band columns.
  #
  # Covers both single-band-row (scenario G: "Active Treatment" over
  # the two drug columns) and nested-band-row (scenario J: outer
  # "Treatment" → inner "Control" / "Active", 2 band rows + col-labels
  # = 3 thead rows). The scoped selector must hold for both shapes.
  for (scen in c("G", "J")) {
    html <- band_emit(scen, "html")
    # Top rule must be scoped to the FIRST thead row, not every row.
    # Width is the SSOT rule width (0.5pt), not the legacy 1px literal.
    expect_match(
      html,
      "\\.tabular-table thead tr:first-child th \\{ border-top: 0.5pt solid",
      info = paste("scenario", scen)
    )
    expect_no_match(
      html,
      "\\.tabular-table thead th \\{ border-top: 0.5pt solid",
      info = paste("scenario", scen)
    )
  }
})

test_that("HTML structural rules are SSOT-driven: overrides and the 'none' clear take effect", {
  # Regression: the thead toprule/midrule/spanrule and the body
  # bottomrule were hardcoded `1px solid` CSS, so `preset(rules = ...)`
  # overrides were silently ignored on HTML. They now generate from the
  # resolved chrome_style + body bottomrule manifest.
  base <- tabular(cdisc_saf_demo, footnotes = "Source: ADSL.") |>
    define_cols(
      label = c(
        variable = "Char",
        stat_label = "Stat",
        placebo = "PBO",
        drug_50 = "D50",
        drug_100 = "D100",
        Total = "Tot"
      )
    ) |>
    row_groups(by = "variable")

  # Default: bottomrule present at the SSOT width.
  f0 <- withr::local_tempfile(fileext = ".html")
  emit(base, f0)
  html0 <- paste(readLines(f0, warn = FALSE), collapse = "\n")
  expect_match(
    html0,
    ".tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }",
    fixed = TRUE
  )

  # bottomrule = "none" drops the body closing rule entirely.
  f1 <- withr::local_tempfile(fileext = ".html")
  emit(base |> preset(rules = list(bottomrule = "none")), f1)
  html1 <- paste(readLines(f1, warn = FALSE), collapse = "\n")
  expect_no_match(
    html1,
    "tbody tr:last-child td { border-bottom:",
    fixed = TRUE
  )

  # midrule override changes the rendered width + colour.
  f2 <- withr::local_tempfile(fileext = ".html")
  emit(
    base |>
      preset(
        rules = list(midrule = brdr(width = "thick", color = "#0000ff"))
      ),
    f2
  )
  html2 <- paste(readLines(f2, warn = FALSE), collapse = "\n")
  expect_match(
    html2,
    ".tabular-table thead tr:last-child th { border-bottom: 1.5pt solid #0000ff; }",
    fixed = TRUE
  )
})

test_that("HTML folds footnoterule into the bottomrule (continuous format, no footnote section)", {
  # HTML has no separate footnote section, so footnoterule and
  # bottomrule both target the table's bottom edge. With bottomrule
  # off and footnoterule on, footnoterule supplies the bottom rule --
  # both the CSS rule and the per-cell inline border must agree (else
  # an inline `border-bottom: none` defeats the folded CSS rule).
  base <- tabular(cdisc_saf_demo, footnotes = "Source: ADSL.") |>
    define_cols(
      label = c(
        variable = "Char",
        stat_label = "Stat",
        placebo = "PBO",
        drug_50 = "D50",
        drug_100 = "D100",
        Total = "Tot"
      )
    ) |>
    row_groups(by = "variable")
  f <- withr::local_tempfile(fileext = ".html")
  emit(
    base |>
      preset(
        rules = list(
          bottomrule = "none",
          footnoterule = brdr(width = "thick", color = "#0000ff")
        )
      ),
    f
  )
  html <- paste(readLines(f, warn = FALSE), collapse = "\n")
  # Folded CSS rule present at the footnoterule spec.
  expect_match(
    html,
    ".tabular-table tbody tr:last-child td { border-bottom: 1.5pt solid #0000ff; }",
    fixed = TRUE
  )
  # No inline `border-bottom: none` left to defeat the folded rule.
  expect_no_match(html, "border-bottom: none", fixed = TRUE)
})

test_that("HTML bold follows the user option: bold = FALSE renders normal, not the class default", {
  # Regression: the title / header / subgroup CSS classes carry a
  # `font-weight: 600` default. A user `style(bold = FALSE, ...)` must
  # win -- the surface emits an inline `font-weight: normal` that
  # overrides the class. (Unset bold inherits the 600 class default.)
  base <- tabular(cdisc_saf_demo, titles = "My Title") |>
    define_cols(
      label = c(
        variable = "Char",
        stat_label = "Stat",
        placebo = "PBO",
        drug_50 = "D50",
        drug_100 = "D100",
        Total = "Tot"
      )
    ) |>
    row_groups(by = "variable")
  emit_str <- function(spec) {
    f <- withr::local_tempfile(
      fileext = ".html",
      .local_envir = parent.frame()
    )
    emit(spec, f)
    paste(readLines(f, warn = FALSE), collapse = "\n")
  }

  # Default: no inline normal override (class 600 default applies).
  expect_no_match(emit_str(base), "font-weight: normal", fixed = TRUE)

  # bold = FALSE on the header surface -> th cells carry inline normal.
  hdr <- emit_str(base |> style(part = "header", bold = FALSE))
  expect_match(hdr, "<th style=\"font-weight: normal[;\"]")

  # bold = FALSE on the title surface -> the <p> carries inline normal.
  ttl <- emit_str(base |> style(part = "title", bold = FALSE))
  expect_match(
    ttl,
    "<p class=\"tabular-title\" style=\"font-weight: normal\"",
    fixed = TRUE
  )
})

# ---------------------------------------------------------------------
# Frame rules + page-chrome styling
# ---------------------------------------------------------------------

test_that("rules='frame' draws L/R as table-level CSS borders spanning all rows in HTML (#frame-left)", {
  spec <- tabular(cdisc_saf_demo, titles = "t", footnotes = "f") |>
    define_cols(stat_label, align = "left") |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    preset(rules = "frame")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # The frame's vertical edges (thin = 0.5pt, ink = #212529) ride the
  # table element under border-collapse, so they span the spanner band,
  # column labels, and every body row including the synthesised group-
  # header + blank-separator rows (the original gap was per-cell stamps
  # that only reached data rows).
  expect_match(
    txt,
    "\\.tabular-table \\{ border-left: 0\\.5pt solid #212529;"
  )
  expect_match(
    txt,
    "\\.tabular-table \\{ border-right: 0\\.5pt solid #212529;"
  )
})

test_that("page chrome font is max(fs-1,6)pt and borderless (#chrome-style)", {
  spec <- tabular(cdisc_saf_demo, titles = "t", footnotes = "f")
  out <- withr::local_tempfile(fileext = ".html")
  # cdisc_saf_demo auto-sizes wider than the default page; the overflow warning
  # is irrelevant to the chrome CSS this test pins.
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Chrome tracks the body font in pt, not the old hardcoded .85rem.
  expect_no_match(txt, "font-size: \\.85rem")
  expect_match(
    txt,
    "\\.tabular-page-header,[^{]*\\.tabular-page-footer \\{[^}]*font-size: \\d+pt"
  )
  # Borderless bands: no header border-bottom, no footer border-top.
  expect_no_match(txt, "\\.tabular-page-header \\{[^}]*border-bottom")
  expect_no_match(txt, "\\.tabular-page-footer \\{[^}]*border-top")
})

test_that("preset(padding=list(header=...)) emits header-surface padding (#thread-C)", {
  df <- data.frame(grp = c("A", "B"), d50 = c("1", "2"), d100 = c("3", "4"))
  spec <- tabular(df) |>
    spanners("Drug" = c("d50", "d100")) |>
    preset(padding = list(header = c(top = 6, bottom = 6)))
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Header band + column-label <th> carry the per-side padding via the
  # shared `.html_chrome_inline_style` helper.
  expect_match(txt, "padding-top: 6pt", fixed = TRUE)
  expect_match(txt, "padding-bottom: 6pt", fixed = TRUE)
})

test_that("stripe + header background reach special rows in HTML (#thread-B)", {
  spec <- tabular(cdisc_saf_demo, titles = "T", footnotes = "F") |>
    define_cols(stat_label, align = "left") |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    spanners("Active" = c("drug_50", "drug_100")) |>
    preset(
      stripe = c(odd = "#f5f5f5", even = "#ffffff"),
      colors = list(header = c(background = "#dddddd"))
    )
  out <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Blank separator rows now carry the stripe fill (previously a white gap
  # because the renderer read no style_node).
  expect_match(txt, "tabular-blank-row\"><td[^>]*background-color")
  # The spanner band is coloured end-to-end: the EMPTY flanking <th>
  # carries the header background too (no white flanks).
  expect_match(
    txt,
    "<th colspan=\"[0-9]+\" style=\"[^\"]*background-color: #dddddd[^\"]*\"></th>"
  )
})

test_that(".html_render_slot_ast_with_tokens renders rich markup + tokens (#thread-F)", {
  # text_md() bold survives as <strong> (not flattened to literal **x**).
  a1 <- .parse_inline(text_md("**bold**"))
  expect_match(
    tabular:::.html_render_slot_ast_with_tokens(a1, total_pages = 1L),
    "<strong>bold</strong>",
    fixed = TRUE
  )
  # {page} / {npages} substitute AFTER rich rendering, so markup wrapping
  # the token survives.
  a2 <- .parse_inline(text_md("Page **{page}** of {npages}"))
  expect_match(
    tabular:::.html_render_slot_ast_with_tokens(a2, total_pages = 42L),
    "Page <strong>1</strong> of 42",
    fixed = TRUE
  )
  # Empty AST -> "".
  expect_identical(
    tabular:::.html_render_slot_ast_with_tokens(
      .parse_inline(""),
      total_pages = 1L
    ),
    ""
  )
})

test_that("text_md()/text_html() markup survives in the HTML DOM page band (#thread-F)", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(
      pagehead = list(
        left = text_md("**Protocol** ABC"),
        right = text_html("Page <b>{page}</b>")
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Bold renders as <strong> in the DOM band (previously flattened to the
  # literal "**Protocol**").
  expect_match(txt, "<strong>Protocol</strong>", fixed = TRUE)
  expect_no_match(txt, "**Protocol**", fixed = TRUE)
  # The CSS @page print fragment stays FLAT (no markup in a content string).
  page_css <- regmatches(
    txt,
    regexpr("@page[^}]*content:[^;]*", txt, perl = TRUE)
  )
  if (length(page_css) > 0L) {
    expect_no_match(page_css, "<strong>", fixed = TRUE)
  }
})

test_that("HTML page band emits only populated slots (#thread-E)", {
  # A pagefoot with only left + right set must NOT reserve a blank centre
  # third (which would squeeze + wrap the left content).
  spec <- tabular(cdisc_saf_demo) |>
    preset(
      pagefoot = list(
        left = "Program: t_dm.R",
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Match the DOM <div>, not the always-present `.tabular-page-*` CSS rule.
  expect_match(txt, "<div class=\"tabular-page-footer-left\">", fixed = TRUE)
  expect_match(txt, "<div class=\"tabular-page-footer-right\">", fixed = TRUE)
  expect_no_match(
    txt,
    "<div class=\"tabular-page-footer-center\">",
    fixed = TRUE
  )
  # A centre-only band still emits exactly its one slot.
  spec2 <- tabular(cdisc_saf_demo) |>
    preset(pagehead = list(center = "Draft"))
  out2 <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec2, out2))
  txt2 <- paste(readLines(out2, warn = FALSE), collapse = "\n")
  expect_match(
    txt2,
    "<div class=\"tabular-page-header-center\">",
    fixed = TRUE
  )
  expect_no_match(
    txt2,
    "<div class=\"tabular-page-header-left\">",
    fixed = TRUE
  )
  expect_no_match(
    txt2,
    "<div class=\"tabular-page-header-right\">",
    fixed = TRUE
  )
})

test_that("page header (slot=) styles one slot + band border in HTML (#thread-G)", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(pagehead = list(left = "L", center = "C", right = "R")) |>
    style(cols = center, part = "pagehead", bold = TRUE, color = "#cc0000") |>
    style(part = "pagehead", border_bottom = brdr("thin"))
  out <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Only the centre slot div carries the bold + colour style.
  expect_match(
    txt,
    "<div class=\"tabular-page-header-center\" style=\"[^\"]*font-weight: bold[^\"]*color: #cc0000"
  )
  expect_match(txt, "<div class=\"tabular-page-header-left\">", fixed = TRUE)
  # The header band itself carries the bottom rule.
  expect_match(
    txt,
    "<header class=\"tabular-page-header\" style=\"border-bottom: 0\\.5pt solid"
  )
})

# ---- preset(cell_padding=) reaches HTML when overridden (#html-padding) --

test_that("preset(cell_padding=) sets HTML td/th padding in pt when overridden (#html-padding)", {
  spec <- tabular(data.frame(x = c("1", "2"))) |>
    define_cols(x, label = "X") |>
    preset(cell_padding = 20)
  f <- withr::local_tempfile(fileext = ".html")
  emit(spec, f)
  html <- paste(readLines(f, warn = FALSE), collapse = "\n")
  expect_match(
    html,
    "\\.tabular-table th,[^{]*\\.tabular-table td \\{ padding: 20pt 20pt 20pt 20pt; \\}"
  )
})

test_that("default cell_padding keeps the responsive rem padding in HTML (#html-padding)", {
  spec <- tabular(data.frame(x = c("1", "2")))
  f <- withr::local_tempfile(fileext = ".html")
  emit(spec, f)
  html <- paste(readLines(f, warn = FALSE), collapse = "\n")
  expect_true(grepl("padding: 0 .6rem;", html, fixed = TRUE))
})

test_that("HTML names a font verbatim and never embeds @font-face", {
  dat <- data.frame(
    soc = c("Cardiac", "Vascular"),
    n = c("12 (5.0)", "8 (3.3)"),
    stringsAsFactors = FALSE
  )
  fp <- withr::local_tempfile(fileext = ".html")
  fm <- withr::local_tempfile(fileext = ".html")
  emit(tabular(dat) |> preset(font_family = "IBM Plex Mono"), fp)
  emit(tabular(dat) |> preset(font_family = "mono"), fm)
  plex <- paste(readLines(fp, warn = FALSE), collapse = "\n")
  mono <- paste(readLines(fm, warn = FALSE), collapse = "\n")
  # tabular bundles no fonts: never an @font-face in any render.
  expect_false(grepl("@font-face", plex, fixed = TRUE))
  expect_false(grepl("@font-face", mono, fixed = TRUE))
  # A named face is emitted verbatim (quoted, no fabricated fallback).
  expect_match(plex, 'font-family: "IBM Plex Mono"', fixed = TRUE)
  # The default mono chain leads with the Office face.
  expect_match(mono, '"Courier New"', fixed = TRUE)
})

test_that("HTML keeps the group spacer when a transition falls on a page boundary (#html-boundary-blank)", {
  # With the two-line BigN column labels, the Systolic parameter
  # transition lands exactly on a page boundary; the paged-media
  # leading-blank suppression swallowed its spacer, so 4 parameters
  # rendered only 2 blank separators. Continuous HTML must render one
  # spacer per parameter transition (params - 1 = 3), page breaks or
  # not.
  spec <- tabular(
    cdisc_saf_vital,
    titles = "Vital Signs by Parameter and Visit"
  ) |>
    define_cols(
      label = c(
        param = "Parameter",
        visit = "Visit",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Drug 50\nN=96",
        drug_100 = "Drug 100\nN=72"
      )
    ) |>
    define_cols(paramcd, visible = FALSE) |>
    define_cols(placebo:drug_100, align = "decimal") |>
    row_groups(by = c("param", "visit"), skip = "param")
  out <- withr::local_tempfile(fileext = ".html")
  emit(spec, out)
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  n_params <- length(unique(cdisc_saf_vital$param))
  blanks <- regmatches(
    html,
    gregexpr("<tr class=\"tabular-blank-row\">", html, fixed = TRUE)
  )[[1L]]
  expect_identical(length(blanks), n_params - 1L)
})

test_that("a heading without an alignment is left, as in RTF, DOCX and PDF", {
  spec <- tabular(data.frame(
    term = "Any event",
    placebo = "1",
    active = "2"
  )) |>
    define_cols(c(placebo, active), align = "center") |>
    spanners("Treatment" = c("placebo", "active"))
  html <- withr::local_tempfile(fileext = ".html")
  emit(spec, html)
  lines <- readLines(html, warn = FALSE)
  rule <- function(selector) {
    found <- grep(paste0(selector, " {"), lines, fixed = TRUE, value = TRUE)
    sub(".*text-align: ([a-z]+);.*", "\\1", found)
  }
  expect_match(lines, "<th[^>]*>term</th>", all = FALSE)
  expect_no_match(lines, "<th[^>]*text-(center|right)[^>]*>term</th>")
  expect_identical(rule(".tabular-table thead th"), "left")
  expect_identical(rule(".tabular-table thead th.tabular-band"), "center")
})

test_that("group headings and title lines get no space of their own", {
  spec <- tabular(cdisc_saf_demo, titles = c("Table 1", "Demographics")) |>
    row_groups("variable", display = "section")
  html <- withr::local_tempfile(fileext = ".html")
  emit(spec, html)
  lines <- readLines(html, warn = FALSE)
  heading <- grep(
    ".tabular-group-header td {",
    lines,
    fixed = TRUE,
    value = TRUE
  )
  title <- grep(".tabular-title {", lines, fixed = TRUE, value = TRUE)
  expect_length(heading, 1L)
  expect_no_match(heading, "padding", fixed = TRUE)
  expect_length(title, 1L)
  expect_match(title, "margin: 0;", fixed = TRUE)
})

test_that("a decimal-aligned value stays on one line, as in the other formats", {
  spec <- tabular(data.frame(term = "Any event", placebo = "45 (52.3)")) |>
    define_cols(placebo, align = "decimal")
  html <- withr::local_tempfile(fileext = ".html")
  emit(spec, html)
  lines <- readLines(html, warn = FALSE)
  value <- grep("52.3", lines, fixed = TRUE, value = TRUE)
  expect_length(value, 1L)
  expect_match(value, 'class="text-center tabular-value"', fixed = TRUE)
  expect_no_match(value, "tabular-value[^>]*>Any event")
  rule <- grep(".tabular-value {", lines, fixed = TRUE, value = TRUE)
  expect_match(rule, "white-space: nowrap;", fixed = TRUE)
})
