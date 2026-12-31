# Tests for R/knit_table.R: the real table in Quarto documents that become
# Word or Typst, and in a Jupyter notebook.

knit_as <- function(spec, to) {
  testthat::local_mocked_bindings(
    pandoc_to = function(...) to,
    .package = "knitr"
  )
  as.character(knit_print.tabular_spec(spec))
}

demo_spec <- function() {
  tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics"),
    footnotes = text_md("From [the site](https://example.org/a?b=1&c=2).")
  ) |>
    row_groups("variable") |>
    spanners("Active" = c("drug_50", "drug_100")) |>
    style(cols = "drug_50", color = "#000080", align = "right")
}

between <- function(x, open, close) {
  regmatches(
    x,
    gregexpr(paste0("(?s)", open, ".*?", close), x, perl = TRUE)
  )[[
    1L
  ]]
}

test_that("a Word document gets the real table (#95)", {
  out <- knit_as(demo_spec(), "docx")
  expect_match(out, "```{=openxml}\n<w:tbl>", fixed = TRUE)
  expect_match(out, "<w:color w:val=\"000080\"/>", fixed = TRUE)
  expect_match(out, "Active", fixed = TRUE)
  # The document knows none of our styles, parts and links.
  expect_no_match(out, "Tabular(Title|Foot)|w:sectPr|r:id=")
  expect_match(
    out,
    "HYPERLINK &quot;https://example.org/a?b=1&amp;c=2&quot;",
    fixed = TRUE
  )
  # So each piece of text says its font and size, and each paragraph its space.
  runs <- between(out, "<w:r>", "</w:r>")
  text <- grepl("<w:t[ >]", runs)
  expect_gt(sum(text), 50L)
  expect_true(all(grepl("w:ascii=\"Courier New\"", runs[text], fixed = TRUE)))
  expect_true(all(grepl("<w:sz w:val=\"16\"/>", runs[text], fixed = TRUE)))
  paragraphs <- between(out, "<w:p>", "</w:p>")
  expect_true(all(grepl("w:after=\"0\"", paragraphs, fixed = TRUE)))
  title <- grep("Table 14.1.1", paragraphs, value = TRUE, fixed = TRUE)
  expect_match(title, "<w:jc w:val=\"center\"/>", fixed = TRUE)
  expect_match(title, "<w:b/>", fixed = TRUE)
})

test_that("the Word table has its parts in the order Word asks for (#95)", {
  out <- knit_as(demo_spec(), "docx")
  in_order <- function(part, order) {
    for (one in unique(between(
      out,
      paste0("<w:", part, ">"),
      paste0("</w:", part, ">")
    ))) {
      names <- gregexpr("(?<=<w:)[A-Za-z]+(?= |/)", one, perl = TRUE)
      names <- regmatches(one, names)[[1L]]
      expect_true(all(names %in% order))
      expect_false(is.unsorted(match(names, order), strictly = TRUE))
    }
  }
  in_order("pPr", c("keepNext", "pBdr", "shd", "spacing", "ind", "jc"))
  in_order(
    "rPr",
    c("rStyle", "rFonts", "b", "i", "strike", "color", "sz", "szCs", "u")
  )
})

test_that("a table with many columns wraps them all (#95)", {
  many <- as.data.frame(matrix("Incomprehensibilities", 1L, 12L))
  expect_no_warning(out <- knit_as(tabular(many), "docx"))
  width <- sub("(?s).*?<w:tblW w:w=\"([0-9]+)\".*", "\\1", out, perl = TRUE)
  expect_lte(as.integer(width), 6.5 * 1440)
})

test_that("a table with pictures in its cells stays Markdown (#95)", {
  png <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(png, 40, 20)
  grid::grid.newpage()
  grDevices::dev.off()
  spec <- new_tabular(rbind(list("a", list(list(image = png)))))
  expect_no_match(knit_as(spec, "docx"), "{=openxml}", fixed = TRUE)
})

test_that("a table a little too wide gets smaller text before it wraps (#95)", {
  # Word counts in half points.
  size <- function(x) {
    all <- between(knit_as(x, "docx"), "<w:sz ", ">")
    unique(gsub("[^0-9]", "", all))
  }
  narrow <- tabular(cdisc_saf_demo[c("stat_label", "Total")])
  wide <- tabular(cdisc_saf_demo) |> row_groups("variable")
  expect_identical(size(narrow), "20")
  expect_identical(size(wide), "16")
  expect_identical(size(preset(wide, font_size = 7)), "14")
})

test_that("then its widest column wraps, and the numbers do not (#95)", {
  ae <- tabular(cdisc_saf_aesocpt) |>
    define_cols(
      c(soc, row_type, indent_level, soc_n, n_total),
      visible = FALSE
    )
  width <- function(grid) {
    cols <- grid@metadata$cols[c("term", "placebo", "Total")]
    vapply(cols, \(col) col@width, 0)
  }
  upright <- preset(ae, font_size = 8, orientation = "portrait", margins = 1)
  expect_warning(
    needed <- width(as_grid(upright)),
    class = "tabular_warning_layout"
  )
  given <- width(tabular:::.knit_grid(ae, "docx"))
  expect_lt(given[["term"]], needed[["term"]])
  # Word wraps a text that just fits, so there is some room.
  expect_gte(given[["placebo"]], needed[["placebo"]] + 0.9 / 72)
  expect_gte(given[["Total"]], needed[["Total"]] + 0.9 / 72)
})

test_that("a wide table fits the upright page of a document (#95)", {
  wide <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(
        placebo = "A long label for the first arm",
        drug_50 = "A long label for the second arm",
        drug_100 = "A long label for the third arm",
        Total = "A long label for all of the arms"
      )
    )
  expect_no_warning(out <- knit_as(wide, "docx"))
  width <- as.integer(sub(
    ".*?<w:tblW w:w=\"([0-9]+)\".*",
    "\\1",
    gsub("\n", "", out),
    perl = TRUE
  ))
  expect_lte(width, 6.5 * 1440)
  expect_match(out, "{=openxml}", fixed = TRUE)
})

test_that("a Typst document gets the real table and keeps its page (#95)", {
  out <- knit_as(demo_spec(), "typst")
  expect_match(out, "```{=typst}\n#[\n", fixed = TRUE)
  expect_match(out, "#table(", fixed = TRUE)
  expect_match(out, "#set text(hyphenate: false)", fixed = TRUE)
  expect_match(out, "rgb(\"#000080\")", fixed = TRUE)
  expect_no_match(out, "#set page", fixed = TRUE)
  by_sex <- tabular(cdisc_saf_subgroup) |>
    subgroup(by = names(cdisc_saf_subgroup)[[1L]])
  expect_no_match(knit_as(by_sex, "typst"), "#pagebreak", fixed = TRUE)
})

test_that("a Jupyter notebook gets the table as HTML (#94)", {
  spec <- demo_spec()
  html <- repr_html.tabular_spec(spec)
  expect_type(html, "character")
  expect_length(html, 1L)
  expect_match(html, "<table class=\"tabular-table\"", fixed = TRUE)
  expect_match(html, "Demographics", fixed = TRUE)
  # A dark notebook must not hide the dark titles.
  expect_match(html, "<div class=\"tabular-paper\">", fixed = TRUE)
  expect_match(html, ".tabular-paper{background:#fff;", fixed = TRUE)

  skip_if_not_installed("ggplot2")
  plot <- figure(ggplot2::ggplot(), titles = "Figure 1")
  expect_match(repr_html.figure_spec(plot), "<img", fixed = TRUE)
})

test_that("both methods wait for the package that calls them (#94)", {
  lines <- readLines(system.file("NAMESPACE", package = "tabular"))
  expect_true(all(
    c(
      "S3method(repr::repr_html, \"tabular::tabular_spec\", repr_html.tabular_spec)",
      "S3method(repr::repr_html, \"tabular::figure_spec\", repr_html.figure_spec)"
    ) %in%
      lines
  ))
})
