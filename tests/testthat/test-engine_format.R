# engine_format() — per-column format application, NA
# substitution, and inline_ast parsing across cells / titles /
# footnotes / col labels.

# ---------------------------------------------------------------------
# Cells: format application
# ---------------------------------------------------------------------

test_that("engine_format() applies sprintf templates to numeric columns", {
  d <- data.frame(x = c(1.234, 5.6789, 10.0))
  spec <- tabular(d) |>
    define_cols(x, format = "%.2f")
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("1.23", "5.68", "10.00"))
})

test_that("engine_format() applies unary functions column-wide", {
  d <- data.frame(x = c(1.5, 2.5, 3.5))
  spec <- tabular(d) |>
    define_cols(x, format = function(v) sprintf("%.1f%%", v * 100))
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("150.0%", "250.0%", "350.0%"))
})

test_that("engine_format() falls back to as.character when format is NULL", {
  d <- data.frame(x = c(1L, 2L, 3L))
  spec <- tabular(d)
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("1", "2", "3"))
})

test_that("engine_format() preserves character columns without modification", {
  d <- data.frame(lab = c("A", "B", "C"), stringsAsFactors = FALSE)
  spec <- tabular(d)
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "lab"], c("A", "B", "C"))
})

# ---------------------------------------------------------------------
# Cells: NA substitution
# ---------------------------------------------------------------------

test_that("engine_format() substitutes NA cells with col_spec@na_text", {
  d <- data.frame(x = c(1.5, NA_real_, 3.5))
  spec <- tabular(d) |>
    define_cols(x, format = "%.1f", na_text = "-")
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("1.5", "-", "3.5"))
})

test_that("engine_format() defaults NA substitution to empty string", {
  d <- data.frame(x = c(1.5, NA_real_, 3.5))
  spec <- tabular(d) |>
    define_cols(x, format = "%.1f")
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("1.5", "", "3.5"))
})

test_that("engine_format() handles all-NA columns by filling with na_text only", {
  d <- data.frame(x = c(NA_real_, NA_real_))
  spec <- tabular(d) |>
    define_cols(x, format = "%.1f", na_text = "NR")
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("NR", "NR"))
})

test_that("engine_format() skips format application entirely when every cell is NA", {
  # If sprintf saw NA it would emit "NA"; the engine avoids that by
  # substituting na_text BEFORE format runs. Here the format would
  # error if applied because the user passed a numeric template to
  # a character column, but since every cell is NA the format step
  # never runs.
  d <- data.frame(x = c(NA_real_, NA_real_))
  spec <- tabular(d) |>
    define_cols(x, format = "%.0d", na_text = "-")
  out <- tabular:::engine_format(spec)
  expect_equal(out$cells_text[, "x"], c("-", "-"))
})

# ---------------------------------------------------------------------
# Cells: error paths
# ---------------------------------------------------------------------

test_that("engine_format() surfaces sprintf failures as tabular_error_runtime", {
  # Numeric template applied to a character column triggers a
  # sprintf warning / error. Coerced to tabular_error_runtime with
  # the offending column name.
  d <- data.frame(x = c("alpha", "beta"))
  spec <- tabular(d) |>
    define_cols(x, format = "%.2f")
  expect_error(
    tabular:::engine_format(spec),
    class = "tabular_error_runtime"
  )
})

test_that("engine_format() raises tabular_error_runtime when format fn errors", {
  d <- data.frame(x = c(1, 2, 3))
  spec <- tabular(d) |>
    define_cols(x, format = function(v) stop("intentional"))
  expect_error(
    tabular:::engine_format(spec),
    class = "tabular_error_runtime"
  )
})

test_that("engine_format() raises tabular_error_runtime when format fn returns wrong length", {
  d <- data.frame(x = c(1, 2, 3))
  spec <- tabular(d) |>
    define_cols(x, format = function(v) c("only one"))
  expect_error(
    tabular:::engine_format(spec),
    class = "tabular_error_runtime"
  )
})

# ---------------------------------------------------------------------
# Cells: AST production
# ---------------------------------------------------------------------

test_that("engine_format() returns an inline_ast for every cell", {
  d <- data.frame(x = c(1.5, 2.5))
  spec <- tabular(d) |>
    define_cols(x, format = "%.1f")
  out <- tabular:::engine_format(spec)
  expect_equal(dim(out$cells_ast), c(2L, 1L))
  for (i in seq_len(2L)) {
    expect_true(is_inline_ast(out$cells_ast[[i, 1L]]))
  }
})

test_that("engine_format() preserves cells_text and cells_ast dimnames", {
  d <- data.frame(x = c(1, 2), y = c("a", "b"))
  spec <- tabular(d)
  out <- tabular:::engine_format(spec)
  expect_equal(colnames(out$cells_text), c("x", "y"))
  expect_equal(colnames(out$cells_ast), c("x", "y"))
})

test_that("engine_format() handles zero-row data", {
  d <- data.frame(x = numeric(), y = character())
  spec <- tabular(d)
  out <- tabular:::engine_format(spec)
  expect_equal(nrow(out$cells_text), 0L)
  expect_equal(ncol(out$cells_text), 2L)
  expect_equal(dim(out$cells_ast), c(0L, 2L))
})

# ---------------------------------------------------------------------
# Titles + footnotes
# ---------------------------------------------------------------------

test_that("engine_format() parses every title line through .parse_inline", {
  spec <- tabular(
    data.frame(x = 1),
    titles = c(
      "Table 1",
      text_md("**Bold title**"),
      text_html("<i>Italic</i>")
    )
  )
  out <- tabular:::engine_format(spec)
  expect_length(out$titles_ast, 3L)
  for (ast in out$titles_ast) {
    expect_true(is_inline_ast(ast))
  }
  # Second title was wrapped in text_md("**...**") -> bold run.
  expect_equal(out$titles_ast[[2L]]@runs[[1L]]$type, "bold")
  # Third was wrapped in text_html("<i>...</i>") -> italic run.
  expect_equal(out$titles_ast[[3L]]@runs[[1L]]$type, "italic")
})

test_that("engine_format() parses every footnote line through .parse_inline", {
  spec <- tabular(
    data.frame(x = 1),
    footnotes = c(
      "Plain footnote.",
      text_md("^a^ Footnote with superscript marker.")
    )
  )
  out <- tabular:::engine_format(spec)
  expect_length(out$footnotes_ast, 2L)
  # Second footnote has a Pandoc-style ^sup^ marker -> sup run.
  types <- vapply(
    out$footnotes_ast[[2L]]@runs,
    function(r) r$type,
    character(1L)
  )
  expect_true("sup" %in% types)
})

test_that("engine_format() returns empty title / footnote lists when none set", {
  spec <- tabular(data.frame(x = 1))
  out <- tabular:::engine_format(spec)
  expect_length(out$titles_ast, 0L)
  expect_length(out$footnotes_ast, 0L)
})

# ---------------------------------------------------------------------
# Column labels
# ---------------------------------------------------------------------

test_that("engine_format() builds a col_labels_ast keyed by column name", {
  d <- data.frame(placebo = 1, drug_100 = 2)
  spec <- tabular(d) |>
    define_cols(
      label = list(
        placebo = "Placebo\nN=86",
        drug_100 = text_md("**Drug 100**")
      )
    )
  out <- tabular:::engine_format(spec)
  expect_equal(names(out$col_labels_ast), c("placebo", "drug_100"))
  expect_true(is_inline_ast(out$col_labels_ast$placebo))
  # drug_100 label was text_md()-wrapped; AST starts with a bold run.
  expect_equal(out$col_labels_ast$drug_100@runs[[1L]]$type, "bold")
})

test_that("engine_format() falls back to column name when col_spec@label is NA", {
  d <- data.frame(x = c(1, 2), y = c("a", "b"))
  # No define_cols() call -> implicit default col_spec with NA label.
  spec <- tabular(d)
  out <- tabular:::engine_format(spec)
  # AST first-run text is the column name.
  expect_equal(out$col_labels_ast$x@runs[[1L]]$text, "x")
  expect_equal(out$col_labels_ast$y@runs[[1L]]$text, "y")
})

test_that("engine_format() stamps the data column name on each col_spec", {
  # col_spec() leaves name = NA_character_; engine_format must
  # populate it so error messages can reference the offending col.
  d <- data.frame(x = c("alpha", "beta"))
  spec <- tabular(d) |>
    define_cols(x, format = "%.2f")
  # Trigger an error to confirm the message mentions the column.
  err <- tryCatch(tabular:::engine_format(spec), error = function(e) e)
  expect_s3_class(err, "tabular_error_runtime")
  expect_match(conditionMessage(err), "x")
})

# ---------------------------------------------------------------------
# Integration: cdisc_saf_demo end-to-end
# ---------------------------------------------------------------------

test_that("engine_format() handles the bundled cdisc_saf_demo without erroring", {
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1", text_md("**Demographics**")),
    footnotes = c("Note: percentages by arm.")
  ) |>
    define_cols(
      label = c(placebo = "Placebo\nN=86", drug_100 = "Drug 100\nN=72")
    ) |>
    define_cols(placebo, align = "decimal")
  out <- tabular:::engine_format(spec)
  expect_equal(
    dim(out$cells_text),
    c(nrow(cdisc_saf_demo), ncol(cdisc_saf_demo))
  )
  expect_length(out$titles_ast, 2L)
  expect_length(out$footnotes_ast, 1L)
  expect_equal(names(out$col_labels_ast), names(cdisc_saf_demo))
})

test_that("engine_format() output composes with engine_decimal()", {
  # The natural pipeline: engine_format gives cells_text, then
  # engine_decimal aligns decimal-marked columns.
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(c(placebo, drug_100), align = "decimal")
  out <- tabular:::engine_format(spec)
  aligned <- tabular:::engine_decimal(
    out$cells_text,
    spec@cols,
    sections = cdisc_saf_demo$variable
  )
  # Decimal-aligned columns rewritten; others passed through.
  expect_false(identical(aligned[, "placebo"], out$cells_text[, "placebo"]))
  expect_identical(aligned[, "variable"], out$cells_text[, "variable"])
})

# ---- preset(na_text=) fallback (#na-text) -------------------------------

test_that("preset(na_text=) fills NA cells when col_spec omits na_text (#na-text)", {
  d <- data.frame(x = c("a", NA), y = c(NA, "b"), stringsAsFactors = FALSE)
  spec <- tabular(d) |>
    define_cols(y, na_text = "--") |>
    preset(na_text = "MISSING")
  g <- as_grid(spec)@pages[[1L]]
  # x has no per-column na_text -> the preset default fills the NA cell.
  expect_true(g$cells_text[2L, "x"] == "MISSING")
  # y sets na_text explicitly -> the per-column value wins over the preset.
  expect_true(g$cells_text[1L, "y"] == "--")
})

test_that("preset(na_text=) renders on every backend (#na-text)", {
  d <- data.frame(x = c("a", NA), stringsAsFactors = FALSE)
  spec <- tabular(d) |> preset(na_text = "MISSING")
  for (ext in c("html", "tex", "rtf")) {
    f <- withr::local_tempfile(fileext = paste0(".", ext))
    emit(spec, f)
    txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
    expect_true(grepl("MISSING", txt, fixed = TRUE), label = ext)
  }
})

# ---- control characters (#88) ---------------------------------------------

# Everything a file holds as text, for the parts of a DOCX too.
file_text <- function(spec, ext) {
  f <- withr::local_tempfile(fileext = ext)
  suppressWarnings(emit(spec, f), classes = "tabular_warning_text")
  if (ext == ".docx") {
    dir <- withr::local_tempdir()
    utils::unzip(f, exdir = dir)
    f <- list.files(
      dir,
      "[.](xml|rels)$",
      recursive = TRUE,
      full.names = TRUE
    )
  }
  paste(unlist(lapply(f, readLines, warn = FALSE)), collapse = "\n")
}

test_that("a control character reaches no file, wherever it stands (#88)", {
  # 18 tables in 6 formats: GitHub runs it, CRAN has a time limit.
  skip_on_cran()
  bad <- "x\u0007y"
  one <- data.frame(a = "1", b = "2")
  specs <- list(
    cell = tabular(data.frame(a = bad)),
    factor = tabular(data.frame(a = factor(bad))),
    column = tabular(stats::setNames(data.frame("1"), bad)),
    title = tabular(one, titles = bad),
    md_title = tabular(one, titles = text_md("**x\u0007y**")),
    footnote = tabular(one, footnotes = bad),
    note = footnote(tabular(one), bad, cols = a),
    label = define_cols(tabular(one), a, label = bad),
    spanner = do.call(
      spanners,
      c(list(tabular(one)), stats::setNames(list(c("a", "b")), bad))
    ),
    group = row_groups(tabular(data.frame(g = bad, a = "1")), "g"),
    subgroup = subgroup(tabular(data.frame(g = bad, a = "1")), "g"),
    page = preset(tabular(one), pagehead = list(left = bad)),
    na_text = define_cols(
      tabular(data.frame(a = c("1", NA))),
      a,
      na_text = bad
    ),
    format = define_cols(tabular(one), a, format = \(x) bad),
    md = tabular(data.frame(a = text_md("**x\u0007y**"))),
    html = tabular(data.frame(a = text_html("<b>x\u0007y</b>"))),
    finished = new_tabular(matrix(bad), titles = bad),
    pieces = new_tabular(matrix(list(list(list(text = bad)))))
  )
  for (name in names(specs)) {
    for (ext in c(".rtf", ".docx", ".html", ".tex", ".typ", ".md")) {
      text <- file_text(specs[[name]], ext)
      expect_no_match(text, "[\u0001\u0007]", label = paste(name, ext))
      expect_match(text, "xy", fixed = TRUE, label = paste(name, ext))
    }
  }
})

test_that("the warning names the column, once (#88)", {
  d <- data.frame(term = c("a\u0007", "b\u0001"), n = c("1", "2"))
  f <- withr::local_tempfile(fileext = ".md")
  expect_warning(emit(tabular(d), f), "term", class = "tabular_warning_text")
  seen <- 0L
  withCallingHandlers(emit(tabular(d), f), tabular_warning_text = \(w) {
    seen <<- seen + 1L
    invokeRestart("muffleWarning")
  })
  expect_identical(seen, 1L)
  expect_warning(
    emit(tabular(data.frame(a = "1"), titles = "T\u0007"), f),
    class = "tabular_warning_text"
  )
  # Each call says it again, as_grid() too.
  expect_warning(as_grid(tabular(d)), class = "tabular_warning_text")
  expect_warning(as_grid(tabular(d)), class = "tabular_warning_text")
  expect_no_warning(as_grid(tabular(data.frame(a = "tab\tand\nline"))))
  expect_snapshot(clean <- as_grid(tabular(d)))
})

test_that("a vertical tab prints as a line break (#88)", {
  clean <- function(x) {
    suppressWarnings(
      tabular:::.clean_text(x),
      classes = "tabular_warning_text"
    )
  }
  expect_identical(clean("a\u000bb\u000cc"), "a\nb\nc")
  expect_identical(clean("a\tb\r\nc"), "a\tb\r\nc")
  # The mark that text_md() puts in front stays, and other letters too.
  expect_identical(
    clean(unclass(text_md("\u00e9\u0002"))),
    unclass(text_md("\u00e9"))
  )
  expect_identical(clean("\u00e9\uffff\u4e2d"), "\u00e9\u4e2d")
  expect_identical(clean(c(NA, "b")), c(NA, "b"))
})

# ---- whole numbers (#89) --------------------------------------------------

test_that("a round number is written out (#89)", {
  cells <- function(x, ...) {
    spec <- tabular(data.frame(a = x))
    if (...length() > 0L) {
      spec <- define_cols(spec, a, ...)
    }
    as_grid(spec)@pages[[1L]]$cells_text[, "a"]
  }
  expect_identical(
    unname(cells(c(1e5, NA, -2e6, 1.2e10, 123456, 0.5, 1e-10))),
    c("100000", "", "-2000000", "12000000000", "123456", "0.5", "1e-10")
  )
  # Also what a function gives back.
  expect_identical(unname(cells(99999.7, format = round)), "100000")
  # A double holds 15 digits. Longer numbers stay as R writes them.
  expect_identical(
    unname(cells(c(1e14, 1e15))),
    c("100000000000000", "1e+15")
  )
  # Text is never touched.
  expect_identical(unname(cells("1e+05")), "1e+05")
  expect_identical(unname(cells(as.Date("2026-01-03"))), "2026-01-03")
  # A finished table and the row of a group.
  f <- withr::local_tempfile(fileext = ".md")
  emit(new_tabular(data.frame(a = 1e5)), f)
  expect_match(readLines(f), "100000", fixed = TRUE, all = FALSE)
  emit(row_groups(tabular(data.frame(g = 3e5, a = 1)), "g"), f)
  expect_match(readLines(f), "300000", fixed = TRUE, all = FALSE)
})
