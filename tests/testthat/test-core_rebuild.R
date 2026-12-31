# One test per root cause of the core rebuild. Each was red on the code it
# replaces. They read rendered output, not internals, so they hold across
# the rebuild.

core_df <- function() {
  tibble::tribble(
    ~stat   , ~a         , ~b         ,
    "n"     , "10 (1.5)" , "20 (2.5)" ,
    "Mean"  , "1.25"     , "22.5"     ,
    "Range" , "3"        , "4"
  )
}
render <- function(spec, ext) {
  f <- withr::local_tempfile(fileext = paste0(".", ext))
  suppressMessages(emit(spec, f))
  paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}
count <- function(x, rx, ...) {
  m <- gregexpr(rx, x, ...)[[1]]
  if (m[1] == -1L) 0L else length(m)
}

test_that("1: markdown in a body cell renders, never as raw tags", {
  d <- core_df()
  d$a <- list(text_md("**bold**"), "x", "y")
  s <- tabular(d)
  for (ext in c("rtf", "tex", "typ", "html", "md")) {
    out <- render(s, ext)
    expect_match(out, "bold", fixed = TRUE)
    expect_no_match(out, "\001", fixed = TRUE)
    if (ext != "md") {
      expect_no_match(out, "(\\\\?\\*){2}bold")
    }
  }
})

test_that("2: inline colour and underline reach every writer", {
  s <- tabular(
    core_df(),
    titles = text_html(
      "<span style=\"color:#FF0000\">Red</span> <u>Under</u>"
    )
  )
  expect_match(render(s, "rtf"), "\\red255\\green0\\blue0", fixed = TRUE)
  expect_match(render(s, "rtf"), "\\\\ul[ \\\\]")
  expect_match(render(s, "tex"), "FF0000", ignore.case = TRUE)
  expect_match(render(s, "typ"), "#ff0000", ignore.case = TRUE)
  expect_match(render(s, "typ"), "#underline", fixed = TRUE)
})

test_that("3: two red cells colour two cells in RTF", {
  s <- tabular(core_df()) |>
    style(rows = 1:2, cols = a, color = "#FF0000")
  out <- render(s, "rtf")
  idx <- count(
    sub("\\{\\\\colortbl.*?\\}", "", out, perl = TRUE),
    "\\\\cf[1-9][0-9]*[^{}]{0,80}(10 \\(1\\.5\\)|1\\.25)"
  )
  expect_identical(idx, 2L)
  # "22.5" sits in the next cell, which must not carry the colour.
  expect_match(out, "\\\\ql 22\\.5\\\\cell")
})

test_that("4: styling one header leaves the others alone", {
  s <- tabular(core_df()) |>
    style(cols = b, part = "header", color = "#FF0000")
  x <- xml2::read_html(render(s, "html"))
  st <- xml2::xml_attr(xml2::xml_find_all(x, "//thead//th"), "style")
  expect_identical(sum(grepl("FF0000", st, ignore.case = TRUE)), 1L)
})

test_that("5: a colour name is the colour it names", {
  s <- tabular(core_df()) |> style(cols = a, color = "red")
  expect_match(render(s, "rtf"), "\\red255\\green0\\blue0", fixed = TRUE)
  expect_no_match(render(s, "tex"), "[HTML]{red}", fixed = TRUE)
})

test_that("6: style layers do not multiply the resolve time", {
  skip_on_cran()
  skip_on_covr()
  s <- tabular(core_df()[rep(1:3, 400), ])
  for (k in 1:5) {
    s <- style(s, bold = TRUE)
  }
  # About 4 s when every layer rebuilt an object per cell.
  expect_lt(system.time(as_grid(s))[["elapsed"]], 1)
})

test_that("7: html cells are measured by their text", {
  d <- core_df()
  d$a <- list(text_html("<b>x</b>"), "y", "z")
  long <- d
  long$a <- list(
    text_html("<span style=\"font-weight:bold\">x</span>"),
    "y",
    "z"
  )
  w <- function(d) as_grid(tabular(d))@metadata$cols$a@width
  expect_equal(w(long), w(d))
})

test_that("8: a decimal comma is not split", {
  d <- core_df()
  d$a <- c("1,5", "22,25", "3")
  s <- tabular(d) |> define_cols(a, align = "decimal")
  expect_match(gsub("\u00a0", " ", render(s, "md")), "1,5", fixed = TRUE)
})

test_that("9: decimal alignment never changes the text", {
  d <- core_df()
  d$a <- c("0 (0.0)", "10 (1.5)", "3 (0.5)")
  s <- tabular(d) |> define_cols(a, align = "decimal")
  expect_match(
    gsub("[\u00a0 ]+", "", render(s, "md")),
    "0(0.0)",
    fixed = TRUE
  )
})

test_that("10: a row number is a row of the input data", {
  d <- rbind(cbind(sex = "F", core_df()), cbind(sex = "M", core_df()))
  s <- tabular(d) |>
    subgroup(by = "sex") |>
    style(rows = 2, cols = a, color = "#FF0000")
  expect_identical(
    count(render(s, "html"), "<td[^>]*ff0000", ignore.case = TRUE),
    1L
  )
})

test_that("11: text never runs code and unsafe links are dropped", {
  ran <- FALSE
  try(
    render(tabular(core_df(), titles = "N {ran <<- TRUE}"), "md"),
    silent = TRUE
  )
  expect_false(ran)
  s <- tabular(core_df(), titles = text_md("[x](javascript:alert(1))"))
  for (ext in c("rtf", "tex", "typ", "html")) {
    out <- tryCatch(render(s, ext), tabular_error_input = function(e) "")
    expect_no_match(out, "javascript:", fixed = TRUE)
  }
})

test_that("12: a session preset set later leaves a built table alone", {
  s <- tabular(core_df())
  before <- render(s, "rtf")
  withr::defer(set_preset(.reset = TRUE))
  set_preset(font_size = 7)
  expect_identical(render(s, "rtf"), before)
})

test_that("saving tables never changes the shared default styles", {
  layers <- tabular:::.default_rule_layers()
  blank <- tabular:::.blank_style()
  spec <- tabular(cdisc_saf_demo[1:3, ]) |>
    preset(rules = "grid") |>
    style(bold = TRUE, border = brdr("thick", color = "red")) |>
    style(part = "header", background = "navy")
  for (ext in c(".rtf", ".docx", ".html", ".tex", ".typ", ".md")) {
    emit(spec, withr::local_tempfile(fileext = ext))
  }
  expect_identical(tabular:::.default_rule_layers(), layers)
  expect_identical(tabular:::.blank_style(), blank)
  fresh <- tabular:::.preset_rules_to_layers("booktabs", clear_off = FALSE)
  expect_equal(tabular:::.default_rule_layers(), fresh)
  expect_equal(blank, tabular:::style_node())
})
