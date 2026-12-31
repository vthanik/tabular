# geometry.R — internal unit-conversion and page-geometry helpers
# shared by engine_paginate (page row-budget) and the upcoming
# engine_decimal phase (decimal alignment via font metrics). All
# functions are pure; no I/O, no state. Names are dot-prefixed and
# never exported.
#
# The twips model is portable: 1440 twips = 1 inch, 20 twips = 1
# point. Galley uses the same units throughout its render stack; we
# port the small set we need rather than depending on it.

# Paper sizes in twips (width x height in portrait orientation).
# Values taken from the W3C @page reference and verified against
# Word's page-setup dialog. landscape() swaps width and height.
.tabular_paper_twips <- list(
  letter = c(width = 12240L, height = 15840L),
  a4 = c(width = 11906L, height = 16838L),
  legal = c(width = 12240L, height = 20163L)
)

# Height of a line of text as a multiple of the font size: what Word gives
# Courier New, and Arial and Times New Roman. Word reads it from the font, so
# the PDF engines get the same number and every format ends its pages at the
# same row.
# ponytail: any other font counts as one of these; read its ascent and
# descent with systemfonts if its pages must match too.
.line_ratio <- function(font_family = "mono") {
  if (identical(.font_generic_class(font_family), "mono")) 1.1328 else 1.1499
}

# Inches -> twips. 1in = 1440 twips.
.inches_to_twips <- function(inches) as.integer(round(inches * 1440))

# Points -> twips. 1pt = 20 twips.
.pt_to_twips <- function(pt) as.integer(round(pt * 20))

# Paper dimensions accounting for orientation. Returns a length-2
# named integer vector: c(width = w, height = h) in twips. Aborts
# (internal) if the paper key is unknown — callers gate this via
# preset_spec validators so end users see a friendly verb error.
.paper_dims_twips <- function(paper = "letter", orientation = "portrait") {
  dims <- .tabular_paper_twips[[paper]]
  if (is.null(dims)) {
    cli::cli_abort(
      c(
        "Unknown paper {.val {paper}}.",
        "i" = "Known: {.val {names(.tabular_paper_twips)}}."
      ),
      class = "tabular_error_input"
    )
  }
  if (orientation == "landscape") {
    c(width = unname(dims[["height"]]), height = unname(dims[["width"]]))
  } else {
    dims
  }
}

# Space above and below the text of a body row: that of the table's own style,
# else the `cell_padding` of the preset, which is 0 there by default.
.row_padding <- function(cells_style, preset = NULL) {
  sides <- .node_padding(.grid_default(cells_style))[c("top", "bottom")]
  base <- c(top = 0, bottom = 0)
  if (is_preset_spec(preset)) {
    base <- .cell_padding_sides(preset)[names(base)]
  }
  ifelse(is.na(sides), base, sides)
}

# What each cell of a row has above and below its text, as Word draws it: the
# most of any cell counts for the whole row. `pads` holds one
# c(top, bottom) in points per cell. 1 pt of the bottom padding belongs to the
# paragraph of its own cell (see `.text_tail()`).
.even_padding <- function(pads) {
  low <- vapply(pads, `[[`, 0, "bottom")
  tail <- pmin(1, low)
  top <- max(vapply(pads, `[[`, 0, "top"))
  lapply(max(low - tail) + tail, \(x) c(top = top, bottom = x))
}

# The same for a row of the column header, which sits between two rules.
.tabular_header_pad_pt <- 3

# Row height in twips for body text at the given point size. Uses
# the LaTeX Companion formula:
#   height = array_stretch * (extra_row_height_pt + baseline_skip_pt)
#   baseline_skip = .line_ratio(font_family) * font_size_pt
# Defaults match a single-spaced regulatory body row.
.row_height_twips <- function(
  font_size_pt,
  array_stretch = 1.0,
  extra_row_height_pt = 0,
  font_family = "mono"
) {
  baseline_pt <- .line_ratio(font_family) * font_size_pt
  height_pt <- array_stretch * (extra_row_height_pt + baseline_pt)
  .pt_to_twips(height_pt)
}

# The same in the font of a preset, and in its size unless `size` is given.
.preset_row_twips <- function(preset, size = preset@font_size) {
  .row_height_twips(size, font_family = preset@font_family)
}

# Resolve top/bottom margin twips from preset@margins. `margins`
# follows CSS shorthand:
#
# * length 1: all four sides equal
# * length 2: vertical (top+bottom), horizontal (left+right)
# * length 4: top, right, bottom, left
#
# Each element may be numeric (interpreted as inches, back-compat)
# or character with a TeX unit suffix (in / cm / mm / pt / pc).
# Routes through `.parse_dim` so the unit semantics are shared
# with backend_latex's `\geometry{}` composer.
.margin_top_bottom_twips <- function(margins) {
  parsed <- lapply(seq_along(margins), function(i) {
    .parse_dim(margins[[i]], allow_percent = FALSE)
  })
  if (length(parsed) == 1L) {
    m <- .dim_to_twips(parsed[[1L]])
    return(c(top = m, bottom = m))
  }
  if (length(parsed) == 2L) {
    m <- .dim_to_twips(parsed[[1L]])
    return(c(top = m, bottom = m))
  }
  c(
    top = .dim_to_twips(parsed[[1L]]),
    bottom = .dim_to_twips(parsed[[3L]])
  )
}

# Resolve left/right margin twips from preset@margins. Mirror of
# `.margin_top_bottom_twips` for the horizontal pair, using the same
# CSS-shorthand length rule:
#
# * length 1: all four sides equal
# * length 2: vertical (top+bottom), horizontal (left+right)
# * length 4: top, right, bottom, left
#
# Used by `.content_box()` to size the body region's width.
.margin_left_right_twips <- function(margins) {
  parsed <- lapply(seq_along(margins), function(i) {
    .parse_dim(margins[[i]], allow_percent = FALSE)
  })
  if (length(parsed) == 1L) {
    m <- .dim_to_twips(parsed[[1L]])
    return(c(left = m, right = m))
  }
  if (length(parsed) == 2L) {
    m <- .dim_to_twips(parsed[[2L]])
    return(c(left = m, right = m))
  }
  c(
    left = .dim_to_twips(parsed[[4L]]),
    right = .dim_to_twips(parsed[[2L]])
  )
}

# Placement descriptor for a single content block (the empty-state
# message; a figure image in a later release) within a content box.
# Backend-neutral: each renderer translates `halign` / `valign` into its
# native mechanism (RTF `\ql/\qc/\qr` + `\clvertalt/c/b`, DOCX `<w:jc>` +
# `<w:vAlign>`, LaTeX `\raggedright/\centering/\raggedleft` + `\vfill`
# bracketing, HTML flex `justify-content` / `align-items`). Carries the
# box geometry so paged backends can size the host cell to the box height
# and centre vertically exactly. `box` is a `.content_box()` result.
.place_block <- function(halign, valign, box) {
  list(
    halign = halign,
    valign = valign,
    width_in = box$width_in,
    height_in = box$height_in,
    width_twips = box$width_twips,
    height_twips = box$height_twips
  )
}

# The preset a spec renders with: the one attached to it, else the factory
# defaults. `tabular()` and `figure()` attach the session preset when the
# spec is built, so nothing here reads session state and a later
# `set_preset()` cannot change a finished table.
.effective_preset <- function(spec) {
  if (is_preset_spec(spec@preset)) spec@preset else preset_spec()
}

# Height in pt that a rule takes. A double rule is two lines and the gap.
.rule_pt <- function(triple) {
  if (is.null(triple) || identical(triple$style, "none")) {
    return(0)
  }
  triple$width * if (identical(triple$style, "double")) 3 else 1
}

# Height in pt of the rule above each row of the body: the thickest border
# where it meets the row before it. None above the first row, whose rule is
# that of the header.
.row_rules_pt <- function(rows) {
  edge <- function(side) {
    vapply(
      rows,
      \(row) {
        max(
          0,
          vapply(
            row$cells,
            \(cell) .rule_pt(.effective_border(side, cell$node)),
            0
          )
        )
      },
      0
    )
  }
  n <- length(rows)
  c(0, pmax(edge("top")[-1L], edge("bottom")[-n]))[seq_len(n)]
}

# Distance in twips of a Word or RTF footer from the edge of the paper, so
# that the `rows` lines of the page footer stand in the bottom margin.
.footer_dist_twips <- function(preset, margin, rows) {
  max(min(360L, margin), margin - rows * .preset_row_twips(preset))
}
