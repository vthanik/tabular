# align.R — alignment cascade resolver.
#
# Cascade for horizontal + vertical alignment on every part (body cells,
# header cells, subgroup banner, title lines, footnote lines), lowest to
# highest precedence:
#
#   1. Built-in default for the part.
#   2. `chrome_style$surfaces[<surface>]@halign / @valign`: what
#      `preset(alignment = list(...))` and `style(part = , align = )`
#      set, via `engine_chrome_borders()`. For the body it stamps
#      `cells_style[r,c]@halign` directly.
#   3. `col_spec@align` (per column, body + header cells only).
#   4. `style_node@halign` / `@valign` (per cell, body only).
#
# `col_spec@align == "decimal"` is special: the engine_decimal phase
# has already NBSP-padded every cell to a uniform column width, so the
# decimal block centres in the column (its visual centroid sits on the
# shared decimal anchor). We therefore project "decimal" to "center"
# inside the cascade, matching the centred decimal header.

# ---------------------------------------------------------------------
# `preset(alignment = list(...))` knob shape validator (called from
# .validate_lowered_knobs() at preset() / set_preset() call time)
# ---------------------------------------------------------------------

# Returns NULL when the list is well-formed; otherwise a message
# string suitable for the S7 validator. Caller prepends "@alignment ".
.preset_alignment_shape_error <- function(al) {
  if (length(al) == 0L) {
    return(NULL)
  }
  if (!is.list(al)) {
    return(paste0("must be a named list; got ", class(al)[[1]]))
  }
  nms <- names(al)
  if (is.null(nms) || any(!nzchar(nms)) || anyNA(nms)) {
    return("entries must all be named")
  }
  keys <- c(
    paste0(.parts_with("align"), "_align"),
    paste0(.parts_with("valign"), "_valign")
  )
  unknown <- setdiff(nms, keys)
  if (length(unknown) > 0L) {
    return(paste0(
      "contains unknown key(s): ",
      paste(.sh_quote(unknown), collapse = ", "),
      "; recognised: ",
      paste(.sh_quote(keys), collapse = ", ")
    ))
  }
  for (k in nms) {
    v <- al[[k]]
    if (is.null(v)) {
      next
    }
    allowed <- if (endsWith(k, "_valign")) {
      .valign_values
    } else {
      .align_anchor_values
    }
    if (!is.character(v)) {
      return(paste0(
        "key ",
        .sh_quote(k),
        " must be a character scalar; got ",
        class(v)[[1]]
      ))
    }
    if (anyNA(v)) {
      return(paste0("key ", .sh_quote(k), " must not contain NA"))
    }
    if (length(v) != 1L) {
      return(paste0(
        "key ",
        .sh_quote(k),
        " must be one value; use style(part = , rows = , align = ) for one line"
      ))
    }
    if (!(v %in% allowed)) {
      return(paste0(
        "key ",
        .sh_quote(k),
        " value must be one of ",
        paste(.sh_quote(allowed), collapse = ", "),
        "; got ",
        .sh_quote(v)
      ))
    }
  }
  NULL
}

# ---------------------------------------------------------------------
# Cell-level effective alignment (body cells)
# ---------------------------------------------------------------------

# Effective horizontal alignment for one body cell. Walks:
#
#   style_node@halign  >  col_spec@align (decimal -> center)
#                       >  NA (backend default takes over)
#
# Body alignment from `preset(alignment = list(body_align = ...))`
# stamps `cells_style[r,c]@halign` via the lowered body
# layer, so the top of the cascade reads it.
.effective_body_halign <- function(cell_style, col_spec) {
  if (
    is_style_node(cell_style) &&
      length(cell_style@halign) == 1L &&
      !is.na(cell_style@halign)
  ) {
    return(cell_style@halign)
  }
  if (
    is_col_spec(col_spec) &&
      length(col_spec@align) == 1L &&
      !is.na(col_spec@align)
  ) {
    if (col_spec@align == "decimal") {
      # engine_decimal pads every decimal cell to a uniform column width
      # with NBSP, so the block centres under the (centred) decimal header
      # rather than hugging the right edge. Single source of truth for the
      # body-cell halign across DOCX / HTML / RTF; LaTeX mirrors it via the
      # colspec letter and Markdown via the alignment row.
      return("center")
    }
    return(col_spec@align)
  }
  NA_character_
}

# Effective vertical alignment for one body cell. Walks:
#
#   style_node@valign  >  NA (backend default)
#
# Body valign from `preset(alignment = list(body_valign = ...))`
# stamps `cells_style[r,c]@valign` via the lowered body
# layer, so the top of the cascade reads it.
.effective_body_valign <- function(cell_style) {
  if (
    is_style_node(cell_style) &&
      length(cell_style@valign) == 1L &&
      !is.na(cell_style@valign)
  ) {
    return(cell_style@valign)
  }
  NA_character_
}

# ---------------------------------------------------------------------
# Header-cell effective alignment
# ---------------------------------------------------------------------

# Header cells follow a two-layer cascade: per-column override on the
# col_spec, then the preset header default. The body-level fallback
# of "left" does not apply — header cells default to centre via the
# baked header default.
.effective_header_halign <- function(col_spec) {
  if (
    is_col_spec(col_spec) &&
      length(col_spec@align) == 1L &&
      !is.na(col_spec@align)
  ) {
    if (col_spec@align == "decimal") {
      return("center")
    }
    return(col_spec@align)
  }
  NA_character_
}
