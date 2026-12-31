# engine_decimal.R — decimal-mark alignment for clinical TFL columns.
#
# Background:
#
#   Clinical tables routinely mix shapes within a single arm column. A
#   single "Age (years)" block typically holds an integer N row ("86"),
#   an est_spread Mean (SD) row ("75.2 (8.59)"), a float Median row
#   ("76.0"), a range Q1, Q3 row ("69.2, 81.8"), and integer Min / Max
#   rows ("61" / "88"). Pharma reviewers expect every numeric value's
#   first decimal mark to align on the same vertical line — the
#   integer's units digit must sit immediately above the float's
#   decimal point, and the float's decimal point must sit on the same
#   column as every other float's decimal point.
#
# Design (one-pass alignment with per-section refinement):
#
#   1. TOKENIZE — each cell decomposes into:
#        floats   : an ordered character vector of float tokens
#                   matching [<>=]?-?\d+(\.\d+)?  (one or more)
#        literals : K+1 fixed-string segments between/around the floats
#      A cell with no floats (e.g., "Yes", "Total", "") yields
#      floats = character(), literals = c(text).
#
#   2. OPAQUE — cells whose trimmed value matches `not_considered`
#      (e.g. "NR", "BLQ", "NE", "--") are flagged opaque BEFORE
#      width computation; they contribute nothing to slot widths and
#      render as raw text right-padded to column width. Closes the
#      missing-token class that galley / aligngen.sas both treat as
#      a first-class concept.
#
#   3. COLUMN FLOOR — when `sections` is non-NULL, a single pre-pass
#      across every non-opaque cell sets the floor for slot-1
#      sign+int width and comparator-prefix width. Each section's
#      `.compute_widths()` then uses `max(section_w, floor_w)` for
#      slot 1, so the leftmost integer column is uniform PAGE-WIDE
#      (within the arm column) while everything to its right stays
#      section-scoped. Matches the user's "86 75 14 69 align based
#      on page, after-the-integer goes per-section" rule.
#
#   4. SIGNATURE — each cell's signature is (n_floats, literals).
#      The section's DOMINANT signature is the most-floats,
#      most-frequent, first-appearing signature. The dominant
#      signature drives the canonical layout: its literals are the
#      section's canonical literals; its float count sets the
#      number of aligned slots.
#
#   5. WIDTHS — per slot k = 1..K_dominant compute:
#        int_w[k]    : max nchar(comparator+sign+int) across cells
#                      whose own slot-k float exists. The comparator
#                      (< > =) and sign fold INTO this field, so a
#                      leading symbol hugs its digit instead of
#                      reserving a separate column. Slot 1 is also
#                      floored by the column-wide value when
#                      sections-mode is active.
#        has_dec[k]  : any cell has a non-empty dec at slot k.
#        dec_w[k]    : max nchar(dec) across cells with non-empty
#                      dec at slot k.
#
#   6. RENDER — for each cell, one of:
#        OPAQUE          -> raw text (will be right-padded later).
#        DOMINANT        -> full slot-by-slot assembly.
#        PRIMARY-ONLY    -> non-dominant signature; align slot 1,
#                           concatenate raw remainder.
#
#   7. NORMALISE — every rendered string is right-padded with the
#      configured `pad` character to the column-wide max nchar, so
#      the column reads as a uniform block.
#
#   8. EDGE-TRIM — if every non-NA cell starts (or ends) with the
#      pad character, strip one column-wide. Iterate until at least
#      one cell has a non-pad edge. Removes phantom-padding
#      artifacts.
#
# Output is a character vector of the same length as the input. The
# pad character defaults to U+00A0 NBSP at the public API so the
# spacing survives proportional-font RTF / HTML / DOCX cells; the
# internal workhorse accepts an explicit `pad = " "` for ASCII
# debugging. The character-count alignment is the canonical
# invariant; backends translate the pad runs to font-metric padding
# (RTF dec-tabs, LaTeX \phantom, HTML width-set spans) at emit time.
#
# Deferred to the parked family-classifier follow-up (documented
# galley-GAPs, intentionally NOT handled here):
#   * Cross-family disambiguation in UNSECTIONED columns. When an
#     est_spread, a range, and an n_pct row share a float count in one
#     unsectioned column, they align per-dominant-signature and can read
#     ragged. Resolving this needs a family classifier (attempted once,
#     reverted as too hard). Sectioned columns are unaffected.
#   * Compound-shape refinement: N-denominator left-alignment inside
#     `n/N (pct%)`, trailing-value columns (`est (ci) pval`), and an
#     embedded missing token inside a CI (`(11.2, NR)`).
#   * A Min/Max integer row sharing a section with a Mean (SD) / Q1, Q3
#     float row reserves an empty decimal slot (so the integer's units
#     digit aligns under the float's units digit). This is
#     decimal-correct and kept as-is.

# ---------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------

# A float token: optional comparator prefix (< > =), optional sign,
# an integer part (with optional thousands separators) and / or a
# fractional part. Perl regex so the non-capturing groups parse
# cleanly.
#
# Three clinical edge cases the bare `\d+(\.\d+)?` form got wrong:
#   * leading-dot p-values: SAS prints `<.0001` / `.5934` with no
#     leading zero. The `\.\d+` alternative lets the decimal point
#     align with `0.5934` instead of treating `.` as a literal.
#   * thousands separators: a big-N count `1,234` is ONE integer, not
#     a `1` / `234` range. `\d{1,3}(?:,\d{3})+` claims it as a single
#     int token; a range comma (`2.0, 45.0`, comma-space) is left
#     alone because the group needs `,` immediately before 3 digits.
#   * range hyphens: an unspaced `61-88` Min-Max range is two POSITIVE
#     floats joined by a literal `-`, not `61` and `-88`. The negative
#     lookbehind `(?<![0-9])` blocks the sign when a digit immediately
#     precedes the `-`, so the hyphen stays in the inter-float literal.
#     A leading `-` (token start, or after `(` / `,` / space) is still a
#     sign, so genuine negatives (`-5.3`, `-0.0`, `(-0.21`) survive.
#   * a true minus sign (U+2212) is a sign as well as the hyphen, and so
#     is a plus: a change of `+1.5` stands above `-0.3`.
#   * a number may end in its mark (`21.`), which then lines up as well.
.float_token_re <-
  "(?:[<>=]?)(?:(?<![0-9])[-+\u2212]?)(?:(?:\\d{1,3}(?:,\\d{3})+|\\d+)(?:\\.\\d*)?|\\.\\d+)"

# Capturing version for parsing one token into components. Group 1
# is the comparator prefix; group 2 is the sign; group 3 is the
# integer part (may be empty for leading-dot values, may carry
# thousands commas); group 4 is the optional decimal part.
.float_parse_re <-
  "^([<>=]?)([-+\u2212]?)((?:\\d{1,3}(?:,\\d{3})+|\\d+)?)(?:\\.(\\d*))?$"

# Default pad character for the public API: Unicode NBSP (U+00A0).
# Survives RTF / HTML / DOCX cell rendering where ASCII space gets
# collapsed by the proportional-font layout. The internal pipeline
# accepts an explicit `pad` arg so callers (and tests) can swap in
# ASCII space for terminal-friendly output.
.nbsp <- "\u00a0"

# ---------------------------------------------------------------------
# Public entry — engine_decimal
# ---------------------------------------------------------------------

#' Apply decimal-mark alignment to columns flagged `align = "decimal"`
#'
#' Pure function. Called by the resolve engine after `engine_format()`
#' (so cells are already formatted to character) and before backend
#' emission. Returns the cell matrix with decimal-aligned columns
#' replaced by their column-aligned versions.
#'
#' @param cells_text A character matrix of formatted cell strings
#'   (one row per data row, one column per data column). Column
#'   names must match the names in `cols`.
#' @param cols A named list of `col_spec` objects, keyed by data
#'   column name. Columns whose `col_spec@align` is `"decimal"` are
#'   re-rendered; other columns pass through unchanged.
#' @param sections Optional length-`nrow(cells_text)` vector
#'   identifying the row group each row belongs to. Slot-1 sign+int
#'   width is still computed column-wide so the leftmost integer
#'   column aligns across sections; everything to its right (slot-1
#'   decimal portion and slots 2..K) is computed inside each section.
#'   `NULL` (default) means the entire column is one section.
#' @param not_considered Character vector of opaque tokens. Cells
#'   whose trimmed value matches any entry bypass alignment and
#'   contribute no slot widths. Use for clinical missing markers
#'   like `c("NR", "BLQ", "NE", "--")`.
#' @param pad Single-character padding string used between slot
#'   components and at the column-wide right-pad. Defaults to U+00A0
#'   non-breaking space so the spacing survives proportional-font
#'   rendering. Pass `" "` for terminal-friendly ASCII output.
#' @param edge_trim When `TRUE` (default), strip column-wide leading
#'   or trailing pad characters that every cell shares, until at
#'   least one cell has a non-pad edge.
#' @param metrics Character flag selecting the width-measurement
#'   backend. `"chars"` (default) pads by character count — the
#'   classic monospace assumption. `"afm"` activates AFM-em-aware
#'   widths, measuring each glyph against the active font's AFM and
#'   padding so the decimal mark falls on a single em-anchored column
#'   under proportional-font rendering.
#' @param afm_name Optional bundled-AFM short name selecting the font
#'   whose glyph widths drive `metrics = "afm"`. `NA_character_`
#'   (default) lets the resolver pick the active preset's body font;
#'   pass an explicit name like `"Times-Roman"` to override. Ignored
#'   when `metrics = "chars"`.
#' @return A character matrix with `nrow(cells_text)` rows and
#'   `ncol(cells_text)` columns. Same dimensions, dimnames preserved.
#' @keywords internal
#' @noRd
engine_decimal <- function(
  cells_text,
  cols,
  sections = NULL,
  not_considered = character(),
  mark = "auto",
  pad = .nbsp,
  edge_trim = TRUE,
  metrics = "chars",
  afm_name = NA_character_,
  cells = .decimal_cells(cells_text, cols)
) {
  col_names <- colnames(cells_text)
  # `afm_name` is one font for all columns, or one per column by name.
  measure <- .build_measure(metrics, afm_name[[1L]], pad)
  for (nm in col_names) {
    on <- cells[, nm]
    if (!any(on)) {
      next
    }
    if (nm %in% names(afm_name)) {
      measure <- .build_measure(metrics, afm_name[[nm]], pad)
    }
    cells_text[on, nm] <- .align_decimal_column(
      cells_text[on, nm],
      sections = sections[on],
      not_considered = not_considered,
      mark = mark,
      pad = pad,
      edge_trim = edge_trim,
      measure = measure
    )
  }
  cells_text
}

# Which body cells line up on the decimal mark: those of a decimal column
# and those whose style says so, but no text over several columns.
.decimal_cells <- function(cells_text, cols, cells_style = NULL) {
  names <- colnames(cells_text)
  on <- vapply(
    names,
    \(nm) is_col_spec(cols[[nm]]) && isTRUE(cols[[nm]]@align == "decimal"),
    NA
  )
  out <- matrix(
    rep(on, each = nrow(cells_text)),
    nrow(cells_text),
    length(names),
    dimnames = list(NULL, names)
  )
  if (is.null(cells_style)) {
    return(out)
  }
  grid <- .as_style_grid(cells_style)
  own <- vapply(attr(grid, "nodes"), \(x) x@decimal, NA)[unclass(grid)]
  out[!is.na(own)] <- own[!is.na(own)]
  out[.over_columns(grid, cols)] <- FALSE
  out
}

# Build the measurement function used throughout the alignment
# pipeline. Returns a closure `measure(s)` that takes a string and
# returns the count of `pad`-character equivalents — i.e. how many
# pad characters of glyph-width are needed to match the input
# string's rendered width.
#
# Two modes:
#
#   "chars" (default) — measure by character count. Each glyph
#                       counts as one unit. Cheap; matches the
#                       backward-compat behavior for monospace and
#                       for any backend that bypasses the AFM bridge.
#
#   "afm"             — measure by AFM em-width, scaled so one pad
#                       character is one unit. `pad` (typically NBSP)
#                       sets the unit scale; a glyph wider than the
#                       pad character counts as multiple units. The
#                       output is still NBSP-padded character data
#                       (backends consume unchanged) — the AFM math
#                       only changes how many NBSPs each slot
#                       receives so the visual alignment is correct
#                       in proportional fonts (Times-Roman, Helvetica)
#                       as well as monospace (Courier).
.build_measure <- function(metrics, afm_name, pad) {
  if (
    !identical(metrics, "afm") ||
      is.na(afm_name) ||
      !nzchar(afm_name)
  ) {
    return(function(s) {
      if (length(s) == 0L) {
        return(integer(0L))
      }
      nchar(s, type = "chars")
    })
  }
  # AFM mode: scale em-widths so one pad character == one unit.
  pad_em <- as.integer(.text_width_em(pad, afm_name))
  if (length(pad_em) != 1L || is.na(pad_em) || pad_em <= 0L) {
    # Defensive fallback: NBSP not in the font's metric table for
    # some reason. Use 250 em (Times-Roman's space width) so we
    # never divide by zero.
    pad_em <- 250L
  }
  function(s) {
    if (length(s) == 0L) {
      return(integer(0L))
    }
    em <- .text_width_em(s, afm_name)
    as.integer(round(em / pad_em))
  }
}

# ---------------------------------------------------------------------
# Per-column workhorse
# ---------------------------------------------------------------------

# Align one column of pre-formatted strings on the decimal mark.
#
# Pure function. Takes a character vector, returns a character vector
# of the same length with embedded `pad` padding so the leftmost
# decimal mark is at the same column position in every cell, and
# cells of matching signature are fully slot-aligned. Cells with no
# numeric content (or matching `not_considered`) are right-padded
# to the column width with raw text preserved.
#
# NA values pass through as NA (no alignment work). Caller is
# responsible for substituting NA with the desired display token
# before invoking this; we still guard against accidental NA
# passage.
#
# `sections` is an optional length-n vector identifying the row
# group each row belongs to. When provided:
#   * slot-1 sign+int width and comparator-prefix width are
#     computed COLUMN-WIDE (across all sections) so the leftmost
#     integer column aligns page-wide;
#   * every other slot width (slot-1 dec_w / has_dec, slots 2..K)
#     is computed INSIDE each section independently.
# When `sections = NULL` the entire column is one section.

# Canonicalise cell spacing before tokenisation so a family's rows share
# one signature regardless of how the upstream formatter padded them.
#
#   1. Collapse any run of ASCII spaces and / or U+00A0 NBSP to a single
#      ASCII space. This unifies ASCII-only, fully-NBSP, and mixed-pad
#      input (the engine re-pads its output with the configured `pad`,
#      so the collapse is idempotent against production NBSP padding).
#      It also turns outer NBSP into ASCII space so the caller's
#      `trimws()` can strip it (`trimws()` ignores NBSP).
#   2. Drop a single space immediately after `(` or `[` so the bracketed
#      field is flush. The engine's `int_w` / `dec_w` then fully own that
#      field's width and right-pad it; alignment never depends on caller
#      pre-padding. The structural n-to-`(` space is the LEADING char of
#      the `" ("` literal (before the bracket) and is preserved; a range
#      `", "` is a space not after a bracket and is untouched.
.normalize_decimal_input <- function(x) {
  x <- gsub("[ \u00a0]+", " ", x)
  gsub("([([]) ", "\\1", x)
}

# TRUE when a column writes decimals with a comma: some number has a comma
# that cannot separate thousands (`1,5`, `22,25`), and none has a point
# that cannot (`1.5`). `1,234` alone stays a thousands separator.
.is_decimal_comma <- function(x) {
  # A mark followed by anything but a group of exactly three digits.
  decimal <- function(mark) {
    any(grepl(
      sprintf("[0-9]%s(?![0-9]{3}(?![0-9]))[0-9]", mark),
      x,
      perl = TRUE
    ))
  }
  decimal(",") && !decimal("\\.")
}

.align_decimal_column <- function(
  values,
  sections = NULL,
  not_considered = character(),
  mark = "auto",
  pad = " ",
  edge_trim = TRUE,
  measure = NULL
) {
  if (is.null(measure)) {
    measure <- function(s) nchar(s, type = "chars")
  }
  n <- length(values)
  if (n == 0L) {
    return(values)
  }

  # Every line of a cell is a value of its own: align them all as one
  # longer column, then join each cell's lines again.
  if (any(grepl("\n", values, fixed = TRUE))) {
    # The added newline keeps an empty last line, which strsplit() drops.
    lines <- strsplit(gsub("\r\n", "\n", paste0(values, "\n")), "\n", TRUE)
    lines[is.na(values)] <- NA_character_
    row <- rep(seq_len(n), lengths(lines))
    out <- .align_decimal_column(
      unlist(lines),
      sections = sections[row],
      not_considered = not_considered,
      mark = mark,
      pad = pad,
      edge_trim = edge_trim,
      measure = measure
    )
    out <- vapply(split(out, row), paste, character(1L), collapse = "\n")
    out <- unname(out)
    out[is.na(values)] <- NA_character_
    return(out)
  }

  # Preserve NA positions; they round-trip unchanged.
  na_mask <- is.na(values)

  # Normalise spacing, then trim outer whitespace, before tokenising.
  # Normalisation runs FIRST so the opaque-detection and column-floor
  # passes below see the canonical form; it also rewrites outer NBSP to
  # ASCII space so `trimws()` (which ignores NBSP) can strip it.
  v <- character(n)
  v[!na_mask] <- .normalize_decimal_input(values[!na_mask])
  v[!na_mask] <- trimws(v[!na_mask], which = "both")

  # Everything below reads "." as the decimal mark, so a comma column is
  # swapped here and swapped back on the way out.
  comma <- mark == "," || (mark == "auto" && .is_decimal_comma(v[!na_mask]))
  swap <- function(x) if (comma) chartr(".,", ",.", x) else x
  v <- swap(v)
  not_considered <- swap(not_considered)

  # Identify opaque cells — those whose trimmed value matches any
  # token in `not_considered`. Opaque cells bypass alignment and do
  # not contribute to any slot width.
  opaque_mask <- logical(n)
  if (length(not_considered) > 0L) {
    opaque_mask[!na_mask] <- v[!na_mask] %in% not_considered
  }

  # Tokenise every non-NA cell ONCE, up front. Both the column-floor
  # pass and the per-section render read from this list, so a cell is
  # never tokenised twice. Opaque cells get the dummy "0 floats" token
  # (they bypass slot-width contribution and render as raw text); NA
  # cells stay NULL and are never read.
  all_tokens <- vector("list", n)
  for (i in which(!na_mask)) {
    all_tokens[[i]] <- if (opaque_mask[[i]]) {
      list(floats = character(), literals = v[[i]], parsed = list())
    } else {
      .tokenize_cell(v[[i]])
    }
  }

  # Compute the column-wide slot-1 floor across every non-NA,
  # non-opaque cell. Only needed in sections-mode; in single-section
  # mode the section's own slot-1 widths already span the column.
  column_floor <- NULL
  if (!is.null(sections)) {
    if (length(sections) != n) {
      cli::cli_abort(
        c(
          "{.arg sections} must be the same length as {.arg values}.",
          "x" = "Got length {length(sections)}, expected {n}."
        ),
        class = "tabular_error_input"
      )
    }
    contrib <- which(!na_mask & !opaque_mask)
    if (length(contrib) > 0L) {
      column_floor <- .compute_column_floor(
        v[contrib],
        measure = measure,
        tokens = all_tokens[contrib]
      )
    }
  }

  out <- character(n)
  out[na_mask] <- NA_character_

  if (is.null(sections)) {
    out <- .render_section(
      v = v,
      na_mask = na_mask,
      opaque_mask = opaque_mask,
      column_floor = NULL,
      pad = pad,
      measure = measure,
      tokens = all_tokens
    )
  } else {
    sec_ids <- .runs(sections)
    for (sid in unique(sec_ids)) {
      idx <- which(sec_ids == sid)
      keep <- idx[!na_mask[idx]]
      if (length(keep) == 0L) {
        next
      }
      rendered <- .render_section(
        v = v[keep],
        na_mask = rep(FALSE, length(keep)),
        opaque_mask = opaque_mask[keep],
        column_floor = column_floor,
        pad = pad,
        measure = measure,
        tokens = all_tokens[keep]
      )
      out[keep] <- rendered
    }
  }

  # Final pass: right-pad every non-NA cell to the column max width.
  # In "chars" mode this is identical to nchar; in "afm" mode the
  # measure closure scales by em-width / pad-em-width so the pad
  # count converges on visually-equal slot widths in proportional
  # fonts.
  if (any(!na_mask)) {
    cell_w <- measure(out[!na_mask])
    max_w <- max(cell_w)
    out[!na_mask] <- .pad_right(
      out[!na_mask],
      max_w,
      pad = pad,
      cell_w = cell_w
    )
  }

  # Symmetric edge-trim: strip column-wide leading / trailing pad
  # characters that every cell shares.
  if (edge_trim) {
    out <- .trim_symmetric(out, pad = pad)
  }

  swap(out)
}

# Render one section: tokenise, pick dominant, compute slot widths,
# render every cell. Assumes `v` is already trimmed.
#
# Opaque cells (those with `opaque_mask[i] == TRUE`) are skipped
# during tokenisation and rendered as their raw `v[i]` value.
#
# `tokens` (optional) is a list aligned 1:1 with `v` carrying each
# cell's pre-computed `.tokenize_cell()` result (opaque cells hold the
# dummy "0 floats" token). When supplied, no cell is re-tokenised here.
.render_section <- function(
  v,
  na_mask,
  opaque_mask,
  column_floor,
  pad,
  measure = function(s) nchar(s, type = "chars"),
  tokens = NULL
) {
  n <- length(v)
  out <- character(n)
  out[na_mask] <- NA_character_

  active <- which(!na_mask)
  if (length(active) == 0L) {
    return(out)
  }

  if (is.null(tokens)) {
    # Tokenise non-opaque cells; opaque cells get a dummy "0 floats"
    # token so they bypass slot-width contribution and the render
    # path returns their raw text.
    tokens <- vector("list", length(active))
    for (k in seq_along(active)) {
      i <- active[[k]]
      if (opaque_mask[[i]]) {
        tokens[[k]] <- list(
          floats = character(),
          literals = v[[i]],
          parsed = list()
        )
      } else {
        tokens[[k]] <- .tokenize_cell(v[[i]])
      }
    }
  } else {
    tokens <- tokens[active]
  }

  sigs <- vapply(tokens, .signature_key, character(1))
  dominant <- .pick_dominant(sigs, tokens)
  widths <- .compute_widths(
    tokens,
    dominant,
    column_floor = column_floor,
    measure = measure
  )

  for (k in seq_along(active)) {
    out[[active[[k]]]] <- .render_cell(
      tok = tokens[[k]],
      sig_key = sigs[[k]],
      dominant = dominant,
      widths = widths,
      pad = pad,
      measure = measure
    )
  }
  out
}

# Run-length encoder: returns a length-n integer vector where each
# entry identifies the run of identical adjacent values containing
# that row. `c("A","A","B","A")` -> `c(1, 1, 2, 3)`.
# Caller (`.align_decimal_column`) early-returns on length-0 input,
# so `x` always has at least one element here.
.runs <- function(x) {
  changed <- c(
    TRUE,
    x[-1L] != x[-length(x)] | is.na(x[-1L]) != is.na(x[-length(x)])
  )
  cumsum(changed)
}

# ---------------------------------------------------------------------
# Column floor (page-wide slot 1 widths)
# ---------------------------------------------------------------------

# Compute the column-wide slot-1 floor across every contributing
# (non-NA, non-opaque) cell. Returns a list with:
#   int_w : max nchar(comparator + sign + int) of the FIRST float
#           token (the comparator and sign fold into this field).
# Returns NULL if no cell has any float token.
# `tokens` (optional) is a list aligned 1:1 with `values` carrying each
# cell's pre-computed `.tokenize_cell()` result; when supplied, no cell
# is re-tokenised here.
.compute_column_floor <- function(
  values,
  measure = function(s) nchar(s, type = "chars"),
  tokens = NULL
) {
  int_w <- 0L
  any_float <- FALSE
  for (k in seq_along(values)) {
    tok <- if (is.null(tokens)) .tokenize_cell(values[[k]]) else tokens[[k]]
    if (length(tok$floats) == 0L) {
      next
    }
    any_float <- TRUE
    p <- tok$parsed[[1L]]
    # Comparator / sign fold into the int field (one right-aligned
    # unit), so `<1` hugs its digit and never reserves a column on
    # rows that lack a comparator.
    int_w <- max(int_w, measure(paste0(p$prefix, p$sign, p$int)))
  }
  if (!any_float) {
    return(NULL)
  }
  list(int_w = int_w)
}

# ---------------------------------------------------------------------
# Tokenisation
# ---------------------------------------------------------------------

# Decompose one cell string into a sequence of float tokens and the
# literal segments between / around them. Returns a list with:
#
#   floats   : character vector, length K (K >= 0). Each element is
#              one float token (matching `.float_token_re`).
#   literals : character vector, length K + 1. Element i is the
#              literal text BEFORE float i (literals[[1]] is the
#              leading literal; literals[[K + 1]] is the trailing
#              literal).
#   parsed   : list of K named lists with (prefix, sign, int, dec)
#              components per float token.
.tokenize_cell <- function(text) {
  if (!nzchar(text)) {
    return(list(
      floats = character(),
      literals = "",
      parsed = list()
    ))
  }

  # Scientific notation (e.g. "1.23e-04") would tokenize as TWO floats
  # (mantissa + exponent), splitting the value into garbage and skewing
  # the column's dominant signature. The float grammar has no exponent
  # branch, so treat any e-notation cell as a non-numeric literal: it
  # passes through verbatim and never drives alignment. (e-notation is
  # rare in TFLs, so unaligned-but-intact is the right trade.)
  if (grepl("[0-9][eE][+-]?[0-9]", text)) {
    return(list(
      floats = character(),
      literals = text,
      parsed = list()
    ))
  }

  m <- gregexpr(.float_token_re, text, perl = TRUE)[[1L]]
  starts <- as.integer(m)
  if (length(starts) == 1L && starts[[1L]] == -1L) {
    return(list(
      floats = character(),
      literals = text,
      parsed = list()
    ))
  }

  lengths <- attr(m, "match.length")
  ends <- starts + lengths - 1L
  k <- length(starts)

  floats <- substring(text, starts, ends)
  literals <- character(k + 1L)
  prev_end <- 0L
  for (i in seq_len(k)) {
    literals[[i]] <- substring(text, prev_end + 1L, starts[[i]] - 1L)
    prev_end <- ends[[i]]
  }
  literals[[k + 1L]] <- substring(text, prev_end + 1L, nchar(text))

  parsed <- lapply(floats, .parse_float_token)

  # The bracket of a single number belongs to it, "(1.88)" below "37.29":
  # the padding goes before the bracket. An interval keeps its brackets in
  # line, "( 5, 100)".
  if (k == 1L && literals[[1L]] %in% c("(", "[")) {
    parsed[[1L]]$prefix <- paste0(literals[[1L]], parsed[[1L]]$prefix)
    literals[[1L]] <- ""
  }

  list(
    floats = floats,
    literals = literals,
    parsed = parsed
  )
}

# Parse one float token into a named list of components. Caller
# (`.tokenize_cell`) guarantees `token` matched the same regex
# already, so `regmatches()` returns the full capture group set.
.parse_float_token <- function(token) {
  m <- regmatches(token, regexec(.float_parse_re, token))[[1L]]
  list(
    prefix = m[[2L]],
    sign = m[[3L]],
    int = m[[4L]],
    dec = if (length(m) >= 5L) m[[5L]] else "",
    mark = if (grepl(".", token, fixed = TRUE)) "." else ""
  )
}

# ---------------------------------------------------------------------
# Signature + dominance
# ---------------------------------------------------------------------

# Compute a stable string key for one cell's signature. Two cells
# share a signature iff they have the same float count AND identical
# literal segments. Cells with no floats share the signature "0|".
.signature_key <- function(tok) {
  k <- length(tok$floats)
  if (k == 0L) {
    return("0|")
  }
  paste0(k, "|", paste(tok$literals, collapse = "\x1f"))
}

# Pick the dominant signature for a section. Tie-break order:
#   1. highest float count
#   2. highest row count among ties
#   3. earliest first-appearance
# Returns a list with the dominant signature's key, k (float count),
# and literals vector. Returns NULL when the section has no numeric
# cells.
.pick_dominant <- function(sigs, tokens) {
  uniq <- unique(sigs)
  if (identical(uniq, "0|")) {
    return(NULL)
  }

  first_idx <- match(uniq, sigs)
  k_per_sig <- vapply(
    uniq,
    function(s) as.integer(sub("\\|.*$", "", s)),
    integer(1L)
  )
  count_per_sig <- vapply(uniq, function(s) sum(sigs == s), integer(1L))

  has_floats <- k_per_sig > 0L
  uniq <- uniq[has_floats]
  first_idx <- first_idx[has_floats]
  k_per_sig <- k_per_sig[has_floats]
  count_per_sig <- count_per_sig[has_floats]

  ord <- order(-k_per_sig, -count_per_sig, first_idx)
  dom_key <- uniq[[ord[[1L]]]]
  dom_idx <- first_idx[[ord[[1L]]]]
  dom_tok <- tokens[[dom_idx]]

  list(
    key = dom_key,
    k = length(dom_tok$floats),
    literals = dom_tok$literals
  )
}

# ---------------------------------------------------------------------
# Slot widths
# ---------------------------------------------------------------------

# Compute per-slot widths in the dominant layout. Returns a list
# with named integer vectors:
#
#   int_w[k]    width of the (comparator + sign + int) span at slot
#               k. The comparator and sign fold into this field.
#   has_dec[k]  TRUE if any cell has a decimal mark at slot k.
#   dec_w[k]    max width of the dec span at slot k (0 if none).
#
# When `column_floor` is non-NULL, slot 1's `int_w` is floored by the
# column-wide value, so the leftmost integer column aligns across all
# sections in the column.
#
# When no dominant signature exists (section is text-only), returns
# NULL.
.compute_widths <- function(
  tokens,
  dominant,
  column_floor = NULL,
  measure = function(s) nchar(s, type = "chars")
) {
  if (is.null(dominant)) {
    return(NULL)
  }

  k_dom <- dominant$k
  int_w <- integer(k_dom)
  dec_w <- integer(k_dom)
  has_dec <- logical(k_dom)

  for (i in seq_along(tokens)) {
    tok <- tokens[[i]]
    if (length(tok$floats) == 0L) {
      next
    }
    sig_key_i <- .signature_key(tok)
    is_dom_i <- identical(sig_key_i, dominant$key)
    # A non-dominant row only contributes to slot 1 widths; slots 2+
    # would distort the dominant layout because the row's slot-k
    # context (preceding literal, sibling literals) differs from
    # dominant's.
    k_contrib <- if (is_dom_i) length(tok$floats) else 1L
    k_contrib <- min(k_contrib, k_dom)
    for (k in seq_len(k_contrib)) {
      p <- tok$parsed[[k]]
      # Comparator + sign fold into the int field (one right-aligned
      # unit): `<1` and `-2` hug their digits.
      int_w[[k]] <- max(int_w[[k]], measure(paste0(p$prefix, p$sign, p$int)))
      if (nzchar(p$mark)) {
        has_dec[[k]] <- TRUE
        dec_w[[k]] <- max(dec_w[[k]], measure(p$dec))
      }
    }
  }

  # Apply the column-wide floor for slot 1 only.
  if (!is.null(column_floor) && k_dom >= 1L) {
    int_w[[1L]] <- max(int_w[[1L]], column_floor$int_w)
  }

  list(
    int_w = int_w,
    dec_w = dec_w,
    has_dec = has_dec
  )
}

# Compute the raw remainder text AFTER the cell's first float. For a
# cell with K floats, this is literals[[2]] followed by floats[[2]]
# followed by literals[[3]] ... up to literals[[K + 1]]. For a cell
# with K == 1, returns literals[[2]] alone. Caller guarantees k >= 1.
.raw_remainder_after_first_float <- function(tok) {
  k <- length(tok$floats)
  if (k == 1L) {
    return(tok$literals[[2L]])
  }
  parts <- character(2L * k - 1L)
  parts[[1L]] <- tok$literals[[2L]]
  for (j in seq.int(2L, k)) {
    parts[[2L * (j - 1L)]] <- tok$floats[[j]]
    parts[[2L * (j - 1L) + 1L]] <- tok$literals[[j + 1L]]
  }
  paste0(parts, collapse = "")
}

# ---------------------------------------------------------------------
# Render
# ---------------------------------------------------------------------

# Render one cell. Branches:
#   no floats             -> raw text (will be right-padded later)
#   dominant signature    -> full structured assembly
#   else (>=1 float)      -> primary-only with raw remainder
.render_cell <- function(
  tok,
  sig_key,
  dominant,
  widths,
  pad,
  measure = function(s) nchar(s, type = "chars")
) {
  k_row <- length(tok$floats)

  if (k_row == 0L) {
    return(tok$literals[[1L]])
  }

  is_dominant <- identical(sig_key, dominant$key)

  # A bracket that closes right after a single number hugs it: "(5)   ".
  close <- ""
  if (k_row == 1L && grepl("^[])]", tok$literals[[2L]])) {
    close <- tok$literals[[2L]]
    tok$literals[[2L]] <- ""
    is_dominant <- FALSE
  }

  out <- if (is_dominant) {
    .render_cell_dominant(tok, dominant, widths, pad, measure)
  } else {
    .render_cell_primary_only(tok, dominant, widths, pad, measure)
  }
  if (nzchar(close)) {
    number <- sub(paste0(pad, "+$"), "", out)
    out <- paste0(number, close, substring(out, nchar(number) + 1L))
  }
  out
}

# Full structured render — cell matches the dominant signature.
.render_cell_dominant <- function(
  tok,
  dominant,
  widths,
  pad,
  measure = function(s) nchar(s, type = "chars")
) {
  k <- dominant$k
  parts <- character(2L * k + 1L)
  parts[[1L]] <- dominant$literals[[1L]]
  for (j in seq_len(k)) {
    p <- tok$parsed[[j]]
    parts[[2L * j]] <- .render_slot(
      prefix = p$prefix,
      sign = p$sign,
      int = p$int,
      dec = p$dec,
      mark = p$mark,
      int_w = widths$int_w[[j]],
      has_dec = widths$has_dec[[j]],
      dec_w = widths$dec_w[[j]],
      pad = pad,
      measure = measure
    )
    parts[[2L * j + 1L]] <- dominant$literals[[j + 1L]]
    # A comma hugs a number without decimals: "52,   89", never "52  , 89".
    # The room for the decimals moves behind the separator, so the next
    # number stays in line.
    if (!nzchar(p$dec) && grepl("^[,;]", parts[[2L * j + 1L]])) {
      number <- sub(paste0(pad, "+$"), "", parts[[2L * j]])
      gap <- substring(parts[[2L * j]], nchar(number) + 1L)
      parts[[2L * j]] <- number
      parts[[2L * j + 1L]] <- paste0(parts[[2L * j + 1L]], gap)
    }
  }
  paste0(parts, collapse = "")
}

# Slot-1-only render — cell has at least one float but does not
# match the dominant signature. The cell's OWN leading literal is
# preserved so opening syntax (e.g. the "(" of "(0.3, 8.1)" when
# mixed with a dominant "13 (45.0)") survives intact. Using the
# dominant's literal here would silently drop the cell's leading
# punctuation — a correctness bug, since content beats alignment
# when the cell has a structurally different shape.
.render_cell_primary_only <- function(
  tok,
  dominant,
  widths,
  pad,
  measure = function(s) nchar(s, type = "chars")
) {
  p <- tok$parsed[[1L]]
  rendered_slot <- .render_slot(
    prefix = p$prefix,
    sign = p$sign,
    int = p$int,
    dec = p$dec,
    mark = p$mark,
    int_w = widths$int_w[[1L]],
    has_dec = widths$has_dec[[1L]],
    dec_w = widths$dec_w[[1L]],
    pad = pad,
    measure = measure
  )
  rest <- .raw_remainder_after_first_float(tok)
  if (!nzchar(p$dec) && grepl("^[,;]", rest)) {
    # As in `.render_cell_dominant()`: the comma hugs its number.
    number <- sub(paste0(pad, "+$"), "", rendered_slot)
    gap <- substring(rendered_slot, nchar(number) + 1L)
    rendered_slot <- number
    rest <- sub("^([,;][ \u00a0]*)", paste0("\\1", gap), rest)
  }
  paste0(tok$literals[[1L]], rendered_slot, rest)
}

# Render one slot: [pad-left(prefix+sign+int, int_w)] + [dot or pad,
# only if column has decimals at this slot] + [pad-right(dec, dec_w)].
# The comparator + sign fold into the left-aligned int unit.
.render_slot <- function(
  prefix,
  sign,
  int,
  dec,
  mark,
  int_w,
  has_dec,
  dec_w,
  pad,
  measure = function(s) nchar(s, type = "chars")
) {
  # Comparator + sign + int are one right-aligned unit: the leading
  # symbol hugs its digit (no separate, sibling-widening column).
  si_str <- paste0(prefix, sign, int)
  si_padded <- .pad_left(si_str, int_w, pad = pad, measure = measure)

  if (has_dec) {
    if (nzchar(mark)) {
      dec_padded <- .pad_right(dec, dec_w, pad = pad, measure = measure)
      paste0(si_padded, mark, dec_padded)
    } else {
      paste0(si_padded, pad, strrep(pad, dec_w))
    }
  } else {
    si_padded
  }
}

# ---------------------------------------------------------------------
# Padding helpers
# ---------------------------------------------------------------------

# Left-pad `x` to `width` units of `measure(x)` using `pad`. With
# the default `measure`, the units are characters (today's
# behavior); with the AFM measure they're NBSP-em-equivalents so
# proportional fonts align visually. Shorter values are padded;
# longer values pass through unchanged. Optionally accepts a
# pre-computed `cell_w` vector to avoid re-measuring inside hot
# loops.
.pad_left <- function(
  x,
  width,
  pad = " ",
  measure = function(s) nchar(s, type = "chars"),
  cell_w = NULL
) {
  if (width <= 0L) {
    return(x)
  }
  n <- if (is.null(cell_w)) measure(x) else cell_w
  need <- pmax(0L, width - n)
  paste0(vapply(need, function(k) strrep(pad, k), character(1L)), x)
}

# Right-pad `x` to `width` units of `measure(x)` using `pad`.
# Shorter values are padded; longer values pass through unchanged.
# Optionally accepts a pre-computed `cell_w` vector.
.pad_right <- function(
  x,
  width,
  pad = " ",
  measure = function(s) nchar(s, type = "chars"),
  cell_w = NULL
) {
  if (width <= 0L) {
    return(x)
  }
  n <- if (is.null(cell_w)) measure(x) else cell_w
  need <- pmax(0L, width - n)
  paste0(x, vapply(need, function(k) strrep(pad, k), character(1L)))
}

# ---------------------------------------------------------------------
# Symmetric edge-trim
# ---------------------------------------------------------------------

# If every non-NA cell starts with `pad`, strip ONE column-wide.
# Symmetric for trailing. Conservative single-strip per side to
# match aligngen.sas's allign_chk1 / allign_chk2 post-process
# (lines 1462-1480 of `aligngen.sas`). Caps at "do not shrink any
# cell below 1 character" so a NA-only / single-cell-of-pad column
# passes through.
.trim_symmetric <- function(out, pad) {
  active <- !is.na(out)
  if (!any(active)) {
    return(out)
  }
  pad_n <- nchar(pad, type = "chars")
  if (pad_n != 1L) {
    return(out)
  }

  cur <- out[active]
  n <- nchar(cur, type = "chars")
  # Don't strip anything if any row would shrink below 1 char.
  if (any(n <= 1L)) {
    return(out)
  }

  # Left strip: if every cell's first char is pad, drop it.
  leads <- substr(cur, 1L, 1L)
  if (all(leads == pad)) {
    cur <- substr(cur, 2L, n)
    n <- n - 1L
  }

  if (any(n <= 1L)) {
    out[active] <- cur
    return(out)
  }

  # Right strip: if every cell's last char is pad, drop it.
  trails <- substr(cur, n, n)
  if (all(trails == pad)) {
    cur <- substr(cur, 1L, n - 1L)
  }

  out[active] <- cur
  out
}
