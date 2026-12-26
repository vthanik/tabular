# Tests for the footnote() verb (R/footnote.R).

mk_fn_spec <- function() {
  tabular(cdisc_saf_aesocpt) |>
    define_cols(label = c(term = "PT", Total = "Total")) |>
    row_groups(by = "soc")
}

test_that("footnote() appends a record to @footnote_refs", {
  spec <- mk_fn_spec() |>
    footnote("Safety population.", cols = Total)
  expect_length(spec@footnote_refs, 1L)
  rec <- spec@footnote_refs[[1L]]
  expect_equal(rec$text, "Safety population.")
  expect_identical(rec$location$surface, "headers")
  expect_identical(rec$location$j, "Total")
  expect_null(rec$symbol)
})

test_that("footnote() accumulates and carries the symbol", {
  spec <- mk_fn_spec() |>
    footnote("a", cols = term, part = "body") |>
    footnote("b", cols = Total, symbol = "*")
  expect_length(spec@footnote_refs, 2L)
  expect_equal(spec@footnote_refs[[2L]]$symbol, "*")
})

test_that("footnote() accepts text_md() / text_html() text", {
  spec <- mk_fn_spec() |>
    footnote(text_md("*italic* note"), cols = term, part = "body")
  expect_s3_class(spec@footnote_refs[[1L]]$text, "from_markdown")
})

test_that("footnote() rejects bad text and symbols", {
  bad <- function(...) {
    expect_error(footnote(mk_fn_spec(), ...), class = "tabular_error_input")
  }
  bad(c("a", "b"))
  bad(1)
  bad("x", cols = Total, symbol = NA_character_)
  bad("x", cols = Total, symbol = "")
  expect_snapshot(error = TRUE, footnote(mk_fn_spec(), "x", symbol = "*"))
})

# ---------------------------------------------------------------------
# What gets the mark
# ---------------------------------------------------------------------

# Two arms under a spanner, two groups of rows, one page per sex.
mk_anchor_spec <- function() {
  tibble::tribble(
    ~sex , ~soc  , ~term  , ~a  , ~b  , ~n ,
    "F"  , "GI"  , "Pain" , "1" , "2" ,  9 ,
    "F"  , "GI"  , "Gas"  , "3" , "4" ,  1 ,
    "M"  , "Eye" , "Itch" , "5" , "6" ,  1 ,
    "M"  , "Eye" , "Sore" , "7" , "8" ,  1
  ) |>
    tabular(titles = c("Table 1", "Adverse events")) |>
    define_cols(label = c(term = "Term", a = "Low", b = "High")) |>
    define_cols(n, visible = FALSE) |>
    spanners("Active" = c("a", "b"))
}
# The text in front of every marker, by marker, from the HTML output.
marked <- function(spec) {
  f <- withr::local_tempfile(fileext = ".html")
  emit(spec, f)
  html <- paste(readLines(f, warn = FALSE), collapse = "\n")
  hit <- regmatches(html, gregexpr("[^<>\n]*<sup>[^<]*</sup>", html))[[1L]]
  sub("</sup>", "", sub("<sup>", "^", hit))
}

test_that("rows and cols decide what a note marks", {
  spec <- mk_anchor_spec()
  # `cols` alone is the header here, and the body in `style()`.
  expect_identical(marked(footnote(spec, "N", cols = b)), "High^a")
  expect_identical(
    style(spec, cols = b, bold = TRUE)@styles@layers[[
      1L
    ]]@location$surface,
    "body"
  )
  # `rows` alone is the first visible column.
  spec <- define_cols(spec, c(sex, soc), visible = FALSE)
  expect_identical(marked(footnote(spec, "N", rows = n > 5)), "Pain^a")
  expect_identical(marked(footnote(spec, "N", rows = 2, cols = b)), "4^a")
  expect_identical(
    marked(footnote(spec, "N", cols = a, part = "body")),
    c("1^a", "3^a", "5^a", "7^a")
  )
})

test_that("a note without a target is a plain line", {
  spec <- footnote(mk_anchor_spec(), "Plain line.")
  expect_identical(spec@footnotes, "Plain line.")
  expect_length(spec@footnote_refs, 0L)
  expect_length(marked(spec), 0L)
})

test_that("spanners, group headings, banners and titles take a mark", {
  spec <- mk_anchor_spec()
  part <- function(..., spec = mk_anchor_spec()) {
    marked(footnote(spec, "N", ...))
  }
  expect_identical(part(part = "spanner", rows = "Active"), "Active^a")
  expect_identical(part(part = "spanner", rows = 1), "Active^a")
  expect_identical(part(part = "spanner", cols = c(a, b)), "Active^a")
  # Only the spanner, also when a level above it is left alone.
  two <- tabular(data.frame(a = "1", b = "2")) |>
    spanners("One" = list("Active" = "a"), "Two" = list("Active" = "b"))
  expect_identical(
    part(part = "spanner", rows = "Active", cols = b, spec = two),
    "Active^a"
  )
  expect_identical(part(part = "header", rows = 1, cols = a), "Low^a")
  expect_identical(part(part = "title"), "Adverse events^a")
  expect_identical(part(part = "title", rows = 1), "Table 1^a")
  grouped <- row_groups(spec, by = "soc")
  expect_identical(part(part = "group", spec = grouped), c("GI^a", "Eye^a"))
  expect_identical(
    part(part = "group", rows = soc == "Eye", spec = grouped),
    "Eye^a"
  )
  paged <- subgroup(spec, "sex")
  expect_match(part(part = "subgroup", spec = paged), "[FM]\\^a$")
  expect_length(part(part = "subgroup", rows = sex == "M", spec = paged), 1L)
})

test_that("the same text shares one mark, and order follows the page", {
  spec <- mk_anchor_spec() |>
    define_cols(c(sex, soc), visible = FALSE) |>
    footnote("Cell.", rows = 1, cols = a) |>
    footnote("Head.", cols = b) |>
    footnote("Cell.", rows = 4, cols = b)
  expect_identical(marked(spec), c("High^a", "1^b", "8^b"))
})

test_that("a clash between text and symbol is an error", {
  spec <- footnote(mk_anchor_spec(), "One.", cols = a, symbol = "*")
  expect_error(
    footnote(spec, "Two.", cols = b, symbol = "*"),
    class = "tabular_error_input"
  )
  expect_error(
    footnote(spec, "One.", cols = b, symbol = "+"),
    class = "tabular_error_input"
  )
})

test_that("footnote() requires a tabular_spec", {
  expect_error(
    footnote(data.frame(x = 1), "note"),
    class = "tabular_error_input"
  )
})

# ---------------------------------------------------------------------
# Integration: a marker coexists with preserved leading whitespace
# ---------------------------------------------------------------------

test_that("a marker and preserved leading whitespace coexist in one cell", {
  # The whitespace token sits at the cell's leading edge; the marker
  # sentinel sits past the (decimal-aligned) field at the trailing edge,
  # so the two never collide and alignment is untouched.
  df <- data.frame(
    label = c("  Pruritus", "Headache"),
    Total = c("10", "20"),
    n = c(99L, 5L),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df) |>
    define_cols(label = c(label = "PT", Total = "Total")) |>
    define_cols(n, visible = FALSE) |>
    footnote("High frequency.", rows = n >= 50, cols = label)

  out <- withr::local_tempfile(fileext = ".html")
  suppressWarnings(emit(spec, out))
  html <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(
    html,
    "<td>&nbsp;&nbsp;Pruritus<sup>a</sup></td>",
    fixed = TRUE
  )

  outm <- withr::local_tempfile(fileext = ".md")
  suppressWarnings(emit(spec, outm, format = "md"))
  md <- paste(readLines(outm, warn = FALSE), collapse = "\n")
  expect_match(md, "&nbsp;&nbsp;Pruritus^a^", fixed = TRUE)
})
