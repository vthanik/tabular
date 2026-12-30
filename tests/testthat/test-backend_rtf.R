# Too slow for the time limit on CRAN; GitHub checks it on every change.
skip_on_cran()

# backend_rtf — RTF 1.9.1 native backend. Covers registry wiring,
# document shell, font table, section definition, page-band
# emission with growth-direction semantics, header bands, body
# cells with inline AST, escaping, multi-page pagination, and a
# golden snapshot pinned on the canonical cdisc_saf_demo pipeline.

# Convenience helper: emit a spec to a tempfile and read the RTF
# back as one long string for substring assertions. Keeps the
# test code dense without sacrificing readability.
.rtf_emit_text <- function(spec, file = NULL) {
  if (is.null(file)) {
    file <- withr::local_tempfile(
      fileext = ".rtf",
      .local_envir = parent.frame()
    )
  }
  emit(spec, file)
  paste(readLines(file, warn = FALSE), collapse = "\n")
}

# ---------------------------------------------------------------------
# Registry wiring
# ---------------------------------------------------------------------

test_that("backend_rtf is registered under 'rtf'", {
  expect_true(tabular:::.has_backend("rtf"))
  expect_true("rtf" %in% tabular:::.registered_backend_formats())
})

# ---------------------------------------------------------------------
# End-to-end emit
# ---------------------------------------------------------------------

test_that("emit() to .rtf produces a non-empty RTF document", {
  spec <- tabular(data.frame(x = 1:3))
  out <- withr::local_tempfile(fileext = ".rtf")
  result <- emit(spec, out)
  expect_identical(result, out)
  expect_gt(file.size(out), 0L)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_true(startsWith(rtf, "{\\rtf1\\ansi"))
  expect_true(endsWith(rtf, "}"))
})

test_that("backend_rtf() is callable directly with a grid + file", {
  grid <- as_grid(tabular(data.frame(x = 1:3)))
  out <- withr::local_tempfile(fileext = ".rtf")
  result <- backend_rtf(grid, out)
  expect_identical(result, out)
  expect_true(file.exists(out))
})

# ---------------------------------------------------------------------
# Preamble — font table + section definition
# ---------------------------------------------------------------------

test_that("font table emits {\\fonttbl} with body + mono entries", {
  # Default body is mono, so \f0 (body) and \f1 (mono fallback)
  # both carry \fmodern. Switch to serif to confirm \f0 carries
  # \froman while \f1 stays \fmodern.
  rtf_default <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  expect_true(grepl("{\\fonttbl", rtf_default, fixed = TRUE))
  expect_true(grepl("\\f0\\fmodern", rtf_default, fixed = TRUE))
  expect_true(grepl("\\f1\\fmodern", rtf_default, fixed = TRUE))

  rtf_serif <- .rtf_emit_text(
    tabular(data.frame(x = 1:3)) |> preset(font_family = "serif")
  )
  expect_true(grepl("\\f0\\froman", rtf_serif, fixed = TRUE))
  expect_true(grepl("\\f1\\fmodern", rtf_serif, fixed = TRUE))
})

test_that("font_family = sans switches body class to \\fswiss", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_family = "sans")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\f0\\fswiss", rtf, fixed = TRUE))
})

test_that("font_family = mono switches body class to \\fmodern", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_family = "mono")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\f0\\fmodern", rtf, fixed = TRUE))
})

test_that("font_family explicit mono stack leads \\f0 with the named face, \\fmodern", {
  # Regression: a multi-element mono stack was spliced apart by a flat
  # c(body_family, "mono", extras) in .rtf_collect_fonts, so \f0 led
  # with the Linux-first default (Liberation Mono) and carried \froman
  # (serif) -- Word then substituted a SERIF face for a request that
  # was explicitly Courier New mono. The user's first choice must lead
  # \f0 verbatim, classed \fmodern (parity with the DOCX `modern` class)
  # and fixed-pitch (\fprq1).
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_family = c("Courier New", "Liberation Mono", "Courier"))
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl(
    "{\\f0\\fmodern\\fprq1 Courier New{\\*\\falt Liberation Mono};}",
    rtf,
    fixed = TRUE
  ))
  # The Linux-first default must NOT lead \f0 any more.
  expect_false(grepl(
    "\\f0\\fmodern\\fprq1 Liberation Mono",
    rtf,
    fixed = TRUE
  ))
  expect_false(grepl("\\f0\\froman", rtf, fixed = TRUE))
})

test_that("font_family mono stack classes \\fmodern even mixed with a generic", {
  # c("Courier New", "mono") is mono-intended; classify it \fmodern,
  # the same class DOCX gives it, not the old serif fallback.
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_family = c("Courier New", "mono"))
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\f0\\fmodern", rtf, fixed = TRUE))
  expect_true(grepl("\\f0\\fmodern\\fprq1 Courier New", rtf, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Font table — Office-first chain + \*\falt fallback for Word
# ---------------------------------------------------------------------

test_that("default mono leads with Courier New as \\f0 body", {
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  # \fprq1: a mono body declares FIXED pitch, matching the \f1 mono slot
  # and the \f2+ extras (which already derive pitch from class).
  expect_true(grepl(
    "{\\f0\\fmodern\\fprq1 Courier New",
    rtf,
    fixed = TRUE
  ))
})

test_that("default mono emits {\\*\\falt Courier} in body font definition", {
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  expect_true(grepl(
    "Courier New{\\*\\falt Courier}",
    rtf,
    fixed = TRUE
  ))
})

test_that("explicit serif leads with Times New Roman + Times fallback", {
  rtf <- .rtf_emit_text(
    tabular(data.frame(x = 1:3)) |> preset(font_family = "serif")
  )
  expect_true(grepl(
    "{\\f0\\froman\\fprq2 Times New Roman",
    rtf,
    fixed = TRUE
  ))
  expect_true(grepl(
    "Times New Roman{\\*\\falt Times}",
    rtf,
    fixed = TRUE
  ))
})

test_that("sans family emits {\\*\\falt Helvetica} in body font definition", {
  spec <- tabular(data.frame(x = 1:3)) |> preset(font_family = "sans")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl(
    "Arial{\\*\\falt Helvetica}",
    rtf,
    fixed = TRUE
  ))
})

test_that("mono \\f1 carries {\\*\\falt Courier} on every render", {
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  expect_true(grepl(
    "{\\f1\\fmodern\\fprq1 Courier New{\\*\\falt Courier}",
    rtf,
    fixed = TRUE
  ))
})

test_that("single-entry chain (non-aliased named font) emits NO \\*\\falt", {
  spec <- tabular(data.frame(x = 1:3)) |> preset(font_family = "Inter")
  rtf <- .rtf_emit_text(spec)
  # Body font is "Inter" with no fallback
  expect_true(grepl("\\f0\\froman\\fprq2 Inter;", rtf, fixed = TRUE))
  # No \*\falt for the Inter line specifically — check via regex
  inter_line <- regmatches(
    rtf,
    regexpr("\\{\\\\f0\\\\froman\\\\fprq2 Inter[^;]*;\\}", rtf, perl = TRUE)
  )
  expect_false(grepl("\\*\\falt", inter_line, fixed = TRUE))
})

test_that("PS-era alias 'Times' renders as Times New Roman body with Times fallback", {
  spec <- tabular(data.frame(x = 1:3)) |> preset(font_family = "Times")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl(
    "Times New Roman{\\*\\falt Times}",
    rtf,
    fixed = TRUE
  ))
})

test_that("font_size emits \\fsN at body where N = 2*points", {
  spec <- tabular(data.frame(x = 1:3)) |> preset(font_size = 10)
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\fs20", rtf, fixed = TRUE))
})

test_that("single-panel table emits no bare \\sect (no phantom blank page)", {
  # Regression: .render_rtf_panel suffixed a bare \sect after every
  # panel including the last, opening an empty trailing section that
  # Word renders as a phantom blank page. A single-panel table must
  # emit ZERO section breaks and end on the sized closing paragraph
  # directly (explicit \fs so it renders no taller than one body row).
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  sect_lines <- grep("^\\\\sect$", strsplit(rtf, "\n")[[1L]])
  expect_length(sect_lines, 0L)
  expect_true(endsWith(rtf, "\\pard\\plain\\sl-20\\slmult0\\fs2\\par\n}"))
})

test_that("multi-panel table emits one \\sect SEPARATOR between panels", {
  # n panels -> n-1 section breaks (separators), n \sectd\sbkpage
  # (one section def per panel), and no trailing break.
  wide <- data.frame(id = c("A", "B", "C"))
  for (k in 1:8) {
    wide[[paste0("col", k)]] <- sprintf("%0.1f", (1:3) * k)
  }
  spec <- tabular(wide) |>
    define_cols(id, width = "1in") |>
    paginate(panels = 2L)
  rtf <- .rtf_emit_text(spec)
  lines <- strsplit(rtf, "\n")[[1L]]
  expect_length(grep("^\\\\sect$", lines), 1L)
  expect_length(grep("\\\\sectd\\\\sbkpage", lines), 2L)
  expect_true(endsWith(rtf, "\\pard\\plain\\sl-20\\slmult0\\fs2\\par\n}"))
})

test_that("section def emits letter landscape by default in twips", {
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  # Letter landscape: 15840 x 12240 twips, with \lndscpsxn marker
  expect_true(grepl("\\pgwsxn15840\\pghsxn12240", rtf, fixed = TRUE))
  expect_true(grepl("\\lndscpsxn", rtf, fixed = TRUE))
})

test_that("section def emits letter portrait dimensions when explicit", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(orientation = "portrait")
  rtf <- .rtf_emit_text(spec)
  expect_false(grepl("\\lndscpsxn", rtf, fixed = TRUE))
  expect_true(grepl("\\pgwsxn12240\\pghsxn15840", rtf, fixed = TRUE))
})

test_that("section def emits A4 paper dimensions when paper_size = 'a4'", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(paper_size = "a4", orientation = "portrait")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\pgwsxn11906\\pghsxn16838", rtf, fixed = TRUE))
})

test_that("margins translate to twips on all four sides", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(margins = c(1, 0.5, 1, 0.5))
  rtf <- .rtf_emit_text(spec)
  # 1in = 1440 twips, 0.5in = 720 twips
  expect_true(grepl("\\margt1440", rtf, fixed = TRUE))
  expect_true(grepl("\\margr720", rtf, fixed = TRUE))
  expect_true(grepl("\\margb1440", rtf, fixed = TRUE))
  expect_true(grepl("\\margl720", rtf, fixed = TRUE))
})

test_that("margins accept character with TeX unit suffix", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(margins = c("2cm", "1cm", "2cm", "1cm"))
  rtf <- .rtf_emit_text(spec)
  # 2cm ≈ 1134 twips; 1cm ≈ 567 twips
  expect_true(grepl("\\margt1134", rtf, fixed = TRUE))
  expect_true(grepl("\\margr567", rtf, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Page bands — {\header} / {\footer}
# ---------------------------------------------------------------------

test_that("empty pagehead / pagefoot emits no header/footer groups", {
  rtf <- .rtf_emit_text(tabular(data.frame(x = 1:3)))
  expect_false(grepl("{\\header", rtf, fixed = TRUE))
  expect_false(grepl("{\\footer", rtf, fixed = TRUE))
  expect_false(grepl("\\headery", rtf, fixed = TRUE))
  expect_false(grepl("\\footery", rtf, fixed = TRUE))
})

test_that("populated pagehead emits {\\header} group + \\headery reservation", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      pagehead = list(
        left = "Protocol: ABC-123",
        right = "Page {page} of {npages}"
      )
    )
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("{\\header", rtf, fixed = TRUE))
  expect_true(grepl("\\headery", rtf, fixed = TRUE))
  # Page tokens resolved to PAGE / NUMPAGES field codes
  expect_true(grepl("{\\field{\\*\\fldinst PAGE}}", rtf, fixed = TRUE))
  expect_true(grepl("{\\field{\\*\\fldinst NUMPAGES}}", rtf, fixed = TRUE))
  expect_false(grepl("{page}", rtf, fixed = TRUE))
})

test_that("multi-row pagehead reserves one body line PER row in \\headery", {
  # Regression: \headery reserved a single line regardless of how many
  # rows the running header had, so a 2-row header bled one line back
  # into the body and tipped a full-page table (or its trailing
  # paragraph) onto a phantom second page. With letter margins
  # (top = 1 in = 1440 twips) and font_size 8 (one line = 8*28 = 224),
  # a 1-row header reserves 1440-224 = 1216 and a 2-row header
  # 1440-448 = 992.
  one_row <- tabular(data.frame(x = 1:3)) |>
    preset(
      font_size = 8,
      margins = 1,
      pagehead = list(left = "Protocol: ABC-123")
    )
  two_row <- tabular(data.frame(x = 1:3)) |>
    preset(
      font_size = 8,
      margins = 1,
      pagehead = list(
        left = c("Analysis Set: Safety", "Protocol: ABC-123"),
        right = c("Data as of 01JAN2026", "Page {page} of {npages}")
      )
    )
  expect_true(grepl("\\headery1216", .rtf_emit_text(one_row), fixed = TRUE))
  expect_true(grepl("\\headery992", .rtf_emit_text(two_row), fixed = TRUE))
})

test_that("populated pagefoot emits {\\footer} group + \\footery reservation", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagefoot = list(left = "{program}", right = "{datetime}"))
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("{\\footer", rtf, fixed = TRUE))
  expect_true(grepl("\\footery", rtf, fixed = TRUE))
})

test_that("multi-row pagehead emits one table row per band row in REVERSE order", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagehead = list(left = c("Body edge row", "Far from body row")))
  rtf <- .rtf_emit_text(spec)
  # Extract the {\header} group only
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\header[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  expect_true(grepl("Body edge row", m, fixed = TRUE))
  expect_true(grepl("Far from body row", m, fixed = TRUE))
  # REVERSE: "Far from body row" appears before "Body edge row"
  expect_lt(regexpr("Far from body row", m), regexpr("Body edge row", m))
  # Two band rows -> two \row tokens inside {\header}
  expect_identical(length(gregexpr("\\\\row", m, perl = TRUE)[[1L]]), 2L)
})

test_that("multi-row pagefoot emits one table row per band row in FORWARD order", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagefoot = list(left = c("Body edge row", "Far from body row")))
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\footer[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  expect_lt(regexpr("Body edge row", m), regexpr("Far from body row", m))
})

test_that("page-band NULL slots collapse (no \\cell for empty slot)", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagehead = list(left = "Only left"))
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\header[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  # Only one cell -> one \cell + one \cellx + one \row inside the header
  expect_identical(length(gregexpr("\\\\cell\\b", m, perl = TRUE)[[1L]]), 1L)
})

test_that("inline AST formatting survives into the page band (bold)", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(pagehead = list(left = text_md("**Bold protocol**")))
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\header[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  expect_true(grepl("{\\b Bold protocol}", m, fixed = TRUE))
})

test_that("pagehead chrome inherits preset font_size, not RTF default 12pt", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_size = 8, pagehead = list(left = "Protocol: ABC-123"))
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\header[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  # font_size 8 -> \fs16; without the fix the chrome cell carries no \fsN
  # and Word renders it at the RTF default 12pt.
  expect_true(grepl("\\fs16", m, fixed = TRUE))
})

test_that("pagefoot chrome inherits preset font_size; family unaffected", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(
      font_size = 8,
      font_family = "sans",
      pagefoot = list(left = "{program}")
    )
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\footer[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  expect_true(grepl("\\fs16", m, fixed = TRUE))
})

test_that("explicit style() on pagehead overrides the inherited preset size", {
  spec <- tabular(data.frame(x = 1:3)) |>
    preset(font_size = 8, pagehead = list(left = "Protocol")) |>
    style(cols = left, part = "pagehead", font_size = 14)
  rtf <- .rtf_emit_text(spec)
  m <- regmatches(
    rtf,
    regexpr("\\{\\\\header[\\s\\S]*?\\n\\}", rtf, perl = TRUE)
  )
  # Both the inherited base (\fs16) and the explicit override (\fs28) are
  # emitted; RTF is last-wins, so the base must come BEFORE the override.
  expect_true(grepl("\\fs28", m, fixed = TRUE))
  expect_lt(
    regexpr("\\fs16", m, fixed = TRUE),
    regexpr("\\fs28", m, fixed = TRUE)
  )
})

test_that("RTF blank spacer rows re-stamp preset font size, not RTF 12pt default", {
  # Section group columns synthesise a blank-gap row between blocks. That
  # row resets with \plain; if it omits \fsN it reverts to the RTF 12pt
  # default and the spacer line prints taller than the 8pt body (Word shows
  # 12 in the size box on the blank line). It must carry the body \fsN.
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    preset(font_size = 8)
  rtf <- .rtf_emit_text(spec)
  # Buggy blank-row first cell was "\pard\plain\intbl\ql\cell" (no \fsN).
  expect_no_match(rtf, "\\pard\\plain\\intbl\\ql\\cell", fixed = TRUE)
  # The fixed blank row carries \fs16 (8pt) before the \ql alignment token.
  expect_match(rtf, "\\pard\\plain\\intbl\\fs16", fixed = TRUE)
})

test_that("RTF footnote + non-repeating-title spacers re-stamp font size", {
  # foot_pad (the blank line above the footnote block) and the
  # non-repeating-title spacer both reset with \plain; if they omit \fsN
  # they revert to the RTF 12pt default and print taller than the 8pt
  # body. Both must carry the body \fsN, like the in-table blank rows.
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 1", "A subtitle"),
    footnotes = "Note: a footnote."
  ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    paginate(repeat_content = "footnotes") |>
    preset(font_size = 8, spacing = list(footnote = c(above = 1L)))
  rtf <- .rtf_emit_text(spec)
  # No bare 12pt spacer paragraph survives (foot_pad or title pad).
  expect_no_match(rtf, "\\pard\\plain\\par", fixed = TRUE)
  # The spacer paragraphs carry the body \fs16 (8pt).
  expect_match(rtf, "\\pard\\plain\\fs16\\par", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Header bands + body cells
# ---------------------------------------------------------------------

test_that("body cell alignment maps to \\ql / \\qc / \\qr / decimal -> \\qc", {
  spec <- tabular(data.frame(L = 1, C = 1, R = 1, D = 1.5)) |>
    define_cols(L, align = "left") |>
    define_cols(C, align = "center") |>
    define_cols(R, align = "right") |>
    define_cols(D, align = "decimal")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\ql", rtf, fixed = TRUE))
  expect_true(grepl("\\qc", rtf, fixed = TRUE))
  expect_true(grepl("\\qr", rtf, fixed = TRUE))
  # decimal centres (uniform NBSP padding from engine_decimal): the block
  # sits under the centred decimal header rather than hugging the right.
  expect_identical(tabular:::.rtf_align_token("decimal"), "\\qc")
})

test_that("multi-level header bands emit one row per band depth", {
  spec <- tabular(data.frame(a = 1, b = 1, c = 1)) |>
    spanners("Group X" = c("a", "b"))
  rtf <- .rtf_emit_text(spec)
  # The band row exists (a span "Group X" cell + a span over c)
  expect_true(grepl("Group X", rtf, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Inline AST renderer
# ---------------------------------------------------------------------

# Inline formatting renders correctly through the inline_ast path
# that drives titles, footnotes, col_spec labels, and page-band
# slots. Body cells go through cells_text (post-engine_decimal,
# flat string) — that path is a pre-existing limitation across
# all backends and out of scope here.

test_that("inline md bold in a title renders as {\\b ...}", {
  spec <- tabular(data.frame(x = 1:3), titles = text_md("**Heavy title**"))
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("{\\b Heavy title}", rtf, fixed = TRUE))
})

test_that("inline md italic in a footnote renders as {\\i ...}", {
  spec <- tabular(
    data.frame(x = 1:3),
    footnotes = text_md("Source: *italic note*")
  )
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("{\\i italic note}", rtf, fixed = TRUE))
})

test_that("inline html sup in a title renders as {\\super ... \\nosupersub}", {
  spec <- tabular(data.frame(x = 1), titles = text_html("x<sup>2</sup>"))
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("{\\super 2\\nosupersub}", rtf, fixed = TRUE))
})

test_that("inline newline inside multi-line label renders as \\line", {
  spec <- tabular(data.frame(x = 1)) |>
    define_cols(x, label = "Top\nBottom")
  rtf <- .rtf_emit_text(spec)
  expect_true(grepl("\\line", rtf, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Escaping
# ---------------------------------------------------------------------

test_that(".rtf_escape escapes backslash, braces, non-ASCII", {
  out <- tabular:::.rtf_escape("a\\b{c}d")
  expect_identical(out, "a\\\\b\\{c\\}d")
})

test_that(".rtf_escape encodes non-ASCII as signed \\uNNNN? escapes", {
  out <- tabular:::.rtf_escape("alphaá")
  # 0xe1 = 225 (< 32768, stays positive)
  expect_identical(out, "alpha\\u225?")
})

test_that(".rtf_escape encodes high BMP code points as signed (negative) escapes", {
  # U+5BB6 = 23478 (still positive); use U+8FBC (36796) for negative
  out <- tabular:::.rtf_escape(intToUtf8(36796L))
  expect_identical(out, "\\u-28740?")
})

test_that(".rtf_escape encodes supplementary-plane chars as UTF-16 surrogate pairs", {
  # U+1F389 (party popper emoji) -> surrogate pair D83C DF89
  out <- tabular:::.rtf_escape(intToUtf8(0x1F389L))
  expect_identical(out, "\\u-10180?\\u-8311?")
  # U+1D400 (mathematical bold A) -> surrogate pair D835 DC00
  out2 <- tabular:::.rtf_escape(intToUtf8(0x1D400L))
  expect_identical(out2, "\\u-10187?\\u-9216?")
})

test_that(".rtf_escape_cell turns embedded newline into \\line", {
  out <- tabular:::.rtf_escape_cell("line1\nline2")
  expect_true(grepl("line1\\line", out, fixed = TRUE))
  expect_false(grepl("\n", out, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Pagination — one \sect per render panel (native Word pagination)
# ---------------------------------------------------------------------

test_that("native RTF emits \\sect as an inter-panel SEPARATOR, not per page", {
  # Count bare `\sect` section breaks robustly (gregexpr returns -1, a
  # length-1 vector, for NO match -- so length() alone cannot tell 0
  # from 1). `\sect` separates panels: n panels -> n-1 breaks. A
  # trailing break would open an empty final section = phantom page.
  count_sect <- function(rtf) {
    sum(grepl("^\\\\sect$", strsplit(rtf, "\n")[[1L]]))
  }

  # Single panel: Word paginates the one continuous table natively, so
  # tabular emits ZERO section breaks however many vertical pages the
  # body spans (the old model forced one \sect per estimated page, plus
  # a trailing one that opened a blank page).
  spec <- tabular(data.frame(x = 1:500)) |>
    preset(font_size = 9, margins = 0.5) |>
    paginate()
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_identical(count_sect(rtf), 0L)

  # Two horizontal panels -> two sections joined by ONE \sect separator
  # (Word cannot reflow columns, so the column split is a genuine page
  # break). No trailing break, no phantom third section.
  wide <- tabular(data.frame(a = 1:3, b = 1:3, c = 1:3, d = 1:3)) |>
    paginate(panels = 2)
  out2 <- withr::local_tempfile(fileext = ".rtf")
  emit(wide, out2)
  rtf2 <- paste(readLines(out2, warn = FALSE), collapse = "\n")
  expect_identical(count_sect(rtf2), 1L)
})

test_that("native RTF emits one continuous table (no per-vertical-page \\sbkpage) (#2)", {
  # A long single-panel table is ONE section: exactly one \sectd\sbkpage,
  # not one per estimated vertical page. Word breaks the body itself.
  spec <- tabular(data.frame(x = 1:500)) |>
    preset(font_size = 9, margins = 0.5) |>
    paginate()
  rtf <- .rtf_emit_text(spec)
  sbk <- length(gregexpr("\\\\sbkpage", rtf, perl = TRUE)[[1L]])
  expect_identical(sbk, 1L)
})

test_that("spanner band carries \\trhdr so Word repeats it on every page (#1)", {
  spec <- tabular(data.frame(a = "x", b = "y")) |>
    define_cols(label = c(a = "A", b = "B")) |>
    spanners("Active Treatment" = c("a", "b"))
  rtf <- .rtf_emit_text(spec)
  # The band row that carries the spanner label is a \trhdr row.
  lines <- strsplit(rtf, "\n")[[1L]]
  band_line <- grep("Active Treatment", lines)[[1L]]
  trowd_before <- max(grep("\\\\trowd", lines[seq_len(band_line)]))
  expect_match(lines[[trowd_before]], "\\\\trhdr", fixed = FALSE)
})

test_that("merged rows keep the body \\cellx grid (\\clmgf/\\clmrg)", {
  # A spanner band over two columns merges via \clmgf + \clmrg and keeps
  # the same number of \cellx boundaries as a body row, so Word treats
  # the panel as one coherent table.
  spec <- tabular(data.frame(a = "x", b = "y")) |>
    define_cols(label = c(a = "A", b = "B")) |>
    spanners("Active Treatment" = c("a", "b"))
  rtf <- .rtf_emit_text(spec)
  lines <- strsplit(rtf, "\n")[[1L]]
  band_line <- grep("Active Treatment", lines)[[1L]]
  trowd_before <- max(grep("\\\\trowd", lines[seq_len(band_line)]))
  row_end <- trowd_before -
    1L +
    grep(
      "\\\\row",
      lines[trowd_before:length(lines)]
    )[[1L]]
  band_block <- lines[trowd_before:row_end]
  cellx_count <- sum(grepl("\\\\cellx", band_block))
  expect_identical(cellx_count, 2L) # both column boundaries present
  expect_true(any(grepl("\\\\clmgf", band_block)))
  expect_true(any(grepl("\\\\clmrg", band_block)))
})

test_that("group-aware keep: \\trkeep follows keep_with_next, not every row", {
  # keep_together glues a group; a row at a group boundary (keep FALSE)
  # carries no \trkeep, letting Word break there.
  df <- data.frame(
    soc = c("A", "A", "B", "B"),
    val = as.character(1:4),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df) |>
    define_cols(soc, label = "SOC") |>
    row_groups(by = "soc") |>
    paginate(keep_together = "soc")
  g <- tabular:::.resolve_spec_to_grid(
    spec,
    format = "rtf",
    call = rlang::caller_env()
  )
  keep <- g@pages[[1L]]$keep_with_next
  # Per-rendered-row keep: TRUE inside a group, FALSE at the boundary
  # between A and B and on the final row.
  expect_type(keep, "logical")
  expect_false(keep[[length(keep)]]) # last row never glues
  expect_true(any(!keep)) # at least one break point exists
})

test_that("table wider than the printable area warns", {
  spec <- tabular(data.frame(x = "a")) |>
    define_cols(x, width = "20in") |>
    preset(paper_size = "letter", margins = 1)
  expect_warning(
    .rtf_emit_text(spec),
    class = "tabular_warning_layout"
  )
})

test_that("proportional %% column widths split the \\cellx grid (end-to-end)", {
  # define_cols(width = "N%") is a documented end-user feature; verify it
  # reaches the paged RTF output, not just HTML / LaTeX. 25% / 75% ->
  # the second column is exactly 3x the first.
  spec <- tabular(data.frame(a = c("x", "y"), b = c("1", "2"))) |>
    define_cols(a, width = "25%") |>
    define_cols(b, width = "75%")
  rtf <- .rtf_emit_text(spec)
  stops <- sort(unique(as.integer(unlist(
    regmatches(rtf, gregexpr("(?<=\\\\cellx)[0-9]+", rtf, perl = TRUE))
  ))))
  expect_length(stops, 2L)
  col1 <- stops[[1L]]
  col2 <- stops[[2L]] - stops[[1L]]
  expect_equal(col2 / col1, 3, tolerance = 0.01)
})

test_that("non-inch unit column widths convert to twips (end-to-end)", {
  # define_cols(width = "2cm") -> engine converts to inches -> twips.
  # 2cm = 1134 twips, 3cm = 1701 twips (fixed, page-independent).
  spec <- tabular(data.frame(a = "x", b = "y")) |>
    define_cols(a, width = "2cm") |>
    define_cols(b, width = "3cm")
  rtf <- .rtf_emit_text(spec)
  stops <- sort(unique(as.integer(unlist(
    regmatches(rtf, gregexpr("(?<=\\\\cellx)[0-9]+", rtf, perl = TRUE))
  ))))
  expect_identical(stops[[1L]], 1134L)
  expect_identical(stops[[2L]] - stops[[1L]], 1701L)
})

test_that("split (non-native) grid concatenates into one continuous table", {
  # as_grid() (format = NA) keeps tabular's vertical split, so a tall
  # spec yields a multi-page grid. The RTF backend groups those pages
  # back into ONE continuous table per panel (the concat fallback path
  # the native emit() path never exercises, since it is unsplit).
  df <- data.frame(
    grp = rep(c("A", "B"), each = 20L),
    val = as.character(1:40)
  )
  spec <- tabular(df) |>
    define_cols(grp, label = "SOC") |>
    row_groups(by = "grp") |>
    preset(orientation = "portrait", font_size = 24) |>
    paginate()
  grid <- as_grid(spec) # non-native split: > 1 page
  expect_gt(length(grid@pages), 1L)
  rtf <- paste(tabular:::.render_rtf_doc(grid), collapse = "\n")
  # One section despite the multi-page grid, and the last data value
  # (page-N) survives the concatenation into the single table.
  sect <- length(gregexpr("\\\\sect\\b", rtf, perl = TRUE)[[1L]])
  expect_identical(sect, 1L)
  expect_match(rtf, "\\b40\\b", perl = TRUE)
})

test_that("an auto-numbered footnote survives pagination (marker + block)", {
  # A tall spec paginates to > 1 page; the marker rides a body cell that
  # lands on a later page and the marked-footnote block emits. Native
  # Word pagination owns per-page repetition (the footer is emitted once
  # in the byte stream and Word repeats it), so the block text appears
  # once. (LaTeX renders the block once; HTML is one continuous page.)
  df <- data.frame(
    label = paste0("PT ", sprintf("%02d", 1:40)),
    Total = as.character(1:40),
    n = c(rep(1L, 39L), 99L),
    stringsAsFactors = FALSE
  )
  spec <- tabular(df) |>
    define_cols(label = c(label = "PT", Total = "Total")) |>
    define_cols(n, visible = FALSE) |>
    preset(orientation = "portrait", font_size = 24) |>
    paginate() |>
    footnote("Last row note.", rows = n >= 50, cols = label)
  expect_gt(length(as_grid(spec)@pages), 1L)
  out <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(spec, out))
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(rtf, "{\\super a\\nosupersub}", fixed = TRUE)
  expect_match(rtf, "a Last row note.", fixed = TRUE)
})

test_that("continuation marker rides the first title cell on panel 2 when titles repeat", {
  # Default repeat_content repeats titles, so on panel 2+ the marker is
  # appended to the first title cell (not a standalone paragraph).
  spec <- tabular(
    data.frame(a = 1:3, b = 1:3, c = 1:3, d = 1:3),
    titles = "Tbl Z"
  ) |>
    paginate(panels = 2, continuation = "(cont.)")
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "Tbl Z \\(cont\\.\\)", perl = TRUE)
})

test_that("RTF merged-row helpers guard empty cellx / zero count", {
  p <- preset_spec()
  expect_identical(
    tabular:::.rtf_merged_row("x", integer(0), p),
    character(0)
  )
  expect_identical(
    tabular:::.rtf_blank_trhdr_rows(0L, 100L, p),
    character(0)
  )
  expect_identical(
    tabular:::.rtf_blank_trhdr_rows(2L, integer(0), p),
    character(0)
  )
  expect_silent(tabular:::.rtf_warn_cellx_overflow(integer(0), p))
  expect_silent(tabular:::.rtf_warn_cellx_overflow(1000L, p))
})

# ---------------------------------------------------------------------
# Snapshot pin on the golden pipeline
# ---------------------------------------------------------------------

test_that("cdisc_saf_demo golden pipeline matches the pinned .rtf snapshot", {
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
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  expect_snapshot_file(out, "saf_demo_golden.rtf")
})

# ---------------------------------------------------------------------
# chrome_style cascade — `style(part = )`
# must propagate into the RTF output. Each test isolates one chrome
# surface so a regression points at the exact surface that broke.
# ---------------------------------------------------------------------

test_that("style(part = 'header', bold = TRUE, color = ...) emits a chrome \\cf token on the header row", {
  spec <- tabular(data.frame(x = 1:2, y = 3:4)) |>
    style(part = "header", bold = TRUE, color = "#cc0000")
  rtf <- .rtf_emit_text(spec)

  # The user-set chrome color registers in the dynamic colortbl.
  expect_match(
    rtf,
    "\\\\colortbl;.*\\\\red204\\\\green0\\\\blue0;",
    fixed = FALSE
  )
  # The header band emits the \cf<idx> token from the chrome cascade.
  expect_match(rtf, "\\\\cf[1-9][0-9]*", fixed = FALSE)
})

test_that("style(part = 'title', align = 'left') emits \\ql on the title paragraph", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Demographics"
  ) |>
    style(part = "title", align = "left")
  rtf <- .rtf_emit_text(spec)
  # The chrome surface halign overrides the default centre alignment for
  # the title, now rendered inside a \trhdr merged cell.
  expect_match(
    rtf,
    "\\\\pard\\\\plain\\\\intbl\\\\fs[0-9]+\\\\ql.*Demographics",
    fixed = FALSE
  )
})

test_that("style(part = 'footnote', italic = TRUE) emits \\i on the footnote paragraph", {
  spec <- tabular(
    data.frame(x = 1L),
    footnotes = "Source: ADSL"
  ) |>
    style(part = "footnote", italic = TRUE)
  rtf <- .rtf_emit_text(spec)
  expect_match(rtf, "\\\\i.*Source: ADSL", fixed = FALSE)
})

test_that("style(part = 'header', border_top = brdr(1, 'double')) drives chrome \\brdrdb", {
  spec <- tabular(data.frame(x = 1L)) |>
    style(part = "header", border_top = brdr(1, "double", "#000000"))
  rtf <- .rtf_emit_text(spec)
  expect_match(rtf, "\\\\clbrdrt\\\\brdrdb\\\\brdrw20", fixed = FALSE)
})

test_that("style(part = 'title', blank_above = 3) overrides preset@title_pad_top", {
  spec <- tabular(
    data.frame(x = 1L),
    titles = "Demo"
  ) |>
    style(part = "title", blank_above = 3L)
  rtf <- .rtf_emit_text(spec)
  # Repeating titles put their spacing inside the table as blank \trhdr
  # merged rows (empty `\pard\plain\intbl\fsN\cell`), so the gap repeats
  # with the header. blank_above = 3 (+ default blank_below = 1) yields
  # at least 3 blank spacing rows.
  blanks <- length(
    gregexpr("\\\\pard\\\\plain\\\\intbl\\\\fs[0-9]+\\\\cell", rtf)[[1]]
  )
  expect_gte(blanks, 3L)
})

# ---------------------------------------------------------------------
# Dynamic colortbl + fonttbl — Phase 2b: scan resolved styles
# ---------------------------------------------------------------------

test_that("a body cell color and a chrome color both register in the dynamic colortbl", {
  spec <- tabular(data.frame(x = c("a", "b"))) |>
    style(part = "header", color = "#cc0000") |>
    style(rows = x == "a", color = "#0000cc")
  rtf <- .rtf_emit_text(spec)
  # Both unique colors land in the colortbl.
  expect_match(rtf, "\\\\red204\\\\green0\\\\blue0;", fixed = FALSE)
  expect_match(rtf, "\\\\red0\\\\green0\\\\blue204;", fixed = FALSE)
})

test_that("a body cell font_family registers as \\f2+ in the dynamic fonttbl", {
  spec <- tabular(data.frame(x = 1L)) |>
    style(part = "header", font_family = "Inter")
  rtf <- .rtf_emit_text(spec)
  # \f0 is body; \f1 is mono; Inter registers at index 2 or above.
  expect_match(rtf, "\\{\\\\f[2-9][^{]*Inter", fixed = FALSE)
})

# ---------------------------------------------------------------------
# Change C: cells_indent sidecar -> RTF \li<twips>
# ---------------------------------------------------------------------

test_that("RTF emits \\li on data rows but NOT on header rows (Change C)", {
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
  spec <- tabular(df, titles = "AE") |>
    define_cols(label = c(label = "Category", n = "N")) |>
    define_cols(label, width = "1in", indent = "indent_level") |>
    define_cols(c(indent_level, row_type), visible = FALSE) |>
    row_groups(by = "soc")
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Data rows carry `\liN` on the paragraph BEFORE the alignment token.
  expect_match(rtf, "\\\\li[0-9]+[^A-Za-z][^N]*Atrial", perl = TRUE)
  # Header rows (CARDIAC / GI band cells) do NOT carry `\li`.
  header_chunk <- sub(".*(CARDIAC\\\\cell).*", "\\1", rtf)
  expect_false(grepl("\\li", header_chunk, fixed = TRUE))
})

# ---------------------------------------------------------------------
# Change D: is_header_row / is_blank_row branching in RTF
# ---------------------------------------------------------------------

test_that("RTF emits single-\\cellx merged-cell row for section headers (Change D)", {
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
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Section headers render as a full-width \clmgf/\clmrg merged row: the
  # bolded label rides the first (merged) cell; trailing columns are
  # empty merge targets keeping the body \cellx grid.
  expect_match(rtf, "\\{\\\\b Best Overall Response\\}\\\\cell", perl = TRUE)
  expect_match(
    rtf,
    "\\{\\\\b Objective Response Rate\\}\\\\cell",
    perl = TRUE
  )
  expect_match(rtf, "\\\\clmgf", perl = TRUE)
})

# ---------------------------------------------------------------------
# Change D: nested band headers render with depth-aware \li
# ---------------------------------------------------------------------

test_that("RTF nested bands: band-1 header has no \\li, band-2 header has \\liN (Change D)", {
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
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # Section-header rows glue to the following row (\keepn), so the
  # paragraph carries `\fsN\keepn` before the indent + alignment.
  # Band 1 ("Safety", depth 0) -> no \li before \ql.
  expect_match(
    rtf,
    "\\\\pard\\\\plain\\\\intbl\\\\fs[0-9]+\\\\keepn\\\\ql \\{\\\\b Safety\\}",
    perl = TRUE
  )
  # Band 2 ("AE", depth 1) -> `\fsN\keepn\liN\ql {\b AE}`.
  expect_match(
    rtf,
    "\\\\pard\\\\plain\\\\intbl\\\\fs[0-9]+\\\\keepn\\\\li[0-9]+\\\\ql \\{\\\\b AE\\}",
    perl = TRUE
  )
})

# --- header-band rule scope (cmidrule(lr) semantics) ----------------

test_that("RTF scenario G: cmidrule under band cells only; full-width top rule", {
  rtf <- band_emit("G", "rtf")
  expect_match(rtf, "\\{\\\\b Active Treatment\\}", perl = TRUE)
  # Band cell (drug_50+drug_100 colspan) carries the solid bottom rule
  # (cmidrule under the spanner).
  expect_match(rtf, "\\\\clbrdrb\\\\brdrs", perl = TRUE)
  # The top rule is the full-width header rule (rides every cell of the
  # topmost band, including flanking cells); a flanking cell carries that
  # top rule but NO cmidrule on the bottom.
  expect_match(
    rtf,
    "\\\\clbrdrt\\\\brdrs\\\\brdrw10\\\\clbrdrb\\\\brdrtbl",
    perl = TRUE
  )
})

test_that("spanner band carries a full-width top rule; cmidrule scoped to spanned cols (#3)", {
  # The long header rule sits on top of ALL columns (over the flanking
  # Characteristic / Statistic / Total as well as the spanned arms),
  # while the spanner's own underline (cmidrule) covers only the spanned
  # columns. The column-labels row below then carries NO top rule (not
  # doubled under the band) but keeps the full-width bottom rule.
  spec <- tabular(data.frame(grp = "x", lo = "1", hi = "2", tot = "3")) |>
    define_cols(
      label = c(
        grp = "Characteristic",
        lo = "Low",
        hi = "High",
        tot = "Total"
      )
    ) |>
    spanners("Active" = c("lo", "hi"))
  rtf <- .rtf_emit_text(spec)
  lines <- strsplit(rtf, "\n")[[1L]]
  band_label <- grep("\\{\\\\b Active\\}", lines)[[1L]]
  band_trowd <- max(grep("\\\\trowd", lines[seq_len(band_label)]))
  band_block <- lines[band_trowd:(band_label - 1L)]
  # Every cell-def in the band row carries the full-width top rule.
  defs <- grep("\\\\cellx", band_block, value = TRUE)
  expect_true(all(grepl("\\\\clbrdrt\\\\brdrs", defs)))
  # Only the spanned cells carry the bottom cmidrule.
  expect_equal(sum(grepl("\\\\clbrdrb\\\\brdrs", defs)), 2L)
  # The column-labels row (with "Characteristic") drops its top rule.
  cl_label <- grep("\\{\\\\b Characteristic\\}", lines)[[1L]]
  cl_trowd <- max(grep("\\\\trowd", lines[seq_len(cl_label)]))
  cl_defs <- grep("\\\\cellx", lines[cl_trowd:(cl_label - 1L)], value = TRUE)
  expect_true(all(grepl("\\\\clbrdrt\\\\brdrtbl", cl_defs)))
  expect_true(all(grepl("\\\\clbrdrb\\\\brdrs", cl_defs)))
})

test_that("cell_padding drives RTF \\trgaph horizontal gap (padding SSOT)", {
  # The horizontal cell-padding SSOT preset@cell_padding feeds both
  # column-width measurement and the rendered \trgaph, so they agree.
  spec <- tabular(data.frame(grp = c("a", "b"), n = c("1", "2"))) |>
    preset(cell_padding = 10)
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "\\\\trgaph200") # 10pt * 20 = 200 twips
})

test_that("RTF renders asymmetric cell_padding as its symmetric average", {
  # RTF's \trgaph is one gap; an asymmetric left/right renders as the
  # average (total width still matches measurement). left 4 / right 8
  # (c(top, right, bottom, left) = c(0, 8, 0, 4)) -> mean 6 -> 120.
  spec <- tabular(data.frame(grp = c("a", "b"), n = c("1", "2"))) |>
    preset(cell_padding = c(0, 8, 0, 4))
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "\\\\trgaph120")
})

test_that(".rtf_body_trgaph falls back to 5.4pt default when preset is NULL", {
  # Headless callers (no preset) get the legacy 108-twip default.
  cs <- matrix(list(tabular:::style_node()), nrow = 1L)
  expect_identical(tabular:::.rtf_body_trgaph(cs, preset = NULL), 108L)
})

test_that("repeat_content drops title + header repeat on continuation pages", {
  # Default repeat_content repeats titles + headers on every page;
  # excluding them shows titles + the header band on page 1 only.
  df <- data.frame(
    soc = rep(c("A", "B"), each = 20L),
    val = as.character(seq_len(40L))
  )
  spec <- tabular(df, titles = "Tbl X") |>
    define_cols(soc, label = "SOC") |>
    row_groups(by = "soc") |>
    preset(orientation = "portrait", font_size = 24) |>
    paginate(repeat_content = character())
  txt <- .rtf_emit_text(spec)
  # Title text appears exactly once (page 1 only), not once per page.
  expect_equal(lengths(regmatches(txt, gregexpr("Tbl X", txt)))[[1L]], 1L)
})

test_that("default repeat_content emits the title as a repeating \\trhdr row", {
  df <- data.frame(
    soc = rep(c("A", "B"), each = 20L),
    val = as.character(seq_len(40L))
  )
  spec <- tabular(df, titles = "Tbl Y") |>
    define_cols(soc, label = "SOC") |>
    row_groups(by = "soc") |>
    preset(orientation = "portrait", font_size = 24)
  txt <- .rtf_emit_text(spec)
  # Native pagination: the title is emitted ONCE as a \trhdr merged row;
  # Word redraws it at every page break it chooses (so the byte stream
  # carries it once, not once per estimated page).
  expect_equal(lengths(regmatches(txt, gregexpr("Tbl Y", txt)))[[1L]], 1L)
  lines <- strsplit(txt, "\n")[[1L]]
  title_line <- grep("Tbl Y", lines)[[1L]]
  trowd_before <- max(grep("\\\\trowd", lines[seq_len(title_line)]))
  expect_match(lines[[trowd_before]], "\\\\trhdr", fixed = FALSE)
})

test_that("footnotes are page-anchored in the {\\footer} group, not the body", {
  # Footnotes ride the page footer (pinned to the page bottom) rather
  # than the body, and the bottom margin grows to hold the footer.
  spec <- tabular(
    data.frame(soc = rep(c("A", "B"), each = 20L), val = as.character(1:40)),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(soc, label = "SOC") |>
    row_groups(by = "soc") |>
    preset(orientation = "portrait", font_size = 24)
  txt <- .rtf_emit_text(spec)
  # Footnote text appears inside a {\footer} group.
  expect_match(txt, "\\{\\\\footer[^}]*Source: ADSL")
  # Native pagination: one {\footer} group in the byte stream (one
  # section per panel); Word repeats it on every page it renders.
  expect_equal(
    lengths(regmatches(txt, gregexpr("\\{\\\\footer", txt)))[[1L]],
    1L
  )
})

test_that("repeat_content without footnotes shows them on the last page only", {
  spec <- tabular(
    data.frame(soc = rep(c("A", "B"), each = 20L), val = as.character(1:40)),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(soc, label = "SOC") |>
    row_groups(by = "soc") |>
    preset(orientation = "portrait", font_size = 24) |>
    paginate(repeat_content = c("titles", "headers"))
  txt <- .rtf_emit_text(spec)
  # Footnote appears exactly once (last page footer only).
  expect_equal(
    lengths(regmatches(txt, gregexpr("Source: ADSL", txt)))[[1L]],
    1L
  )
})

test_that("RTF backend renders an empty (zero-page) grid with the empty message", {
  # The zero-page branch (.render_rtf_empty) is defensive: a normal
  # spec always yields >= 1 page, so build a grid then blank its pages.
  g <- as_grid(
    tabular(
      data.frame(x = "a"),
      titles = "Empty Table",
      footnotes = "No data."
    )
  )
  g0 <- S7::set_props(g, pages = list())
  out <- withr::local_tempfile(fileext = ".rtf")
  tabular:::backend_rtf(g0, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(txt, "No data available to report", fixed = TRUE)
  expect_match(txt, "Empty Table", fixed = TRUE)
  expect_match(txt, "No data.", fixed = TRUE)
})

test_that("RTF zero-row spec renders the message as a centred body row", {
  spec <- tabular(data.frame(x = "a")[0L, , drop = FALSE], titles = "T")
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(txt, "No data available to report", fixed = TRUE)
  # A \qc-centred body row, not native section centring (\vertal*) and not an
  # exact-height box (\trrh-).
  expect_match(txt, "\\qc", fixed = TRUE)
  expect_no_match(txt, "\\vertal", fixed = TRUE)
  expect_no_match(txt, "\\trrh-", fixed = TRUE)
})

test_that("RTF empty message honours empty_text", {
  spec <- tabular(
    data.frame(x = "a")[0L, , drop = FALSE],
    empty_text = "None."
  )
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  txt <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_match(txt, "None.", fixed = TRUE)
})

test_that("RTF backend emits the continuation marker on panel boundaries", {
  # Native Word pagination owns vertical breaks, so the continuation
  # marker rides horizontal panel boundaries (where tabular emits an
  # explicit \sect). Panel 2 carries the marker.
  spec <- tabular(
    data.frame(a = 1:3, b = 1:3, c = 1:3, d = 1:3)
  ) |>
    paginate(
      panels = 2,
      repeat_content = c("headers", "footnotes"),
      continuation = "(continued)"
    )
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "\\(continued\\)")
})

test_that("RTF backend renders inline sup / sub / code / link markup", {
  # text_md() markup is preserved on column labels (a data.frame column
  # would strip the class via c()); labels render through the same
  # inline path as every other surface.
  spec <- tabular(data.frame(a = "x", b = "y", c = "z", d = "w")) |>
    define_cols(
      label = list(
        a = text_md("cm^2^"),
        b = text_md("H~2~O"),
        c = text_md("`ADSL`"),
        d = text_md("[ref](https://example.org)")
      )
    )
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "{\\super ", fixed = TRUE)
  expect_match(txt, "{\\sub ", fixed = TRUE)
  expect_match(txt, "HYPERLINK", fixed = TRUE)
  expect_match(txt, "{\\f1 ", fixed = TRUE) # code -> mono font
})

test_that("RTF backend collects + emits per-cell colours", {
  spec <- tabular(data.frame(x = c("a", "b"))) |>
    style(color = "#FF0000", background = "#00FF00")
  txt <- .rtf_emit_text(spec)
  # Colour table + a foreground colour token on the coloured cells.
  expect_match(txt, "\\\\colortbl")
  expect_match(txt, "\\\\cf[0-9]")
})

test_that("RTF backend resolves an explicit multi-font family stack", {
  spec <- tabular(data.frame(x = "a")) |>
    preset(font_family = c("Courier New", "mono"))
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "fmodern|froman|fswiss")
})

test_that("RTF backend honours 2- and 4-length margin shorthand", {
  spec2 <- tabular(data.frame(x = "a")) |> preset(margins = c(1, 0.5))
  spec4 <- tabular(data.frame(x = "a")) |>
    preset(margins = c(1, 0.5, 1.25, 0.75))
  # 2-length c(top/bottom, left/right): left = 0.5in = 720 twips.
  expect_match(.rtf_emit_text(spec2), "\\\\margl720")
  # 4-length c(top, right, bottom, left): bottom = 1.25in = 1800 twips,
  # left = 0.75in = 1080 twips.
  s4 <- .rtf_emit_text(spec4)
  expect_match(s4, "\\\\margb1800")
  expect_match(s4, "\\\\margl1080")
})

test_that("RTF backend renders pagehead + pagefoot bands with page tokens", {
  spec <- tabular(data.frame(x = c("a", "b"))) |>
    preset(
      pagehead = list(
        left = "Protocol: XYZ",
        right = "Page {page} of {npages}"
      ),
      pagefoot = list(left = "Program: t_demo.R")
    )
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "{\\header", fixed = TRUE)
  expect_match(txt, "{\\footer", fixed = TRUE)
  expect_match(txt, "Protocol: XYZ", fixed = TRUE)
  expect_match(txt, "Program: t_demo.R", fixed = TRUE)
})

test_that("RTF backend renders styled multi-level headers with per-column valign", {
  spec <- tabular(data.frame(a = "x", b = "y")) |>
    define_cols(label = c(a = "A", b = "B")) |>
    style(cols = a, part = "header", valign = "top") |>
    style(cols = b, part = "header", valign = "bottom") |>
    spanners("Treatment Group" = c("a", "b")) |>
    style(part = "header", bold = TRUE, align = "center")
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "Treatment Group", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Column-header alignment — decimal -> centre header, default bottom
# valign (HTML parity)
# ---------------------------------------------------------------------

test_that("decimal column header AND body both centre (\\qc)", {
  spec <- tabular(data.frame(grp = "A", n = "12.3")) |>
    define_cols(label = c(grp = "Group", n = "N")) |>
    define_cols(n, align = "decimal")
  txt <- .rtf_emit_text(spec)
  # Header label "N" centred.
  expect_match(txt, "\\\\qc[^A-Za-z]*\\{\\\\b N\\}", perl = TRUE)
  # Body decimal cell now centres too (uniform NBSP padding from
  # engine_decimal), so the block sits under the centred header.
  expect_match(txt, "\\\\qc[^A-Za-z]*12.3", perl = TRUE)
  expect_no_match(txt, "\\\\qr[^A-Za-z]*12.3", perl = TRUE)
})

test_that("column header defaults to bottom valign (\\clvertalb)", {
  spec <- tabular(data.frame(x = "a")) |> define_cols(x, label = "X")
  txt <- .rtf_emit_text(spec)
  expect_match(txt, "\\\\clvertalb", perl = TRUE)
})

test_that("a header set to the top keeps top, not the bottom default", {
  spec <- tabular(data.frame(x = "a")) |>
    define_cols(x, label = "X") |>
    style(cols = x, part = "header", valign = "top")
  txt <- .rtf_emit_text(spec)
  # The column-label row carries \clvertalt, not the bottom default.
  lines <- strsplit(txt, "\n")[[1L]]
  hdr_line <- grep("\\{\\\\b X\\}", lines)[[1L]]
  trowd_before <- max(grep("\\\\trowd", lines[seq_len(hdr_line)]))
  block <- lines[trowd_before:hdr_line]
  expect_true(any(grepl("\\\\clvertalt", block)))
  expect_false(any(grepl("\\\\clvertalb", block)))
})

test_that("default: footnotes carry no page-width paragraph rule; bottomrule closes (#rtf-footrule)", {
  # `footnoterule` is OFF by default (the body `bottomrule` is the
  # mutually-exclusive default closer). The footnote paragraphs must
  # NOT carry a top paragraph border (`\brdrt`), which a Word reader
  # stretches to the full page text column (the page-width defect).
  spec <- tabular(
    data.frame(g = "A", x = "1"),
    footnotes = c("Note 1", "Note 2")
  )
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")
  expect_no_match(rtf, "\\pard\\plain\\brdrt", fixed = TRUE)
  # The body's last row still closes with a table-width bottom rule.
  expect_match(rtf, "\\clbrdrb\\brdrs\\brdrw10", fixed = TRUE)
})

test_that("opt-in footnoterule draws a table-width merged-row rule, not a page-width paragraph border (#rtf-footrule)", {
  # When the user opts in, the rule is a merged-cell top border sized to
  # the table `\cellx` grid (table width), never a paragraph `\brdrt`.
  spec <- tabular(
    data.frame(g = "A", x = "1"),
    footnotes = c("Note 1", "Note 2")
  ) |>
    preset(
      rules = list(bottomrule = "none", footnoterule = brdr(width = "thin"))
    )
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")
  # Merged-row top border (the `\cellx`-grid idiom) carries the rule.
  expect_match(rtf, "\\clbrdrt\\brdrs\\brdrw10\\clmgf", fixed = TRUE)
  # No page-width paragraph border on a footnote line.
  expect_no_match(rtf, "\\pard\\plain\\brdrt", fixed = TRUE)
})

test_that("preset(padding=list(header=...)) emits header cell padding (#thread-C)", {
  df <- data.frame(grp = c("A", "B"), d50 = c("1", "2"), d100 = c("3", "4"))
  spec <- tabular(df) |>
    spanners("Drug" = c("d50", "d100")) |>
    preset(padding = list(header = c(top = 6, bottom = 6)))
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # 6pt -> 120 twips, with the mandatory `\clpadfX3` unit flag on the
  # band + column-label cells.
  # Word reads `l` as the top margin and `t` as the left one.
  expect_match(rtf, "\\clpadl120\\clpadfl3", fixed = TRUE)
  expect_match(rtf, "\\clpadb100\\clpadfb3", fixed = TRUE)
  expect_match(rtf, "\\sa20", fixed = TRUE)
})

test_that("rules='frame' draws \\trbrdrl/r on every table-proper row, not titles (#thread-D)", {
  spec <- tabular(cdisc_saf_demo, titles = "T", footnotes = "F") |>
    define_cols(stat_label, align = "left") |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    spanners("Active" = c("drug_50", "drug_100")) |>
    preset(rules = "frame")
  out <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(spec, out))
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  rows <- regmatches(rtf, gregexpr("\\\\trowd[^\n]*", rtf, perl = TRUE))[[1]]
  # Band + column-label rows repeat (\trhdr) AND now carry the frame edge.
  # The title rows are the \trhdr rows WITHOUT the edge: they must exist
  # (titles live inside the table for Word repeat) and stay edge-free.
  title_rows <- rows[grepl("\\\\trhdr", rows) & !grepl("trbrdr", rows)]
  expect_gt(length(title_rows), 0L)
  # Every table-proper row (band, col labels, subgroup, group-header,
  # blank separator, data) carries BOTH vertical edges; far more than the
  # handful of data rows, proving the edge reaches the special rows that
  # the retired per-cell stamp used to gap.
  edged <- rows[grepl("\\\\trbrdrl", rows) & grepl("\\\\trbrdrr", rows)]
  expect_gt(length(edged), 5L)

  # Non-frame preset emits no row-border edges (no regression).
  out2 <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(
    emit(tabular(cdisc_saf_demo) |> preset(rules = "booktabs"), out2)
  )
  rtf2 <- paste(readLines(out2, warn = FALSE), collapse = "\n")
  expect_no_match(rtf2, "\\trbrdrl", fixed = TRUE)
})

test_that("stripe fills merged blank / group rows in RTF (#thread-B)", {
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(stat_label, align = "left") |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable") |>
    preset(stripe = c(odd = "#f5f5f5", even = "#ffffff"))
  out <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(spec, out))
  rtf <- paste(readLines(out, warn = FALSE), collapse = "\n")
  # A merged special row (blank / group: `\clmgf` first cell) now carries
  # cell shading (`\clcbpat`) from the stripe fill, so the zebra band
  # stays continuous across it (previously borderless + unshaded).
  expect_match(rtf, "clcbpat[0-9]+\\\\clmgf")
  # Striping off -> no cell shading at all (no regression).
  out2 <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(tabular(cdisc_saf_demo), out2))
  rtf2 <- paste(readLines(out2, warn = FALSE), collapse = "\n")
  expect_no_match(rtf2, "\\clcbpat", fixed = TRUE)
})

test_that("cells_pagehead band border adds \\clbrdrb on the RTF header band (#thread-G)", {
  nb <- function(rtf) {
    length(gregexpr("clbrdrb\\\\brdrs", rtf, perl = TRUE)[[1]])
  }
  base <- tabular(cdisc_saf_demo) |>
    preset(pagehead = list(left = "L", center = "C", right = "R"))
  out0 <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(base, out0))
  rtf0 <- paste(readLines(out0, warn = FALSE), collapse = "\n")
  # The band-border knob adds a `\clbrdrb\brdrs` segment per band cell
  # (the body table already carries its own bottom rules, so compare
  # counts rather than presence).
  ruled <- base |> style(part = "pagehead", border_bottom = brdr("thin"))
  out1 <- withr::local_tempfile(fileext = ".rtf")
  suppressWarnings(emit(ruled, out1))
  rtf1 <- paste(readLines(out1, warn = FALSE), collapse = "\n")
  expect_gt(nb(rtf1), nb(rtf0))
})

# ---- RTF page-chrome slot styling (#page-chrome) ------------------------

test_that("RTF pagehead slot honors color / font_family / background (#page-chrome)", {
  spec <- tabular(data.frame(x = c("1", "2"))) |>
    define_cols(x, label = "X") |>
    preset(pagehead = list(left = "PH")) |>
    style(
      cols = left,
      part = "pagehead",
      color = "#FF0000",
      font_family = "Times New Roman",
      background = "#FFFF00"
    )
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")
  # Font registered in the font table.
  expect_true(grepl("Times New Roman", rtf, fixed = TRUE))
  # Foreground colour registered in the colour table.
  expect_true(grepl("\\red255\\green0\\blue0", rtf, fixed = TRUE))
  # Background shading emitted on the slot cell.
  expect_true(grepl("clcbpat", rtf, fixed = TRUE))
})

test_that("RTF applies text color to pagefoot / title / footnote chrome (#page-chrome)", {
  # Beyond the pagehead case above: pagefoot, title, and footnote chrome
  # each carry a distinct colour and must apply it in the right region
  # (footer band / title block). Each surface gets a unique colour so a
  # leak to the wrong region is detectable.
  spec <- tabular(
    data.frame(x = c("1", "2")),
    titles = "My title",
    footnotes = "My footnote"
  ) |>
    define_cols(x, label = "X") |>
    preset(pagefoot = list(left = "PF")) |>
    style(part = "pagefoot", color = "#00AA00") |>
    style(part = "title", color = "#0000FF") |>
    style(part = "footnote", color = "#CC00CC")
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")

  # All three colours registered in the colour table.
  expect_true(grepl("\\red0\\green170\\blue0", rtf, fixed = TRUE)) # pagefoot
  expect_true(grepl("\\red0\\green0\\blue255", rtf, fixed = TRUE)) # title
  expect_true(grepl("\\red204\\green0\\blue204", rtf, fixed = TRUE)) # footnote

  # `\cf<idx>` for each colour resolved from the colour table order.
  ct <- regmatches(rtf, regexpr("[{]\\\\colortbl[^}]*[}]", rtf))
  entries <- strsplit(ct, ";", fixed = TRUE)[[1]]
  idx_of <- function(tok) match(TRUE, grepl(tok, entries, fixed = TRUE)) - 1L
  pf <- sprintf("\\cf%d", idx_of("\\red0\\green170\\blue0"))
  fn <- sprintf("\\cf%d", idx_of("\\red204\\green0\\blue204"))

  # pagefoot + footnote colours apply inside {\footer}.
  ftr <- regmatches(
    rtf,
    regexpr("[{]\\\\footer[\\s\\S]*?\\n[}]", rtf, perl = TRUE)
  )
  expect_true(grepl(pf, ftr, fixed = TRUE))
  expect_true(grepl(fn, ftr, fixed = TRUE))

  # title colour applies somewhere in the document body (title block).
  expect_true(grepl(
    sprintf("\\cf%d", idx_of("\\red0\\green0\\blue255")),
    rtf,
    fixed = TRUE
  ))
})

# ---- RTF body cell per-side padding (#cell-padding) ---------------------

test_that("RTF body cells emit per-side padding via clpad (#cell-padding)", {
  spec <- tabular(data.frame(x = c("1", "2"))) |>
    define_cols(x, label = "X") |>
    style(padding = c(top = 15, bottom = 15, left = 15))
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")
  expect_true(grepl("clpadt", rtf, fixed = TRUE))
  expect_true(grepl("clpadb", rtf, fixed = TRUE))
  expect_true(grepl("clpadl", rtf, fixed = TRUE))
})

# ---- RTF per-cell border colour (#border-color) -------------------------

test_that("RTF emits brdrcf for a coloured body-cell border (#border-color)", {
  spec <- tabular(data.frame(x = c("1", "2"))) |>
    define_cols(x, label = "X") |>
    style(border_bottom = brdr(width = "thick", color = "#FF0000"))
  f <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, f)
  rtf <- paste(readLines(f, warn = FALSE), collapse = "\n")
  # Red registered in the colour table and referenced on the border.
  expect_true(grepl("\\red255\\green0\\blue0", rtf, fixed = TRUE))
  expect_true(grepl("brdrcf", rtf, fixed = TRUE))
})

test_that("whitespace='collapse' collapses runs in the RTF title (#cr5)", {
  mk <- function(ws) {
    tabular(data.frame(x = 1L), titles = "Pop:    Safety") |>
      preset(whitespace = ws)
  }
  fc <- withr::local_tempfile(fileext = ".rtf")
  emit(mk("collapse"), fc)
  txt_c <- paste(readLines(fc, warn = FALSE), collapse = "\n")
  # collapse: the title's multi-space run must NOT survive as nbsp tokens
  expect_no_match(txt_c, "\\~", fixed = TRUE)
  # preserve (control): nbsp tokens are kept
  fp <- withr::local_tempfile(fileext = ".rtf")
  emit(mk("preserve"), fp)
  txt_p <- paste(readLines(fp, warn = FALSE), collapse = "\n")
  expect_match(txt_p, "\\~", fixed = TRUE)
})

test_that("an arbitrary named font is named verbatim in the RTF font table", {
  dat <- data.frame(
    soc = c("Cardiac", "Vascular"),
    n = c("12 (5.0)", "8 (3.3)"),
    stringsAsFactors = FALSE
  )
  fp <- withr::local_tempfile(fileext = ".rtf")
  emit(tabular(dat) |> preset(font_family = "IBM Plex Mono"), fp)
  plex <- readLines(fp, warn = FALSE)
  # Verbatim single name in the \f0 body entry; unrecognised, so it
  # classifies as the roman default (no \fmodern, no metric-compatible
  # \*\falt alternate on \f0 since the chain is length 1).
  f0 <- grep("\\f0\\froman", plex, fixed = TRUE, value = TRUE)
  expect_true(any(grepl("IBM Plex Mono", f0, fixed = TRUE)))
})

test_that("RTF grid rows share the body \\trgaph under a custom cell_padding (#rtf-trgaph-parity)", {
  # Body rows resolve \trgaph from preset(cell_padding); the header
  # band, column-label row, blank spacers, group headers, and the
  # subgroup banner hardcoded \trgaph108, so any non-default padding
  # skewed their text 'left margin' relative to body text -- the same
  # defect class as the DOCX tcMar skew (#header-cell-margin).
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
    spanners("Arms" = "placebo") |>
    row_groups(by = c("param", "visit"), skip = "param") |>
    subgroup(by = "param") |>
    preset(cell_padding = 10)
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, out)
  rtf <- readLines(out, warn = FALSE)
  gaphs <- regmatches(rtf, regexpr("\\\\trgaph[0-9]+", rtf))
  # 10pt -> 200 twips. Every table row agrees; no 108 stragglers.
  expect_true(all(gaphs == "\\trgaph200"))
  expect_gt(length(gaphs), 0L)
})

test_that("RTF closing paragraphs carry the body font size (#figure-phantom-page)", {
  # The table-exit paragraph after the figure's exact-height image row
  # (and after each table panel) was a bare \pard\par: \plain inside the
  # preceding cell had reset the character size to RTF's 12pt default,
  # so the closing line rendered ~280 twips against the 260-twip row
  # .figure_box reserved -- a 20-twip overflow that pushed a full-page
  # figure onto a blank second page in Word.
  fig <- figure(function() plot(1:10))
  out <- withr::local_tempfile(fileext = ".rtf")
  emit(fig, out)
  rtf <- readLines(out, warn = FALSE)
  expect_false(any(rtf == "\\pard\\par"))
  expect_true(any(rtf == "\\pard\\plain\\fs20\\par"))
  # Table panels share the same closing-paragraph contract.
  tab <- tabular(data.frame(a = "1", b = "2"))
  out2 <- withr::local_tempfile(fileext = ".rtf")
  emit(tab, out2)
  rtf2 <- readLines(out2, warn = FALSE)
  expect_false(any(rtf2 == "\\pard\\par"))
})

test_that("a styled heading, title or note prints without a space before it", {
  spec <- tabular(
    data.frame(g = c("G1", "G1", "G2"), s = "S", a = "x", b = "y"),
    titles = "Title",
    footnotes = "Note"
  ) |>
    spanners("Both" = c("a", "b")) |>
    subgroup("s") |>
    row_groups("g") |>
    preset(pagehead = list(left = "Head"))
  for (part in c(
    "title",
    "footnote",
    "header",
    "subgroup",
    "group",
    "pagehead"
  )) {
    # `bold = FALSE` and `TRUE` take different paths in the writer.
    for (bold in c(TRUE, FALSE)) {
      f <- withr::local_tempfile(fileext = ".rtf")
      style(spec, part = part, color = "#FF0000", bold = bold) |> emit(f)
      rtf <- paste(readLines(f), collapse = "\n")
      for (word in c("Title", "Note", "Both", "S", "G1", "Head", "a")) {
        # One space ends the control word before the text; a second prints.
        expect_no_match(
          rtf,
          paste0("  (\\{\\\\b )?", word, "[^a-z]"),
          label = paste(part, bold, word)
        )
      }
    }
  }
})

test_that("the lines of titles and page bands keep their colour (#96)", {
  line <- \(color) brdr("medium", "solid", color)
  spec <- tabular(cdisc_saf_demo, titles = "Table 1") |>
    preset(pagehead = list(left = "Draft"), pagefoot = list(left = "End")) |>
    style(part = "title", border_bottom = line("red")) |>
    style(part = "pagehead", border_bottom = line("blue")) |>
    style(part = "pagefoot", border_top = line("green"))
  file <- withr::local_tempfile(fileext = ".rtf")
  emit(preset(spec, width_mode = "window"), file)
  rtf <- paste(readLines(file), collapse = "\n")
  table <- regmatches(rtf, regexpr("\\\\colortbl;[^}]*", rtf))
  colors <- strsplit(sub(".*tbl;", "", table), ";")[[1L]]
  used <- regmatches(rtf, gregexpr("(?<=brdrcf)[0-9]+", rtf, perl = TRUE))
  expect_setequal(
    colors[as.integer(used[[1L]])],
    c(
      "\\red255\\green0\\blue0",
      "\\red0\\green0\\blue255",
      "\\red0\\green128\\blue0"
    )
  )
})

test_that("1 pt of the space below the text belongs to the paragraph (#101)", {
  data <- data.frame(
    sex = "F",
    age = c("Aging", "Young"),
    stat = "g",
    a = "1",
    b = "2"
  )
  parts <- c("header", "body", "group", "subgroup")
  spec <- tabular(data) |>
    spanners("Paging" = c("a", "b")) |>
    row_groups("age") |>
    subgroup("sex") |>
    preset(padding = stats::setNames(rep(list(3), 4L), parts))
  file <- withr::local_tempfile(fileext = ".rtf")
  emit(spec, file)
  rtf <- readLines(file)
  expect_false(any(grepl("\\clpadb60", rtf, fixed = TRUE)))
  expect_true(any(grepl("\\clpadb40\\clpadfb3", rtf, fixed = TRUE)))
  # The spanner, a label, the subgroup, 2 groups and 2 body cells.
  text <- grep("Paging|stat|sex|Aging|Young| g.cell", rtf, value = TRUE)
  expect_length(text, 7L)
  expect_match(text, "\\sa20", fixed = TRUE)
})

test_that("every page of a long table ends with its bottom line in RTF (#110)", {
  # Word draws a line of the TABLE wherever the table ends a page, but only
  # when the cells there do not hide it with `\\brdrnone`.
  body <- function(spec) {
    rows <- strsplit(.rtf_emit_text(spec), "\\trowd", fixed = TRUE)[[1L]]
    rows[grepl("Row [0-9]", rows)]
  }
  spec <- tabular(data.frame(term = sprintf("Row %d", 1:70), n = 1:70))
  rows <- body(spec)
  expect_length(rows, 70L)
  expect_true(all(grepl("\\trbrdrb\\brdrs", rows, fixed = TRUE)))
  expect_false(any(grepl("\\clbrdrb\\brdrnone", rows, fixed = TRUE)))

  # No bottom line asked for, none on any row.
  open <- body(preset(spec, rules = "none"))
  expect_length(open, 70L)
  expect_false(any(grepl("\\trbrdrb", open, fixed = TRUE)))
})

test_that("only the top one of two spanner rows has the line above the header (#110)", {
  spec <- tabular(data.frame(grp = "x", lo = "1", hi = "2", tot = "3")) |>
    spanners("Treatment" = list("Active" = c("lo", "hi"), "All" = "tot"))
  rows <- strsplit(.rtf_emit_text(spec), "\\trowd", fixed = TRUE)[[1L]]
  top <- rows[grepl("Treatment}", rows, fixed = TRUE)]
  lower <- rows[grepl("Active}", rows, fixed = TRUE)]
  expect_match(top, "\\clbrdrt\\brdrs", fixed = TRUE)
  expect_no_match(lower, "\\clbrdrt\\brdrs", fixed = TRUE)
  expect_match(lower, "\\clbrdrt\\brdrtbl", fixed = TRUE)
})
