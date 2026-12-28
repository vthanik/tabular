# backend_md() — GFM pipe-table backend.
#
# The backend self-registers at package-load time, so every test
# here can rely on `tabular:::.has_backend("md")` returning TRUE
# without setup.

# ---------------------------------------------------------------------
# Registry wiring
# ---------------------------------------------------------------------

test_that("md backend is registered at package load", {
  expect_true(tabular:::.has_backend("md"))
})

# ---------------------------------------------------------------------
# End-to-end via emit()
# ---------------------------------------------------------------------

test_that("emit(.md) writes a non-empty .md file", {
  spec <- tabular(
    data.frame(x = c(1L, 2L), y = c("a", "b")),
    titles = "T",
    footnotes = "F"
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_gt(length(lines), 0L)
  expect_true(any(grepl("^# T", lines)))
  expect_true(any(grepl("^\\| x \\| y \\|", lines)))
  expect_true(any(grepl("^F", lines)))
})

test_that("emit(.md) renders cdisc_saf_demo golden pipeline end to end", {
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
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("# Demographics", lines, fixed = TRUE)))
  expect_true(any(grepl("Placebo<br/>N=86", lines, fixed = TRUE)))
  expect_true(any(grepl("Source: ADSL.", lines, fixed = TRUE)))
})

# ---------------------------------------------------------------------
# Title + footnote blocks
# ---------------------------------------------------------------------

test_that("titles render as level-1 headings preserving order", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = c("First", "Second", "Third")
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  headings <- lines[grepl("^# ", lines)]
  expect_identical(headings, c("# First", "# Second", "# Third"))
})

test_that("footnotes render as paragraphs separated by blank lines", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = c("Foot A", "Foot B")
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  fa <- which(lines == "Foot A")
  fb <- which(lines == "Foot B")
  expect_length(fa, 1L)
  expect_length(fb, 1L)
  expect_identical(lines[(fa + 1L):(fb - 1L)], "")
})

test_that("no titles -> no top heading; no footnotes -> no trailing block", {
  spec <- tabular(data.frame(x = 1L))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_false(any(grepl("^# ", lines)))
})

# ---------------------------------------------------------------------
# Inline AST rendering (text_md() / text_html() input)
# ---------------------------------------------------------------------

test_that("bold / italic / code marks survive into the .md output", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = c(
      text_md("**Bold title**"),
      text_md("*italic title*"),
      text_md("`code title`")
    )
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("**Bold title**", lines, fixed = TRUE)))
  expect_true(any(grepl("*italic title*", lines, fixed = TRUE)))
  expect_true(any(grepl("`code title`", lines, fixed = TRUE)))
})

test_that("superscript / subscript / link survive in the .md output", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = c(
      text_md("^a^ Marker"),
      text_md("~sub~ Marker"),
      text_md("[link](https://example.com)")
    )
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("^a^ Marker", lines, fixed = TRUE)))
  expect_true(any(grepl("~sub~ Marker", lines, fixed = TRUE)))
  expect_true(any(grepl("[link](https://example.com)", lines, fixed = TRUE)))
})

test_that("two footnotes on one body cell render as a single ^a,b^ superscript", {
  # Distinct ids on the same body anchor accumulate into one comma-joined
  # sentinel; the md backend emits ^a,b^ (valid Pandoc superscript). The
  # header path differs by design: it stacks native sup runs (^a^^b^).
  spec <- tabular(cdisc_saf_aesocpt) |>
    define_cols(label = c(term = "PT", Total = "Total")) |>
    define_cols(n_total, visible = FALSE) |>
    row_groups(by = "soc") |>
    footnote("First.", rows = n_total >= 50, cols = Total) |>
    footnote("Second.", rows = n_total >= 50, cols = Total)
  out <- withr::local_tempfile(fileext = ".md")
  suppressWarnings(emit(spec, out))
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(txt, "^a,b^", fixed = TRUE)
  expect_match(txt, "a First.", fixed = TRUE)
  expect_match(txt, "b Second.", fixed = TRUE)
})

test_that("embedded \\n in cell text becomes <br/>", {
  spec <- tabular(
    data.frame(x = "line1\nline2"),
    titles = "T"
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("line1<br/>line2", lines, fixed = TRUE)))
})

test_that("pipe in cell text is escaped as \\|", {
  spec <- tabular(data.frame(x = "a|b|c"))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("a\\|b\\|c", lines, fixed = TRUE)))
})

# ---------------------------------------------------------------------
# Alignment row mapping
# ---------------------------------------------------------------------

test_that("alignment row maps every align value to its GFM token", {
  spec <- tabular(data.frame(L = "x", C = "x", R = "x", D = "x", U = "x")) |>
    # U intentionally left without a col_spec -> default :---
    define_cols(L, align = "left") |>
    define_cols(C, align = "center") |>
    define_cols(R, align = "right") |>
    define_cols(D, align = "decimal")
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  sep <- lines[grepl("^\\| :", lines)][1L]
  expect_true(grepl(":---", sep, fixed = TRUE))
  expect_true(grepl(":---:", sep, fixed = TRUE))
  expect_true(grepl("---:", sep, fixed = TRUE))
})

test_that(".md_align_token centres decimal for cross-backend parity", {
  expect_identical(tabular:::.md_align_token("decimal"), ":---:")
})

test_that(".md_align_token defaults to left for unknown / NA", {
  expect_identical(tabular:::.md_align_token(NA_character_), ":---")
  expect_identical(tabular:::.md_align_token(NULL), ":---")
  expect_identical(tabular:::.md_align_token("garbage"), ":---")
})

# ---------------------------------------------------------------------
# Multi-level headers
# ---------------------------------------------------------------------

test_that("header band labels appear on their own table row above the column-labels row", {
  spec <- tabular(
    data.frame(
      grp = "x",
      placebo = "1",
      active_low = "2",
      active_high = "3"
    )
  ) |>
    spanners("Treatment Arm" = c("placebo", "active_low", "active_high"))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  # Band label must appear before the alignment row.
  band_row <- which(grepl("Treatment Arm", lines, fixed = TRUE))[1L]
  sep_row <- which(grepl("^\\| :", lines))[1L]
  expect_lt(band_row, sep_row)
})

# ---------------------------------------------------------------------
# Pagination
# ---------------------------------------------------------------------

test_that("multi-page emit produces a single continuous pipe table", {
  d <- data.frame(
    grp = rep(letters[1:6], each = 4L),
    x = seq_len(24L)
  )
  spec <- tabular(d) |>
    row_groups(by = "grp") |>
    paginate(keep_together = "grp") |>
    preset(font_size = 24L)
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  # No per-page comment or horizontal-rule separator (chrome `----`
  # only fires when pagehead/pagefoot is populated; this fixture has
  # neither).
  expect_false(any(grepl("<!-- page", lines, fixed = TRUE)))
  expect_false(any(grepl("^----$", lines)))
  # Exactly one alignment row across the whole document — the
  # header block emits ONCE for the panel, not once per vertical
  # page.
  expect_identical(length(grep("^\\| :", lines)), 1L)
  # Every numeric data row from the input appears in the body. The
  # body cell may carry leading whitespace from auto group-band
  # indent (data_depth = 1 under the single grouping key
  # column), so match the numeric followed by `|` rather than the
  # cell-aligned literal.
  for (n in seq_len(24L)) {
    expect_true(
      any(grepl(sprintf("\\b%d\\b *\\|", n), lines, perl = TRUE)),
      info = sprintf("missing row n = %d", n)
    )
  }
})

# ---- Faux page chrome (pagehead / pagefoot bands) ------------------

test_that("pagehead renders as faux chrome at top of document", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = "Protocol: XYZ",
        center = "Draft",
        right = "Page {page} of {npages}"
      )
    )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  # First non-empty line is the chrome row.
  expect_match(
    lines[[1L]],
    "Protocol: XYZ \\| Draft \\| Page 1 of 1"
  )
  # Followed by `----` rule before the title block.
  expect_true(any(grepl("^----$", lines[1:5])))
})

test_that("pagefoot renders as faux chrome at bottom of document", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagefoot = list(left = "Program: tool.R", right = "24MAY2026")
    )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  # Last non-empty line is the chrome row.
  tail_lines <- tail(lines[nzchar(lines)], 2L)
  expect_true(any(grepl("Program: tool.R", tail_lines, fixed = TRUE)))
  expect_true(any(grepl("24MAY2026", tail_lines, fixed = TRUE)))
})

test_that("empty pagehead / pagefoot emits no chrome bands", {
  spec <- tabular(data.frame(x = 1:3))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_false(grepl("Protocol", txt, fixed = TRUE))
  expect_false(grepl("Program:", txt, fixed = TRUE))
})

test_that("continuation marker is a no-op for MD output", {
  d <- data.frame(
    grp = rep(letters[1:6], each = 4L),
    x = seq_len(24L)
  )
  spec <- tabular(d) |>
    row_groups(by = "grp") |>
    paginate(keep_together = "grp", continuation = "(continued)") |>
    preset(font_size = 24L)
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  txt <- paste(readLines(out), collapse = "\n")
  expect_false(grepl("(continued)", txt, fixed = TRUE))
})

test_that("horizontal panels collapse to one pipe table with a Panel note row (continuous)", {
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
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  txt <- paste(lines, collapse = "\n")
  # Markdown has no page width: ONE pipe table -> ONE alignment row.
  expect_identical(length(grep("^\\| :", lines)), 1L)
  # The panels are named above the label of each of their columns.
  expect_match(txt, "| *Panel 1*<br/>c1 |", fixed = TRUE)
  expect_match(txt, "| *Panel 2*<br/>c4 |", fixed = TRUE)
  # No inter-page comment or rule between panels.
  expect_false(any(grepl("<!-- page", lines, fixed = TRUE)))
})

# How GitHub reads the file: the header cells, and the text outside the table.
gfm <- function(spec) {
  out <- withr::local_tempfile(fileext = ".md")
  suppressMessages(emit(spec, out))
  doc <- xml2::read_html(commonmark::markdown_html(
    enc2utf8(readLines(out, encoding = "UTF-8")),
    extensions = TRUE
  ))
  head <- xml2::xml_find_all(doc, "//thead/tr")
  list(
    rows = length(head),
    head = vapply(
      xml2::xml_find_all(head, "./th"),
      \(th) {
        text <- xml2::xml_find_all(th, ".//text()")
        paste(trimws(xml2::xml_text(text)), collapse = "/")
      },
      ""
    ),
    outside = xml2::xml_text(xml2::xml_find_all(doc, "//p"))
  )
}

test_that("headings over several columns are in the table (#97)", {
  skip_if_not_installed("commonmark")
  skip_if_not_installed("xml2")
  arms <- c("placebo", "drug_50", "drug_100")
  spec <- tabular(head(cdisc_saf_demo[c("stat_label", arms)], 2)) |>
    define_cols(label = c(stat_label = "Statistic", placebo = "Placebo")) |>
    spanners(
      "Treatment" = list("placebo", "Active" = c("drug_50", "drug_100"))
    )
  got <- gfm(spec)
  expect_identical(got$rows, 1L)
  expect_identical(
    got$head,
    c(
      "Statistic",
      "Treatment/Placebo",
      "Treatment/Active/drug_50",
      "Treatment/Active/drug_100"
    )
  )
  expect_length(got$outside, 0L)
})

test_that("the names of panels are in the table (#97)", {
  skip_if_not_installed("commonmark")
  skip_if_not_installed("xml2")
  spec <- tabular(head(
    cdisc_saf_demo[c("stat_label", "placebo", "drug_50")],
    2
  )) |>
    paginate(panels = 2L, repeat_cols = "stat_label")
  got <- gfm(spec)
  expect_identical(
    got$head,
    c("stat_label", "Panel 1/placebo", "Panel 2/drug_50")
  )
  expect_length(got$outside, 0L)
})

test_that("subgroup banner emits inline as a bold line before its row block", {
  d <- data.frame(
    g = c("A", "A", "B", "B"),
    x = 1:4
  )
  spec <- tabular(d) |> subgroup("g")
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  # The default banner template renders the group label in bold
  # (e.g. "**g: A**"). It must appear in the output.
  expect_true(any(grepl("\\*\\*.+\\*\\*", lines)))
})

test_that("subgroup banner weight follows subgroup banner (#edge12)", {
  d <- data.frame(g = c("A", "A", "B", "B"), x = 1:4)
  off <- tabular(d) |>
    subgroup("g") |>
    style(part = "subgroup", bold = FALSE)
  out <- withr::local_tempfile(fileext = ".md")
  emit(off, out)
  txt <- paste(readLines(out), collapse = "\n")
  # bold = FALSE drops the `**` emphasis on the banner.
  expect_false(grepl("\\*\\*", txt))
  # italic = TRUE adds single-`*` emphasis.
  ital <- tabular(d) |>
    subgroup("g") |>
    style(part = "subgroup", bold = FALSE, italic = TRUE)
  out2 <- withr::local_tempfile(fileext = ".md")
  emit(ital, out2)
  expect_match(paste(readLines(out2), collapse = "\n"), "\\*[^*]+\\*")
})

test_that("Markdown warns once per render when a group-header carries colour (#edge13)", {
  d <- data.frame(
    soc = c("Infections", "Infections"),
    label = c("Pneumonia", "Sepsis"),
    x = 1:2
  )
  spec <- tabular(d) |>
    define_cols(label, label = "PT") |>
    row_groups(by = "soc") |>
    style(part = "group", color = "#FF0000")
  out <- withr::local_tempfile(fileext = ".md")
  warns <- character()
  withCallingHandlers(
    emit(spec, out),
    tabular_warning_fidelity = function(w) {
      warns <<- c(warns, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  # Two header rows, one colour each, but dedup -> a single warning.
  expect_length(warns, 1L)
  # A second render in the same session warns again (reset at emit entry).
  out2 <- withr::local_tempfile(fileext = ".md")
  warns2 <- character()
  withCallingHandlers(
    emit(spec, out2),
    tabular_warning_fidelity = function(w) {
      warns2 <<- c(warns2, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(warns2, 1L)
})

# ---------------------------------------------------------------------
# Edge: zero-row data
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
  lines <- tabular:::.render_md_grid(fake)
  expect_true(any(grepl("Nothing here", lines, fixed = TRUE)))
  expect_true("# Title" %in% lines)
  expect_true("Foot" %in% lines)
})

test_that("zero-row spec renders header + alignment + empty message line", {
  spec <- tabular(data.frame(x = integer(0L), y = character(0L)))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl("^\\| x \\| y \\|", lines)))
  expect_true(any(grepl("^\\| :---", lines)))
  # The message rides a <div align> wrapper below the (closed) pipe table.
  expect_true(any(grepl(
    "<div align=\"center\">No data available to report</div>",
    lines,
    fixed = TRUE
  )))
})

test_that("Markdown empty message honours empty_text", {
  spec <- tabular(
    data.frame(x = integer(0L), y = character(0L)),
    empty_text = "None."
  )
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  expect_true(any(grepl(
    "<div align=\"center\">None.</div>",
    lines,
    fixed = TRUE
  )))
})

# ---------------------------------------------------------------------
# Cell escape helpers
# ---------------------------------------------------------------------

test_that(".md_escape_cell handles NA / NULL", {
  expect_identical(tabular:::.md_escape_cell(NA), "")
  expect_identical(tabular:::.md_escape_cell(NULL), "")
  expect_identical(tabular:::.md_escape_cell("plain"), "plain")
})

test_that(".md_escape_cell escapes pipes and CRLF / LF newlines", {
  expect_identical(tabular:::.md_escape_cell("a|b"), "a\\|b")
  expect_identical(tabular:::.md_escape_cell("a\r\nb"), "a<br/>b")
  expect_identical(tabular:::.md_escape_cell("a\nb"), "a<br/>b")
})

test_that(".render_md_inline returns '' on non-inline_ast input", {
  expect_identical(tabular:::.render_md_inline("not an ast"), "")
})

test_that(".render_md_run falls through to text for unknown types", {
  # Unknown run types are filtered by the inline_ast validator at
  # construction, but the renderer keeps a fallback in case a
  # backend hands one in directly.
  fake_run <- list(type = "totally_unknown_type", text = "fallback")
  expect_identical(tabular:::.render_md_run(fake_run), "fallback")
})

test_that("backend_md() is callable directly with a grid + file", {
  spec <- tabular(data.frame(x = 1L), titles = "T")
  grid <- as_grid(spec)
  out <- withr::local_tempfile(fileext = ".md")
  tabular:::backend_md(grid, out)
  expect_true(file.exists(out))
  expect_true(any(grepl("^# T", readLines(out))))
})

test_that(".render_md_run keeps a span's text and names the lost colour", {
  ast <- .parse_inline(text_html("<span style='color:red'>red</span>"))
  expect_warning(out <- tabular:::.render_md_inline(ast), "color")
  expect_identical(out, "red")
})

test_that(".render_md_children returns '' on empty children list", {
  expect_identical(tabular:::.render_md_children(list()), "")
})

test_that(".md_escape_inline handles NA / NULL", {
  expect_identical(tabular:::.md_escape_inline(NA), "")
  expect_identical(tabular:::.md_escape_inline(NULL), "")
  expect_identical(tabular:::.md_escape_inline("a|b"), "a\\|b")
})

test_that(".render_md_col_labels_row falls back to column name on missing AST", {
  out <- tabular:::.render_md_col_labels_row(
    col_labels_ast = list(),
    col_names_visible = c("x", "y")
  )
  expect_identical(out, c("x", "y"))
})

test_that(".render_md_link emits the optional title attribute when set", {
  run <- list(
    type = "link",
    href = "https://x.com",
    title = "Tip",
    children = list(list(type = "plain", text = "hi"))
  )
  expect_identical(
    tabular:::.render_md_link(run),
    '[hi](https://x.com "Tip")'
  )
})

# ---------------------------------------------------------------------
# Snapshot pin on the golden pipeline
# ---------------------------------------------------------------------

test_that("cdisc_saf_demo golden pipeline matches the pinned .md snapshot", {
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
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  expect_snapshot_file(out, "saf_demo_golden.md")
})

# ---------------------------------------------------------------------
# chrome_style cascade — `style(part = )`
# must reach the MD output for the blank-line spacing knobs. (Pure
# Markdown has no native chrome styling for fonts/colors.)
# ---------------------------------------------------------------------

test_that("style(part = 'title', blank_above = 3) emits three blank lines above the title", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Demo"
  ) |>
    style(part = "title", blank_above = 3L)
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  md <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # 3 blank lines = at least 3 consecutive `\n` characters somewhere
  # before the `# Demo` line.
  pre_title <- sub("(.*?)# Demo.*", "\\1", md)
  expect_match(pre_title, "\\n\\n\\n", fixed = FALSE)
})

# ---------------------------------------------------------------------
# Change C: Markdown keeps the engine text-prefix (no native padding)
# ---------------------------------------------------------------------

test_that("Markdown preserves leading-space prefix on indented data rows (Change C)", {
  df <- data.frame(
    soc = c("CARDIAC", "CARDIAC", "GI", "GI"),
    label = c(
      "CARDIAC",
      "Atrial fibrillation",
      "GI",
      "Nausea"
    ),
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
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  md <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # PT rows keep the engine-baked indent in the rendered cell; under
  # whitespace preservation (default) it is rewritten to `&nbsp;` so the
  # nesting survives the GFM -> HTML render.
  expect_true(grepl("Atrial fibrillation", md, fixed = TRUE))
  expect_match(md, "&nbsp;&nbsp;Atrial fibrillation", perl = FALSE)
  # Header rows (CARDIAC / GI) carry NO leading-space prefix.
  expect_match(md, "(?m)^\\| CARDIAC ", perl = TRUE)
})

# ---------------------------------------------------------------------
# Change D: is_header_row / is_blank_row branching in Markdown (GFM
# fallback — no native row-spanning; bold cell 1 + &nbsp; trailing).
# ---------------------------------------------------------------------

test_that("Markdown emits bold cell-1 + &nbsp; trailing for header rows (Change D)", {
  df <- data.frame(
    group_label = c(
      "Best Overall Response",
      "Best Overall Response",
      "Objective Response Rate",
      "Objective Response Rate"
    ),
    stat_label = c("CR", "PR", "ORR (CR + PR)", "95% CI"),
    placebo = c("1", "1", "2", "(0.3, 8.1)"),
    drug_50 = c("1", "0", "1", "(0.0, 6.5)"),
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
    row_groups(by = "group_label")
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  md <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Header rows: bold cell 1, &nbsp; in trailing cells.
  expect_match(
    md,
    "| **Best Overall Response** | &nbsp; | &nbsp; |",
    fixed = TRUE
  )
  expect_match(
    md,
    "| **Objective Response Rate** | &nbsp; | &nbsp; |",
    fixed = TRUE
  )
})

# ---------------------------------------------------------------------
# Change D: nested band headers prepend space-prefix on band-2+
# ---------------------------------------------------------------------

test_that("Markdown nested bands: band-1 header bold flush, band-2 header bold + space prefix (Change D)", {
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
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  md <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Band 1 ("Safety", depth 0) -> `| **Safety** | &nbsp; |`.
  expect_match(md, "| **Safety** | &nbsp; |", fixed = TRUE)
  # Band 2 ("AE", depth 1) -> `| &nbsp;&nbsp;**AE** | &nbsp; |` (the
  # indent rides OUTSIDE the bold span as `&nbsp;`; whitespace inside
  # `**` breaks CommonMark strong parsing).
  expect_match(md, "| &nbsp;&nbsp;**AE** | &nbsp; |", fixed = TRUE)
})

# --- header-band label scope (text-only; MD has no border concept) ---

test_that("MD scenario G: label repeats over the two drug arms (no border concept)", {
  md <- band_emit("G", "md")
  # Pipe-delimited GFM row: blank cells, then label twice (drug_50 +
  # drug_100), then blank. Tolerant regex over whitespace and label
  # text so the assertion does not depend on column-padding widths.
  expect_match(
    md,
    "Active Treatment[^|]*\\|[^|]*Active Treatment",
    perl = TRUE
  )
})

test_that(".md_escape_inline escapes literal asterisks so markers aren't reparsed (#cr7)", {
  # The footnote symbols scheme spills to a doubled glyph at the 7th
  # marker; "^**^" would otherwise read as a strong delimiter inside a
  # Pandoc superscript and corrupt the cell.
  expect_equal(tabular:::.md_escape_inline("**"), "\\*\\*")
  expect_equal(tabular:::.md_escape_inline("*"), "\\*")
  expect_equal(tabular:::.md_escape_inline("plain"), "plain")
})

test_that("whitespace='collapse' collapses runs in md title and footnotes (#cr5)", {
  mk <- function(ws) {
    tabular(
      data.frame(x = 1L),
      titles = "Pop:    Safety",
      footnotes = "Note:    spaced"
    ) |>
      preset(whitespace = ws)
  }
  fc <- withr::local_tempfile(fileext = ".md")
  emit(mk("collapse"), fc)
  txt_c <- paste(readLines(fc, warn = FALSE), collapse = "\n")
  # collapse: neither the title nor the footnote keeps nbsp runs
  expect_no_match(txt_c, "&nbsp;", fixed = TRUE)
  # preserve (control): nbsp runs survive in the chrome
  fp <- withr::local_tempfile(fileext = ".md")
  emit(mk("preserve"), fp)
  txt_p <- paste(readLines(fp, warn = FALSE), collapse = "\n")
  expect_match(txt_p, "&nbsp;", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Inter-section spacing gaps (Part 1: MD table title + footnote)
# ---------------------------------------------------------------------

test_that("markdown table title gap responds to preset(spacing=)", {
  d <- cdisc_saf_demo
  base <- readLines(
    emit(tabular(d, titles = "T"), withr::local_tempfile(fileext = ".md")),
    warn = FALSE
  )
  wide <- readLines(
    emit(
      tabular(d, titles = "T") |>
        preset(spacing = list(title = c(above = 4))),
      withr::local_tempfile(fileext = ".md")
    ),
    warn = FALSE
  )
  expect_false(identical(base, wide))
  # default above_title is 1; widening to 4 adds 3 blank lines
  expect_equal(sum(wide == "") - sum(base == ""), 3L)
})

test_that("markdown table footnote gap defaults to zero extra blanks", {
  d <- cdisc_saf_demo
  base <- readLines(
    emit(
      tabular(d, footnotes = "fn"),
      withr::local_tempfile(fileext = ".md")
    ),
    warn = FALSE
  )
  wide <- readLines(
    emit(
      tabular(d, footnotes = "fn") |>
        preset(spacing = list(footnote = c(above = 3))),
      withr::local_tempfile(fileext = ".md")
    ),
    warn = FALSE
  )
  # body_to_footnote default 0, so widening to 3 adds exactly 3 blanks
  expect_equal(sum(wide == "") - sum(base == ""), 3L)
})

test_that("nested MD section headers keep the indent outside the bold markers (#md-nested-header-bold)", {
  # A depth-1 section header rendered `**  Baseline**` — the leading
  # spaces inside the strong markers violate CommonMark's left-flanking
  # rule, so GitHub / pandoc / Quarto show literal asterisks instead of
  # bold. The indent must ride OUTSIDE the markers, as `&nbsp;` (a raw
  # space collapses in rendered HTML).
  spec <- tabular(cdisc_saf_vital) |>
    define_cols(
      label = c(
        param = "Parameter",
        visit = "Visit",
        stat_label = "Statistic",
        placebo = "Placebo"
      )
    ) |>
    define_cols(paramcd, visible = FALSE) |>
    row_groups(by = c("param", "visit"), skip = "param")
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out, warn = FALSE)
  header <- grep("Baseline", lines, value = TRUE)[[1L]]
  expect_match(header, "| &nbsp;&nbsp;**Baseline** |", fixed = TRUE)
  # Every nested visit header carries the prefix outside the markers;
  # no cell opens a strong span onto whitespace (`| **<space>`), the
  # exact shape CommonMark refuses to parse as bold.
  expect_false(any(grepl("| ** ", lines, fixed = TRUE)))
  week <- grep("Week 8", lines, value = TRUE)[[1L]]
  expect_match(week, "| &nbsp;&nbsp;**Week 8** |", fixed = TRUE)
  # Depth-0 header untouched.
  top <- grep("Diastolic", lines, value = TRUE)[[1L]]
  expect_match(top, "| **Diastolic Blood Pressure (mmHg)** |", fixed = TRUE)
})

test_that(".md_escape_inline keeps text from acting as Markdown or HTML", {
  esc <- tabular:::.md_escape_inline
  expect_identical(esc("<b>x</b> <!-- y"), "&lt;b>x&lt;/b> &lt;!-- y")
  expect_identical(esc("&lt; R&D"), "&amp;lt; R&D")
  expect_identical(esc("`x` ~~y~~"), "\\`x\\` \\~\\~y\\~\\~")
  expect_identical(esc("[a](b)"), "[a\\](b)")
  expect_identical(esc("_a_ b_c"), "\\_a\\_ b_c")
  # Pairs that would raise, lower or strike the text between them (#98).
  expect_identical(esc("x^2^ y^3"), "x\\^2\\^ y\\^3")
  expect_identical(esc("H~2~O ~5"), "H\\~2\\~O \\~5")
  # A line break is a tag in the file, not a blank.
  expect_identical(esc("10^9\n10^12"), "10\\^9\n10\\^12")
  expect_identical(esc("C:\\ "), "C:\\\\ ")
  expect_identical(tabular:::.md_escape_cell("\\  1"), "\\\\&nbsp; 1")
  # A backslash in the text cannot undo an escape.
  expect_identical(esc("\\*"), "\\\\\\*")
  # Text that Markdown leaves alone stays as it is.
  same <- c(
    "p <0.05",
    "ALT_U/L",
    "[1][3]",
    "C:\\data",
    "~5",
    "A & B",
    "10^9/L",
    "~5 and ~6",
    "a^ b^"
  )
  expect_identical(vapply(same, esc, "", USE.NAMES = FALSE), same)
  # Cells use the same rules.
  expect_identical(tabular:::.md_escape_cell("<b>*"), "&lt;b>\\*")
})

test_that("a footnote that starts with a Markdown sign stays as typed (#98)", {
  notes <- c(
    "# Percentages",
    "> 3 x ULN",
    "- no",
    "+ yes",
    "1. one",
    "2) two",
    "---"
  )
  # These do not act at the start of a line.
  same <- c("#1 of 2", "-5 to 5", "+/- 2 days", "1.5 x ULN", "1 First note.")
  spec <- tabular(data.frame(a = 1), footnotes = c(notes, same))
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  lines <- readLines(out)
  got <- lines[nzchar(lines) & !startsWith(lines, "|")]
  expect_identical(
    got,
    c(
      "\\# Percentages",
      "\\> 3 x ULN",
      "\\- no",
      "\\+ yes",
      "1\\. one",
      "2\\) two",
      "\\---",
      same
    )
  )
})

test_that("page header lines are in the order of the other formats (#99)", {
  spec <- tabular(data.frame(a = 1)) |>
    preset(
      pagehead = list(left = c("ONE", "TWO")),
      pagefoot = list(left = c("THREE", "FOUR"))
    )
  order_in <- function(ext) {
    out <- withr::local_tempfile(fileext = ext)
    emit(spec, out)
    text <- paste(readLines(out, warn = FALSE), collapse = "\n")
    regmatches(text, gregexpr("ONE|TWO|THREE|FOUR", text))[[1L]]
  }
  # The first line of the header stands nearest the table.
  expect_identical(order_in(".md"), c("TWO", "ONE", "THREE", "FOUR"))
  expect_identical(order_in(".md"), order_in(".rtf"))
})

test_that("a backslash at the end of a text or line does not break the next mark (#98)", {
  spec <- tabular(data.frame(a = c("C:\\", "C:\\\nnext", "C:\\data"))) |>
    style(rows = 1, bold = TRUE)
  out <- withr::local_tempfile(fileext = ".md")
  emit(spec, out)
  expect_identical(
    readLines(out)[-(1:2)],
    c("| **C:\\\\** |", "| C:\\\\<br/>next |", "| C:\\data |")
  )
})

test_that("signs inside code stay as typed (#98)", {
  got <- function(x) {
    out <- withr::local_tempfile(fileext = ".md")
    emit(tabular(data.frame(a = 1), titles = text_md(x)), out)
    sub("# ", "", readLines(out)[[2L]])
  }
  expect_identical(got("`a*b_`"), "`a*b_`")
  expect_identical(got("`` a`b ``"), "`` a`b ``")
})
