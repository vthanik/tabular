test_that(".available_content_width handles letter portrait + landscape", {
  # Letter portrait, 1in all sides -> 8.5 - 2 = 6.5
  p <- preset_spec(
    paper_size = "letter",
    orientation = "portrait",
    margins = 1
  )
  expect_equal(tabular:::.available_content_width(p), 6.5)

  # Letter landscape, 1in all sides -> 11 - 2 = 9
  p_land <- preset_spec(
    paper_size = "letter",
    orientation = "landscape",
    margins = 1
  )
  expect_equal(tabular:::.available_content_width(p_land), 9)
})

test_that(".available_content_width handles A4 + dim-string margins", {
  # A4 portrait, 2cm all sides -> 8.27 - 2 * (2/2.54) ≈ 6.69
  p <- preset_spec(
    paper_size = "a4",
    orientation = "portrait",
    margins = "2cm"
  )
  expect_equal(
    tabular:::.available_content_width(p),
    8.27 - 2 * (2 / 2.54),
    tolerance = 1e-6
  )
})

test_that(".available_content_width handles 2-length (vertical horizontal) margins", {
  # margins = c("1in", "0.5in") -> 1in top/bottom, 0.5in left/right.
  # Content width = 8.5 - 0.5 - 0.5 = 7.5.
  p <- preset_spec(
    paper_size = "letter",
    orientation = "portrait",
    margins = c("1in", "0.5in")
  )
  expect_equal(tabular:::.available_content_width(p), 7.5)
})

test_that(".available_content_width handles 4-length CSS-shorthand margins", {
  # c(top, right, bottom, left) = c("1in", "0.25in", "1in", "0.75in")
  # Content width = 8.5 - 0.25 - 0.75 = 7.5.
  p <- preset_spec(
    paper_size = "letter",
    orientation = "portrait",
    margins = c("1in", "0.25in", "1in", "0.75in")
  )
  expect_equal(tabular:::.available_content_width(p), 7.5)
})

test_that(".compute_col_width orders short < medium < long content", {
  p <- preset_spec(font_family = "serif", font_size = 10)
  short <- tabular:::.compute_col_width(c("n", "5", "10"), header = "N", p)
  medium <- tabular:::.compute_col_width(
    c("Placebo", "Active 50mg", "Active 100mg"),
    header = "Treatment",
    p
  )
  long <- tabular:::.compute_col_width(
    c("Cardiac disorders", "Skin and subcutaneous tissue disorders"),
    header = "System Organ Class",
    p
  )
  expect_true(short < medium)
  expect_true(medium < long)
})

test_that(".compute_col_width floors empty content at .min_auto_width_in", {
  p <- preset_spec(font_family = "serif", font_size = 10)
  expect_equal(
    tabular:::.compute_col_width(character(0L), header = "", p),
    tabular:::.min_auto_width_in
  )
  expect_equal(
    tabular:::.compute_col_width(c("", "", ""), header = "", p),
    tabular:::.min_auto_width_in
  )
})

test_that(".compute_col_width takes max line for multi-line cells", {
  p <- preset_spec(font_family = "serif", font_size = 10)
  # Multi-line cell with one long line and one short line —
  # column should be wide enough for the long line, not the sum.
  multi_line <- tabular:::.compute_col_width(
    c("short\nMuch longer line here"),
    header = "",
    p
  )
  long_only <- tabular:::.compute_col_width(
    c("Much longer line here"),
    header = "",
    p
  )
  expect_equal(multi_line, long_only)
})

test_that(".compute_col_width scales with font_size", {
  p10 <- preset_spec(font_family = "serif", font_size = 10)
  p14 <- preset_spec(font_family = "serif", font_size = 14)
  # Same content, larger font -> wider column. Padding contributes
  # a fixed offset (independent of font size), so the ratio is
  # less than 14/10, but width must be strictly greater.
  w10 <- tabular:::.compute_col_width(c("Hello"), header = "", p10)
  w14 <- tabular:::.compute_col_width(c("Hello"), header = "", p14)
  expect_true(w14 > w10)
})

test_that(".compute_col_width uses bold AFM for header", {
  # When body is empty and header is the only content, bold
  # variant width is used. Helvetica-Bold em widths exceed
  # Helvetica regular widths -> bold header is wider for the same
  # text. Use a long single word (no ASCII space) so header-by-word
  # auto-fit measures the whole string against the full-line body, and
  # the string is long enough that the .min_auto_width_in floor doesn't
  # clamp both to the same value.
  p <- preset_spec(font_family = "sans", font_size = 10)
  txt <- "Treatment-Emergent-Adverse-Events"
  hdr_only <- tabular:::.compute_col_width(character(0L), header = txt, p)
  body_only <- tabular:::.compute_col_width(c(txt), header = "", p)
  expect_true(hdr_only > body_only)
})

# ---------------------------------------------------------------------
# Auto-fit "by word" (header) — HTML parity (wraps at ASCII spaces;
# NBSP non-breaking; body never wraps)
# ---------------------------------------------------------------------

test_that(".compute_col_width sizes the header to its widest WORD, not its line", {
  p <- preset_spec()
  # "n, median" wraps at the ASCII space, so the column sizes to the
  # widest word ("median"), letting Word/LaTeX wrap the header.
  w_phrase <- tabular:::.compute_col_width(c("12", "45.6"), "n, median", p)
  w_word <- tabular:::.compute_col_width(c("12", "45.6"), "median", p)
  expect_equal(w_phrase, w_word)
})

test_that(".compute_col_width keeps an NBSP header whole (non-breaking)", {
  p <- preset_spec()
  nbsp <- " "
  w_nbsp <- tabular:::.compute_col_width(
    "12",
    paste0("Mean", nbsp, "(SD)"),
    p
  )
  w_space <- tabular:::.compute_col_width("12", "Mean (SD)", p)
  # NBSP is not a break point, so the column must hold the full string;
  # the space-separated variant only needs its widest word.
  expect_gt(w_nbsp, w_space)
})

test_that(".compute_col_width never word-splits BODY cells (numerics never wrap)", {
  p <- preset_spec()
  # A body value with a space sizes the column to its full width (no
  # word-split), so it never wraps; the header is empty here.
  w_body <- tabular:::.compute_col_width("Active 100 mg", "", p)
  w_word <- tabular:::.compute_col_width("Active", "", p)
  expect_gt(w_body, w_word)
})

test_that(".compute_col_width reserves a significant-space header under preserve, floors it under collapse", {
  p_preserve <- preset_spec()
  p_collapse <- preset_spec(whitespace = "collapse")
  w_empty <- tabular:::.compute_col_width("1", "", p_preserve)
  w_pre <- tabular:::.compute_col_width("1", "   ", p_preserve)
  w_col <- tabular:::.compute_col_width("1", "   ", p_collapse)
  # Preserve (default): a significant-space header is non-breaking, so its
  # width is reserved beyond the empty / floor baseline (B5 indent fix).
  expect_gt(w_pre, w_empty)
  # Collapse: the backend folds the run, so the header floors to empty.
  expect_equal(w_col, w_empty)
})

test_that(".compute_col_width reserves a hand-built leading indent under preserve", {
  p <- preset_spec()
  # "     Placebo" is one non-breaking wrap unit under preserve, so the
  # leading indent widens the column past the bare word.
  w_indent <- tabular:::.compute_col_width("1", "     Placebo", p)
  w_word <- tabular:::.compute_col_width("1", "Placebo", p)
  expect_gt(w_indent, w_word)
  # A normal multi-word header still wraps word-by-word (no over-reserve).
  w_phrase <- tabular:::.compute_col_width("1", "Adverse Event Term", p)
  w_widest <- tabular:::.compute_col_width("1", "Adverse", p)
  expect_equal(w_phrase, w_widest)
})

test_that(".compute_col_width breaks a multi-line header on \\n (author break)", {
  p <- preset_spec()
  # "Difference\nN=12" -> author break -> widest word is "Difference",
  # narrower than the same characters as one unbroken word.
  w_ml <- tabular:::.compute_col_width("1", "Difference\nN=12", p)
  w_joined <- tabular:::.compute_col_width("1", "DifferenceN=12", p)
  expect_lt(w_ml, w_joined)
})

test_that("preset_spec carries cell_padding default c(0, 5.4) (padding SSOT)", {
  expect_equal(as.numeric(preset_spec()@cell_padding), c(0, 5.4))
  expect_equal(tabular:::.cell_padding_lr(preset_spec()), c(5.4, 5.4))
})

test_that("cell_padding is settable via preset(), CSS shorthand 1/2/4", {
  p1 <- preset(tabular(data.frame(x = 1)), cell_padding = 3)
  expect_equal(as.numeric(p1@preset@cell_padding), 3)
  p2 <- preset(tabular(data.frame(x = 1)), cell_padding = c(0, 4, 0, 2))
  expect_equal(as.numeric(p2@preset@cell_padding), c(0, 4, 0, 2))
})

test_that(".cell_padding_lr resolves the horizontal pair from cell_padding", {
  # scalar -> all sides; length-2 c(v, h) -> both horizontals = h;
  # length-4 c(t, r, b, l) -> c(left, right).
  expect_equal(tabular:::.cell_padding_lr(preset_spec()), c(5.4, 5.4))
  expect_equal(
    tabular:::.cell_padding_lr(preset_spec(cell_padding = c(2, 4))),
    c(4, 4)
  )
  expect_equal(
    tabular:::.cell_padding_lr(preset_spec(cell_padding = c(0, 4, 0, 2))),
    c(2, 4)
  )
})

test_that(".compute_col_width adds the total horizontal padding (padding SSOT)", {
  # Measurement adds left + right from cell_padding_h, not a hardcoded
  # constant. Width gains pad_h_pt / 72 inches.
  p <- preset_spec(font_family = "serif", font_size = 10)
  w_default <- tabular:::.compute_col_width(c("Placebo"), header = "", p)
  w_explicit <- tabular:::.compute_col_width(
    c("Placebo"),
    header = "",
    p,
    pad_h_pt = 10.8 # 2 * 5.4
  )
  expect_equal(w_default, w_explicit)

  # A c(vertical, horizontal) preset measures with horizontal on both
  # sides, so the total equals 2 * horizontal.
  p_pair <- preset_spec(
    font_family = "serif",
    font_size = 10,
    cell_padding = c(0, 3)
  )
  expect_equal(
    tabular:::.compute_col_width(c("Placebo"), header = "", p_pair),
    tabular:::.compute_col_width(c("Placebo"), header = "", p, pad_h_pt = 6)
  )
})

test_that(".resolve_col_widths measures with body padding override (padding SSOT)", {
  # A body @padding override (preset(padding = list(body = N)) or
  # style(padding = N)) must drive measurement, not just
  # render. `.resolve_col_widths` reads the resolved cells_style padding so
  # auto widths track the rendered cell margin.
  spec <- tabular(data.frame(grp = c("A", "B"), n = c("10", "20"))) |>
    define_cols(c(grp, n), width = "auto")
  cells_text <- matrix(
    c("A", "B", "10", "20"),
    nrow = 2,
    dimnames = list(NULL, c("grp", "n"))
  )
  labels <- list(
    grp = tabular:::.parse_inline("grp"),
    n = tabular:::.parse_inline("n")
  )

  none <- tabular:::.resolve_col_widths(spec, cells_text, labels)

  padded <- style(spec, padding = c(left = 20, right = 20))
  widened <- tabular:::.resolve_col_widths(
    spec,
    cells_text,
    labels,
    cells_style = tabular:::engine_style(padded)
  )

  # 20pt/side vs 5.4pt default -> each auto col gains 2 * (20 - 5.4) / 72 in.
  expect_equal(
    widened[["grp"]]@width - none[["grp"]]@width,
    2 * (20 - 5.4) / 72,
    tolerance = 1e-9
  )
})

test_that("one padded cell widens its column only when its text needs it", {
  spec <- tabular(data.frame(a = c("a long value", "x"), b = c("y", "z")))
  widths <- function(spec) {
    cols <- as_grid(spec)@metadata$cols
    vapply(cols, \(col) col@width, numeric(1L))
  }
  plain <- widths(spec)
  pad <- function(i) {
    widths(style(spec, rows = i, cols = a, padding = c(left = 25.4)))
  }
  expect_identical(pad(2), plain)
  expect_equal(pad(1) - plain, c(a = 20 / 72, b = 0), tolerance = 1e-9)
})

test_that(".distribute_widths is no-op when sum of pinned fits", {
  widths <- list(
    a = list(kind = "pin", value = 2),
    b = list(kind = "pin", value = 1.5),
    c = list(kind = "pin", value = 1)
  )
  result <- tabular:::.distribute_widths(widths, available = 6.5)
  expect_equal(unname(result), c(2, 1.5, 1))
})

test_that(".distribute_widths adds only 1 pt when sum of auto fits (#87)", {
  widths <- list(
    a = list(kind = "auto", value = 2),
    b = list(kind = "auto", value = 1.5),
    c = list(kind = "auto", value = 1)
  )
  result <- tabular:::.distribute_widths(widths, available = 6.5)
  # No expansion to fill: natural-fit semantics.
  expect_equal(unname(result), c(2, 1.5, 1) + 1 / 72)
})

test_that(".distribute_widths keeps natural auto width on overflow + warns", {
  widths <- list(
    a = list(kind = "auto", value = 4),
    b = list(kind = "auto", value = 4),
    c = list(kind = "auto", value = 2)
  )
  # Sum 10 > available 5: Word AutoFit-to-Contents keeps natural
  # widths and warns instead of shrinking.
  expect_warning(
    tabular:::.distribute_widths(widths, available = 5),
    class = "tabular_warning_layout"
  )
  result <- suppressWarnings(
    tabular:::.distribute_widths(widths, available = 5)
  )
  expect_equal(unname(result), c(4, 4, 2))
})

test_that(".distribute_widths preserves pinned, keeps natural auto on remainder", {
  widths <- list(
    pinned = list(kind = "pin", value = 3),
    a = list(kind = "auto", value = 3),
    b = list(kind = "auto", value = 3)
  )
  # available = 5, pinned = 3, remaining = 2, auto sum = 6 > 2:
  # autos keep natural width (3 each) and the call warns.
  expect_warning(
    tabular:::.distribute_widths(widths, available = 5),
    class = "tabular_warning_layout"
  )
  result <- suppressWarnings(
    tabular:::.distribute_widths(widths, available = 5)
  )
  expect_equal(unname(result), c(3, 3, 3))
})

test_that(".distribute_widths resolves percent against available", {
  widths <- list(
    a = list(kind = "pct", value = 50),
    b = list(kind = "pct", value = 30),
    c = list(kind = "auto", value = 1)
  )
  # 50% of 10 = 5, 30% of 10 = 3, auto fits in remaining 2.
  result <- tabular:::.distribute_widths(widths, available = 10)
  expect_equal(unname(result), c(5, 3, 1 + 1 / 72))
})

test_that(".distribute_widths warns on pinned overflow", {
  widths <- list(
    a = list(kind = "pin", value = 10),
    b = list(kind = "auto", value = 1)
  )
  expect_warning(
    result <- tabular:::.distribute_widths(widths, available = 5),
    class = "tabular_warning_layout"
  )
  # Auto-sized column left at natural width (1), pin honoured (10).
  expect_equal(unname(result), c(10, 1))
})

test_that(".distribute_widths handles empty input", {
  expect_equal(
    tabular:::.distribute_widths(list(), available = 6.5),
    numeric(0L)
  )
})

test_that(".ast_flatten_text drops markup, preserves text", {
  ast_plain <- tabular:::.parse_inline("plain text")
  expect_equal(tabular:::.ast_flatten_text(ast_plain), "plain text")

  ast_md <- tabular:::.parse_inline(tabular::text_md("**bold** and *italic*"))
  # Should yield bare "bold and italic" with no asterisks.
  flat <- tabular:::.ast_flatten_text(ast_md)
  expect_false(grepl("\\*", flat))
  expect_true(grepl("bold", flat))
  expect_true(grepl("italic", flat))
})

test_that(".ast_flatten_text returns empty string for non-AST input", {
  expect_equal(tabular:::.ast_flatten_text(NULL), "")
  expect_equal(tabular:::.ast_flatten_text("not an ast"), "")
})

test_that("preset_spec validates cell_padding length + sign (padding SSOT)", {
  # Length 1 (all), 2 (vertical horizontal), and 4 (t r b l) are valid.
  expect_true(is_preset_spec(preset_spec(cell_padding = 4)))
  expect_true(is_preset_spec(preset_spec(cell_padding = c(2, 4))))
  expect_true(is_preset_spec(preset_spec(cell_padding = c(1, 2, 3, 4))))
  # Length 3, negative, or NA are rejected.
  expect_error(preset_spec(cell_padding = c(1, 2, 3)), "cell_padding")
  expect_error(preset_spec(cell_padding = -1), "cell_padding")
  expect_error(preset_spec(cell_padding = c(1, NA)), "cell_padding")
})

test_that("a header cell with its own margin widens its column only", {
  width_of <- function(spec) {
    vapply(as_grid(spec)@metadata$cols, \(x) x@width, numeric(1L))
  }
  spec <- tabular(data.frame(aa = "1", bb = "2")) |>
    define_cols(label = c(aa = "Heading", bb = "Heading"))
  padded <- style(spec, cols = aa, part = "header", padding = c(left = 20))
  gain <- width_of(padded) - width_of(spec)
  expect_equal(gain[["aa"]], (20 - 5.4) / 72, tolerance = 1e-6)
  expect_equal(gain[["bb"]], 0)
})

test_that("a column is measured in the font its cells and header are set in", {
  width <- function(...) {
    spec <- tabular(data.frame(a = c("wide text here", "x"))) |>
      define_cols(a, label = "A") |>
      style(...)
    # Less the cell padding and the 1 pt that keeps Word from wrapping.
    as_grid(spec)@metadata$cols$a@width - 11.8 / 72
  }
  plain <- width(italic = TRUE)
  expect_equal(
    width(rows = 1, font_size = 20),
    2 * plain,
    tolerance = 1e-6
  )
  # Only the wide cell counts: the short one may be large.
  expect_equal(width(rows = 2, font_size = 20), plain)
  # A proportional font needs less room than the fixed-pitch default.
  expect_lt(width(font_family = "Times"), plain)
  # The header is bold Courier, one character of 0.6 em.
  expect_equal(
    width(part = "header", font_size = 200),
    0.6 * 200 / 72,
    tolerance = 1e-6
  )
})

test_that("the columns under a spanner hold its longest word", {
  data <- data.frame(a = "1", b = "2", c = "3")
  widths <- function(spec) {
    vapply(as_grid(spec)@metadata$cols, \(x) x@width, 1)[c("a", "b", "c")]
  }
  plain <- widths(tabular(data))
  spec <- tabular(data) |>
    spanners("Treatments given" = c("a", "b"), "Total" = "c")
  # 10 and 5 characters of Courier at 10pt, the cell padding, and 1 pt for
  # each column that is measured.
  got <- widths(spec)
  expect_equal(sum(got[1:2]), (10 * 6 + 12.8) / 72, tolerance = 1e-6)
  expect_equal(got[["a"]], got[["b"]])
  expect_equal(got[["c"]], (5 * 6 + 11.8) / 72, tolerance = 1e-6)
  # A width that was asked for stays.
  got <- widths(spec |> define_cols(a, width = 0.3))
  expect_equal(got[["a"]], 0.3)
  expect_equal(sum(got[1:2]), (10 * 6 + 11.8) / 72, tolerance = 1e-6)
  # A spanner that fits changes nothing.
  expect_equal(widths(tabular(data) |> spanners("x" = c("a", "b"))), plain)
})

test_that("a column gets up to 1 pt more than its longest text (#87)", {
  share <- function(widths, available, ...) {
    records <- lapply(widths, \(w) list(kind = "auto", value = w))
    tabular:::.distribute_widths(records, available = available, ...)
  }
  pt <- 1 / 72
  expect_equal(share(c(a = 2, b = 1), 6), c(a = 2 + pt, b = 1 + pt))
  # Less room than 1 pt for each column is shared out, never exceeded.
  expect_equal(sum(share(c(a = 2, b = 1), 3 + pt)), 3 + pt)
  # No room: the widths stay as they are.
  expect_equal(share(c(a = 2, b = 1), 3), c(a = 2, b = 1))
  # A width that you set does not change.
  expect_equal(
    tabular:::.distribute_widths(
      list(
        a = list(kind = "pin", value = 2),
        b = list(kind = "auto", value = 1)
      ),
      available = 6
    ),
    c(a = 2, b = 1 + pt)
  )
  # `fixed` and `window` have their own widths.
  expect_equal(sum(share(c(a = 2, b = 1), 6, mode = "window")), 6)
})

test_that("no text in a Courier column needs more than its cell in Word (#87)", {
  # Courier New is 1229 of 2048 units wide, 600.098 of 1000.
  text <- c("65 and over", "\u2265 65 and \u2264 75", "abcdefghijk")
  for (x in text) {
    spec <- tabular(data.frame(a = x), titles = "T") |>
      preset(font_family = "Courier New", font_size = 10)
    grid <- as_grid(spec)
    pad <- sum(tabular:::.cell_padding_lr(tabular:::.effective_preset(spec)))
    room <- grid@metadata$cols[["a"]]@width * 72
    expect_gt(room - pad, nchar(x) * 10 * 1229 / 2048, label = x)
  }
})
