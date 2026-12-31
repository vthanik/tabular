test_that(".resolve_afm_name picks the right family per chain shape", {
  # Empty / NULL -> defaults to serif.
  expect_identical(tabular:::.resolve_afm_name(character(0)), "Times-Roman")

  # Generic family.
  expect_identical(tabular:::.resolve_afm_name("serif"), "Times-Roman")
  expect_identical(tabular:::.resolve_afm_name("sans"), "Helvetica")
  expect_identical(tabular:::.resolve_afm_name("mono"), "Courier")
  expect_identical(tabular:::.resolve_afm_name("sans-serif"), "Helvetica")
  expect_identical(tabular:::.resolve_afm_name("monospace"), "Courier")

  # Alias name (PostScript-era + _New variants).
  expect_identical(tabular:::.resolve_afm_name("Times"), "Times-Roman")
  expect_identical(
    tabular:::.resolve_afm_name("Times New Roman"),
    "Times-Roman"
  )
  expect_identical(tabular:::.resolve_afm_name("Arial"), "Helvetica")
  expect_identical(tabular:::.resolve_afm_name("Courier New"), "Courier")

  # Liberation: not in alias table, but recognised by class.
  expect_identical(
    tabular:::.resolve_afm_name("Liberation Serif"),
    "Times-Roman"
  )
  expect_identical(
    tabular:::.resolve_afm_name("Liberation Sans"),
    "Helvetica"
  )
  # An unrecognised named font (tabular special-cases none) falls to
  # the default serif class and is measured with the Times-Roman AFM.
  expect_identical(
    tabular:::.font_chain_family_class("IBM Plex Mono"),
    "serif"
  )
  expect_identical(
    tabular:::.resolve_afm_name("IBM Plex Mono"),
    "Times-Roman"
  )
  expect_identical(
    tabular:::.resolve_afm_name("Liberation Mono"),
    "Courier"
  )

  # Explicit stack: walks top-to-bottom, first hit wins.
  expect_identical(
    tabular:::.resolve_afm_name(c("Liberation Serif", "Times New Roman")),
    "Times-Roman"
  )
  expect_identical(
    tabular:::.resolve_afm_name(c("Arial", "sans")),
    "Helvetica"
  )

  # Unknown font: defaults to serif.
  expect_identical(tabular:::.resolve_afm_name("Inter"), "Times-Roman")
})

test_that(".resolve_afm_name appends weight + italic suffixes", {
  expect_identical(
    tabular:::.resolve_afm_name("serif", bold = TRUE),
    "Times-Bold"
  )
  expect_identical(
    tabular:::.resolve_afm_name("serif", italic = TRUE),
    "Times-Italic"
  )
  expect_identical(
    tabular:::.resolve_afm_name("serif", bold = TRUE, italic = TRUE),
    "Times-BoldItalic"
  )
  # Helvetica + Courier use Oblique, not Italic.
  expect_identical(
    tabular:::.resolve_afm_name("sans", italic = TRUE),
    "Helvetica-Oblique"
  )
  expect_identical(
    tabular:::.resolve_afm_name("mono", bold = TRUE, italic = TRUE),
    "Courier-BoldOblique"
  )
})

test_that(".text_width_em returns canonical AFM widths for ASCII", {
  # Pinned against the Adobe AFM tables R ships under
  # `R.home("library")/grDevices/afm/`. If these shift, our
  # build_font_metrics.R parser is broken.
  expect_identical(tabular:::.text_width_em("M", "Helvetica"), 833L)
  expect_identical(tabular:::.text_width_em("M", "Times-Roman"), 889L)
  expect_identical(tabular:::.text_width_em("M", "Times-Bold"), 944L)
  expect_identical(tabular:::.text_width_em("M", "Courier"), 600L)

  # Sum of glyph widths.
  expect_identical(
    tabular:::.text_width_em("Mi", "Helvetica"),
    833L + 222L
  )

  # Courier is monospaced — every glyph is 600 em.
  expect_identical(
    tabular:::.text_width_em("Hello", "Courier"),
    5L * 600L
  )
})

test_that(".text_width_em handles empty / NA / vector input", {
  expect_identical(tabular:::.text_width_em("", "Helvetica"), 0L)
  expect_identical(tabular:::.text_width_em(NA_character_, "Helvetica"), 0L)
  # Vectorised — one result per element.
  expect_identical(
    tabular:::.text_width_em(c("M", "Mi", ""), "Helvetica"),
    c(833L, 833L + 222L, 0L)
  )
})

test_that(".text_width_em routes Greek through Symbol AGL fallback", {
  # alpha (U+03B1) lives at Symbol slot 97 with width 631.
  expect_identical(
    tabular:::.text_width_em("α", "Times-Roman"),
    631L
  )
  # Mixed Latin + Greek: ASCII portion uses Times-Roman, Greek
  # portion uses Symbol.
  # "p=" measured in Times-Roman + alpha measured in Symbol.
  p_w <- tabular:::.text_width_em("p=", "Times-Roman")
  pa_w <- tabular:::.text_width_em("p=α", "Times-Roman")
  expect_identical(pa_w, p_w + 631L)
})

test_that(".text_width_em routes math operators through Symbol", {
  # ≤ (less-or-equal) lives at Symbol slot 163 with width 549.
  expect_identical(
    tabular:::.text_width_em("≤", "Times-Roman"),
    549L
  )
  # "<0.05" (all ASCII) measured against Times-Roman, vs.
  # "≤0.05" with the math symbol routed to Symbol.
  ascii_w <- tabular:::.text_width_em("<0.05", "Times-Roman")
  math_w <- tabular:::.text_width_em("≤0.05", "Times-Roman")
  expect_true(math_w > 0L)
  # The math glyph is wider than ASCII '<' (Times-Roman '<' is
  # 564 from ≤'s 549 — close, but the structure of the test
  # is that we get a positive width and not the default).
  # Stricter: the math version should NOT equal the case where
  # the codepoint fell back to space width.
  space_w <- tabular:::.text_width_em(" ", "Times-Roman")
  rest_w <- tabular:::.text_width_em("0.05", "Times-Roman")
  expect_false(math_w == space_w + rest_w)
})

test_that("characters without a width table have a sensible width (#83)", {
  width <- \(x) tabular:::.text_width_em(x, "Times-Roman")
  # A Chinese character is a full em wide, a combining accent has no width,
  # and a Cyrillic letter is about as wide as a digit.
  expect_identical(width("\u4e2d"), 1000L)
  expect_identical(width("e\u0301"), width("e"))
  expect_identical(width("\u0436"), width("0"))
})

test_that(".text_width_em uses the Latin-1 AGL bridge for accented Latin glyphs", {
  # Æ (U+00C6) is the AE ligature — its AFM width (889 in Times-
  # Roman) is dramatically different from the space fallback (250).
  # The bridge resolves U+00C6 -> "AE" -> 889.
  ae_w <- tabular:::.text_width_em("Æ", "Times-Roman")
  expected <- tabular:::afm_glyph_widths[["Times-Roman"]][["AE"]]
  expect_identical(ae_w, unname(expected))

  # Same for ñ (U+00F1) -> "ntilde". The width matches the AFM's
  # `C -1 ; WX <w> ; N ntilde` entry exactly.
  ntilde_w <- tabular:::.text_width_em("ñ", "Times-Roman")
  expected_n <- tabular:::afm_glyph_widths[["Times-Roman"]][["ntilde"]]
  expect_identical(ntilde_w, unname(expected_n))
})

test_that(".text_width_em handles a full Latin-1 word", {
  # "Müller" — ASCII letters around an Umlaut. Width should be the
  # sum of per-glyph widths.
  glyphs <- tabular:::afm_glyph_widths[["Times-Roman"]]
  expected <- sum(c(
    glyphs[["M"]],
    glyphs[["udieresis"]],
    glyphs[["l"]],
    glyphs[["l"]],
    glyphs[["e"]],
    glyphs[["r"]]
  ))
  actual <- tabular:::.text_width_em("Müller", "Times-Roman")
  expect_identical(actual, as.integer(expected))
})

test_that(".unicode_to_glyph_name returns AGL names for Latin-1 codepoints", {
  expect_equal(tabular:::.unicode_to_glyph_name(0x00E9L), "eacute")
  expect_equal(tabular:::.unicode_to_glyph_name(0x00C6L), "AE")
  expect_equal(tabular:::.unicode_to_glyph_name(0x00F1L), "ntilde")
  expect_equal(tabular:::.unicode_to_glyph_name(0x00F8L), "oslash")
  # ASCII passes through as NA (caller already has a fast path).
  expect_true(is.na(tabular:::.unicode_to_glyph_name(0x0041L)))
  # Outside Latin-1 supplement: NA.
  expect_true(is.na(tabular:::.unicode_to_glyph_name(0x4E2DL)))
})

test_that("ZapfDingbats AFM is bundled with > 100 glyphs", {
  # Phase 4 adds ZapfDingbats to the AFM bundle for Core-14
  # completeness. The font carries decorative checkmarks / bullets
  # / arrows that future presets can pull glyphs from.
  expect_true("ZapfDingbats" %in% names(tabular:::afm_metrics))
  expect_true(length(tabular:::afm_glyph_widths[["ZapfDingbats"]]) > 100L)
})

test_that(".agl_latin1 entries match a real glyph in every Core-12 AFM", {
  # skip_on_cran: an exhaustive glyph-list-vs-AFM data-integrity sweep
  # across every Core-12 font, second-slowest non-compile test on CRAN's
  # Windows farm. covr runs it under NOT_CRAN (coverage unaffected); CI
  # exercises the full sweep on every push.
  skip_on_cran()
  # The bridge is only as good as the AFM coverage. Every name in
  # .agl_latin1 must resolve to a non-missing width in every
  # Latin-text Core-12 font (Times, Helvetica, Courier × 4). Symbol
  # / ZapfDingbats are excluded — they don't carry Latin glyphs.
  core_latin_fonts <- c(
    "Helvetica",
    "Helvetica-Bold",
    "Helvetica-Oblique",
    "Helvetica-BoldOblique",
    "Times-Roman",
    "Times-Bold",
    "Times-Italic",
    "Times-BoldItalic",
    "Courier",
    "Courier-Bold",
    "Courier-Oblique",
    "Courier-BoldOblique"
  )
  for (font in core_latin_fonts) {
    tbl <- tabular:::afm_glyph_widths[[font]]
    for (name in unname(tabular:::.agl_latin1)) {
      expect_false(
        is.na(tbl[name]),
        info = sprintf("%s missing in %s", name, font)
      )
    }
  }
})

test_that(".text_width_em errors on unknown AFM name", {
  expect_error(
    tabular:::.text_width_em("M", "Bembo"),
    class = "tabular_error_input"
  )
})

test_that(".agl_symbol entries match Symbol AFM slot widths", {
  # Sanity check that the curated table indexes real slots in
  # Symbol.afm (not a fat-fingered byte position). Every value
  # in .agl_symbol must resolve to a non-missing width in
  # afm_metrics$Symbol.
  symbol_tbl <- tabular:::afm_metrics[["Symbol"]]
  for (cp in names(tabular:::.agl_symbol)) {
    slot <- tabular:::.agl_symbol[[cp]]
    glyph <- rawToChar(as.raw(slot))
    expect_false(
      is.na(symbol_tbl[glyph]),
      info = sprintf("U+%s -> slot %d missing in Symbol AFM", cp, slot)
    )
  }
})

# ---------------------------------------------------------------------
# Device-measured metrics fallback (unknown faces, e.g. Courier 10
# Pitch on a Linux host) — the suite-wide setup turns the probe off
# for determinism; these tests re-enable it locally.
# ---------------------------------------------------------------------

test_that(".device_glyph_widths measures a device-resolvable family", {
  skip_if_not(isTRUE(capabilities("png")[[1L]]))
  w <- tabular:::.device_glyph_widths("sans")
  skip_if(is.null(w), "no bitmap device able to measure fonts here")
  expect_named(w, c("chars", "glyphs"))
  expect_length(w$chars, 95L)
  expect_true(all(w$chars > 0L))
  # Proportional sanity: "W" is wider than "i" in any sans face.
  expect_gt(w$chars[["W"]], w$chars[["i"]])
  expect_length(w$glyphs, length(tabular:::.agl_latin1))
})

test_that(".device_afm_register serves hits and misses from the cache", {
  withr::local_options(tabular.device_metrics = TRUE)
  cache <- tabular:::.device_metrics_cache

  # Negative cache: a seeded FALSE short-circuits without a probe.
  neg_key <- tabular:::.device_afm_key("NoSuchFace-tabular-test")
  assign(neg_key, FALSE, envir = cache)
  withr::defer(rm(list = neg_key, envir = cache))
  expect_identical(
    tabular:::.device_afm_register("NoSuchFace-tabular-test"),
    NA_character_
  )
  # And the unknown face degrades to the serif default.
  expect_identical(
    tabular:::.resolve_afm_name("NoSuchFace-tabular-test"),
    "Times-Roman"
  )

  # Positive cache: .resolve_afm_name returns the surrogate key and
  # .text_width_em measures with the cached table.
  pos_key <- tabular:::.device_afm_key("FakeMono-tabular-test")
  fake <- list(
    chars = stats::setNames(
      rep(600L, 95L),
      vapply(32:126, intToUtf8, character(1))
    ),
    glyphs = stats::setNames(
      rep(600L, length(tabular:::.agl_latin1)),
      unname(tabular:::.agl_latin1)
    )
  )
  assign(pos_key, fake, envir = cache)
  withr::defer(rm(list = pos_key, envir = cache))
  expect_identical(
    tabular:::.resolve_afm_name("FakeMono-tabular-test"),
    pos_key
  )
  expect_identical(tabular:::.text_width_em("ab", pos_key), 1200L)
  # Latin-1 supplement resolves through the device glyph table.
  expect_identical(tabular:::.text_width_em("é", pos_key), 600L)
})

test_that("device metrics honour the tabular.device_metrics option", {
  withr::local_options(tabular.device_metrics = FALSE)
  expect_identical(
    tabular:::.device_afm_register("Some Custom Face"),
    NA_character_
  )
})

test_that("a device-measured face silences the decimal fidelity warning", {
  withr::local_options(tabular.device_metrics = TRUE)
  cache <- tabular:::.device_metrics_cache
  pos_key <- tabular:::.device_afm_key("FakeMono-tabular-test")
  fake <- list(
    chars = stats::setNames(
      rep(600L, 95L),
      vapply(32:126, intToUtf8, character(1))
    ),
    glyphs = stats::setNames(
      rep(600L, length(tabular:::.agl_latin1)),
      unname(tabular:::.agl_latin1)
    )
  )
  assign(pos_key, fake, envir = cache)
  withr::defer(rm(list = pos_key, envir = cache))

  tabular:::.fidelity_warn_reset()
  df <- data.frame(stat = c("8", "108.0"))
  spec <- tabular(df) |>
    define_cols(stat, label = "Value", align = "decimal") |>
    preset(font_family = "FakeMono-tabular-test")
  expect_no_warning(as_grid(spec))
})

test_that(".device_glyph_widths returns NULL without png capability", {
  testthat::local_mocked_bindings(
    capabilities = function(...) FALSE,
    .package = "base"
  )
  expect_null(tabular:::.device_glyph_widths("sans"))
})

test_that("a failed device probe writes the negative cache", {
  skip_if_not(isTRUE(capabilities("png")[[1L]]))
  withr::local_options(tabular.device_metrics = TRUE)
  # A png device that cannot open: the probe degrades to NULL ...
  testthat::local_mocked_bindings(
    png = function(...) stop("no bitmap device"),
    .package = "grDevices"
  )
  expect_null(tabular:::.device_glyph_widths("sans"))
  # ... and the register caches FALSE so the face is probed only once.
  key <- tabular:::.device_afm_key("ProbeFail-tabular-test")
  withr::defer(
    if (exists(key, envir = tabular:::.device_metrics_cache)) {
      rm(list = key, envir = tabular:::.device_metrics_cache)
    }
  )
  expect_identical(
    tabular:::.device_afm_register("ProbeFail-tabular-test"),
    NA_character_
  )
  expect_false(get(key, envir = tabular:::.device_metrics_cache))
})

test_that("degenerate measured widths are rejected", {
  skip_if_not(isTRUE(capabilities("png")[[1L]]))
  # All-zero advance widths (a face the device cannot really shape)
  # must not be cached as a usable metrics table.
  testthat::local_mocked_bindings(
    convertWidth = function(x, ...) rep(0, length(x)),
    .package = "grid"
  )
  expect_null(tabular:::.device_glyph_widths("sans"))
})

test_that(".device_afm_register rejects an all-blank chain", {
  withr::local_options(tabular.device_metrics = TRUE)
  expect_identical(tabular:::.device_afm_register(""), NA_character_)
})

test_that("a successful probe caches the measured table", {
  skip_if_not(isTRUE(capabilities("png")[[1L]]))
  withr::local_options(tabular.device_metrics = TRUE)
  # Positive advance widths regardless of the fonts on the host, so
  # the success path is deterministic on every platform.
  testthat::local_mocked_bindings(
    convertWidth = function(x, ...) rep(60, length(x)),
    .package = "grid"
  )
  key <- tabular:::.device_afm_key("ProbeOK-tabular-test")
  withr::defer(
    if (exists(key, envir = tabular:::.device_metrics_cache)) {
      rm(list = key, envir = tabular:::.device_metrics_cache)
    }
  )
  expect_identical(
    tabular:::.device_afm_register("ProbeOK-tabular-test"),
    key
  )
  cached <- get(key, envir = tabular:::.device_metrics_cache)
  expect_named(cached, c("chars", "glyphs"))
  expect_true(all(cached$chars == 600L))
})

test_that("dashes, quotes and wide spaces have their own width (#79)", {
  width <- \(x, font = "Helvetica") tabular:::.text_width_em(x, font)
  # En dash, em dash, right quote, minus sign.
  expect_identical(width("\u2013"), 556L)
  expect_identical(width("\u2014"), 1000L)
  expect_identical(width("\u2019", "Times-Roman"), 333L)
  expect_identical(width("\u2212"), 584L)
  # An em space is as wide as the font size, a figure space as a digit.
  expect_identical(width("\u2003"), 1000L)
  expect_identical(width("\u2002"), 500L)
  expect_identical(width("\u2007"), width("0"))
  expect_identical(width("\u200b"), 0L)
})

test_that("a column is wide enough for a label indented with an em space (#79)", {
  auto <- function(label) {
    grid <- as_grid(tabular(data.frame(term = c(label, "x"), n = 1:2)))
    as.numeric(grid@metadata$cols$term@width)
  }
  size <- preset_spec()@font_size
  expect_gte(
    auto("\u2003UNDIFFERENTIATED") - auto("UNDIFFERENTIATED"),
    0.99 * size / 72
  )
})

test_that("every Courier character is 600 wide, signs and Greek included (#87)", {
  one <- c("a", "\u2265", "\u2264", "\u03b1", "\u03a9", "\u221e", "\u0416")
  for (face in c("Courier", "Courier-Bold", "Courier-Oblique")) {
    expect_identical(
      tabular:::.text_width_em(one, face),
      rep(600L, length(one)),
      label = face
    )
  }
  expect_identical(
    tabular:::.text_width_em("\u2265 65 and \u2264 75", "Courier"),
    13L * 600L
  )
  # Characters that Courier does not hold keep their own width.
  expect_identical(tabular:::.text_width_em("\u4e2d", "Courier"), 1000L)
  expect_identical(tabular:::.text_width_em("e\u0301", "Courier"), 600L)
  # The other fonts keep the width of the Symbol font for these signs.
  expect_identical(tabular:::.text_width_em("\u2265", "Helvetica"), 549L)
})
