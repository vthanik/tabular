# col_width.R — column-width auto-sizing helpers.
#
# Three @noRd internals used by `.resolve_spec_to_grid()` when
# `define_cols(width = "auto")` columns need resolving:
#
#   .available_content_width(preset) -> inches
#     The page's printable area inside the margins.
#
#   .compute_col_width(cells, header_text, preset) -> inches
#     Measure widest cell (header + body) via AFM Core 13 and
#     return inches at the preset's font_size, with cell padding
#     added. Auto-fit is "by word" for the HEADER (the column sizes to
#     its widest word, so a multi-word header wraps at spaces) and "by
#     line" for the BODY (the column never narrower than the widest body
#     line, so numeric cells never wrap). NBSP is non-breaking in both.
#
#   .distribute_widths(widths, available, ...) -> numeric inches
#     Combine pinned / auto / percent widths into a final vector.
#     In "content" mode auto widths keep their natural size and warn
#     on overflow (Word AutoFit-to-Contents); "window" fills, "fixed"
#     collapses auto cols to the minimum.
#
# Engine-side wiring lives in `R/as_grid.R::.resolve_spec_to_grid`.
# Pure helpers in this file — no S7 mutation, no I/O.

# ---------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------

# Paper inner dimensions in inches. Letter and A4 only; the
# preset enum (.paper_size_values) admits no others.
.paper_size_in <- list(
  letter = c(width = 8.5, height = 11),
  a4 = c(width = 8.27, height = 11.69)
)

# Minimum auto-resolved column width in inches. Below this, a
# column collapses to an unreadable sliver — clamp up so the
# layout stays sane even when a column has no content.
.min_auto_width_in <- 0.3

# ---------------------------------------------------------------------
# .available_content_width
# ---------------------------------------------------------------------

# Compute the printable area width in inches for a preset.
# Reads paper_size, orientation, margins. Returns numeric inches.
.available_content_width <- function(preset) {
  dims <- .paper_size_in[[preset@paper_size]]
  page_w <- if (identical(preset@orientation, "landscape")) {
    unname(dims[["height"]])
  } else {
    unname(dims[["width"]])
  }
  # Expand margins to (top, right, bottom, left) inches via the
  # CSS shorthand interpretation already used by other backends.
  m <- preset@margins
  parsed <- vapply(
    m,
    function(x) {
      p <- .parse_dim(x, allow_percent = FALSE)
      p$value * .tabular_unit_inches[[p$unit]]
    },
    numeric(1L)
  )
  margins_in <- switch(
    as.character(length(parsed)),
    "1" = c(parsed, parsed, parsed, parsed),
    "2" = c(parsed[[1L]], parsed[[2L]], parsed[[1L]], parsed[[2L]]),
    "4" = parsed
  )
  page_w - margins_in[[2L]] - margins_in[[4L]]
}

# Inches conversion factors mirroring `.tabular_unit_twips` in
# R/units.R. Inches are the canonical width unit for tabular's
# user-facing API; the existing twips table is for pagination
# math. Keep both in sync.
.tabular_unit_inches <- c(
  "in" = 1,
  "cm" = 1 / 2.54,
  "mm" = 1 / 25.4,
  "pt" = 1 / 72,
  "pc" = 12 / 72,
  # CSS px: 96 px = 1 in by spec. Matches gt's px-to-pt
  # conversion factor of 0.75 in `convert_to_pt()`.
  "px" = 1 / 96
)

# ---------------------------------------------------------------------
# .compute_col_width
# ---------------------------------------------------------------------

# Measure the widest cell (header + body) in a single column and
# return its rendered width in inches under the preset's font.
#
# Arguments:
#   cells     character vector. Body cell strings, already
#             formatted + decimal-padded (so prefix-padded values
#             contribute their actual rendered width). May
#             contain "\n" for multi-line cells; width is the
#             max line width.
#   header    character(1). Header label, post-flattening (no
#             markdown / HTML markup). Pass "" if column has no
#             header.
#   preset    `preset_spec` for font_family + font_size.
#   pad_h_pt  numeric(1). TOTAL horizontal cell padding in pt
#             (left + right), added to the measured text width. The
#             SSOT; defaults to `sum(.cell_padding_lr(preset))`.
#             Callers pass the resolved body override (see
#             `.resolve_col_widths`).
#   font, head_font  what `.node_fonts()` gives for the cells and the
#             header; the preset's font unless they set their own.
#   wrap_cells, wrap_header  measure the widest word, not the widest line.
#
# Returns numeric(1) inches. Floor at `.min_auto_width_in` so
# the column doesn't collapse.
.compute_col_width <- function(
  cells,
  header,
  preset,
  pad_h_pt = sum(.cell_padding_lr(preset)),
  font = .node_fonts(list(NULL), preset)[[1L]],
  head_font = .node_fonts(list(NULL), preset, bold = TRUE)[[1L]],
  wrap_cells = FALSE,
  wrap_header = TRUE
) {
  # Footnote sentinels in body cells measure as their bare marker
  # glyph(s), so the column reserves room for the rendered superscript.
  cells <- .fn_width_text(cells)

  body_em <- if (length(cells) == 0L) {
    0L
  } else {
    body_lines <- unlist(strsplit(cells, "\n", fixed = TRUE))
    body_lines <- body_lines[!is.na(body_lines)]
    if (wrap_cells) {
      body_lines <- unlist(strsplit(body_lines, "[ \t]+"))
    }
    if (length(body_lines) == 0L) {
      0L
    } else {
      max(.text_width_em(body_lines, font$afm))
    }
  }

  head_em <- if (!nzchar(header)) {
    0L
  } else {
    # Auto-fit "by word": a header wraps at breakable spaces, so its
    # width contribution is the widest non-breaking WRAP UNIT, not the
    # full line. Newlines are author hard breaks (split first). NBSP
    # (U+00A0) is never a break point, so engine_decimal padding and
    # "Mean (SD)" NBSP runs stay whole. The resolved width is still
    # max(widest body line, widest header unit, floor), so the body
    # never overflows; only the header wraps.
    head_lines <- unlist(strsplit(header, "\n", fixed = TRUE))
    head_lines <- head_lines[!is.na(head_lines)]
    head_units <- if (!wrap_header) {
      head_lines
    } else if (.preset_ws_preserve(preset)) {
      # Preserve: a hand-built leading / trailing indent and 2+-space
      # runs are non-breaking, so they belong to their wrap unit and
      # must be reserved. A single interior space still wraps.
      unlist(lapply(head_lines, .ws_wrap_segments))
    } else {
      # Collapse: the backend folds every space run, so the header
      # wraps at every ASCII space / tab; width is the widest word.
      head_words <- unlist(strsplit(head_lines, "[ \t]+"))
      head_words[nzchar(head_words)]
    }
    if (length(head_units) == 0L) {
      0L
    } else {
      max(.text_width_em(head_units, head_font$afm))
    }
  }

  text_pt <- max(body_em * font$pt, head_em * head_font$pt) / 1000
  # pt -> inches, with the total (left + right) cell padding.
  width_in <- (text_pt + pad_h_pt) / 72
  max(width_in, .min_auto_width_in)
}

# Resolve `preset@cell_padding` (CSS shorthand length 1 / 2 / 4) to a
# named c(top, right, bottom, left) in pt.
#   length 1 -> all sides
#   length 2 -> c(vertical, horizontal)
#   length 4 -> c(top, right, bottom, left)
.cell_padding_sides <- function(preset) {
  cp <- as.numeric(preset@cell_padding)
  v <- switch(
    as.character(length(cp)),
    "1" = c(cp, cp, cp, cp),
    "2" = c(cp[[1]], cp[[2]], cp[[1]], cp[[2]]),
    "4" = cp,
    c(cp[[1]], cp[[1]], cp[[1]], cp[[1]])
  )
  stats::setNames(v, c("top", "right", "bottom", "left"))
}

# Horizontal padding c(left, right) in pt from `preset@cell_padding`.
# The single source of truth for horizontal cell padding, read by
# measurement (summed) and every backend (per side).
.cell_padding_lr <- function(preset) {
  s <- .cell_padding_sides(preset)
  unname(c(s[["left"]], s[["right"]]))
}

# A style's own padding, c(top, right, bottom, left) in pt, NA where unset.
.node_padding <- function(node) {
  vapply(
    c(top = "top", right = "right", bottom = "bottom", left = "left"),
    \(s) as.numeric(S7::prop(node, paste0("padding_", s))),
    numeric(1L)
  )
}

# How much of the space below the text of a cell belongs to its last
# paragraph, in twips. Word draws a line only down to the bottom of its box,
# rounded to whole pixels, and not into the space of the cell: letters such
# as "g" lose their lowest pixels. 1 pt in the paragraph keeps them whole,
# and the cell gives it up, so the row stays as high (#101).
.text_tail <- function(style, preset = NULL) {
  if (.is_turned(style)) {
    return(0L)
  }
  pad <- if (is_style_node(style)) style@padding_bottom else NA_real_
  if (is.na(pad) && is_preset_spec(preset)) {
    pad <- .cell_padding_sides(preset)[["bottom"]]
  }
  if (is.na(pad)) 0L else min(20L, as.integer(round(pad * 20)))
}

# Table-wide horizontal padding c(left, right) in pt: what the style of
# the whole body sets, else the preset's `cell_padding` pair. Backends call
# this so the rendered margin matches the measured column width.
.resolve_cell_padding_lr <- function(cells_style, preset) {
  s <- .node_padding(.grid_default(cells_style))
  base <- .cell_padding_lr(preset)
  l <- if (is.na(s[["left"]])) base[[1L]] else s[["left"]]
  r <- if (is.na(s[["right"]])) base[[2L]] else s[["right"]]
  unname(c(l, r))
}

# ---------------------------------------------------------------------
# .ast_flatten_text — inline_ast -> plain text
# ---------------------------------------------------------------------

# The text of an `inline_ast` without its markup. Newlines become "\n" so
# the max-line splitter sees them.
.ast_flatten_text <- function(ast) {
  if (!is_inline_ast(ast)) {
    return("")
  }
  paste(.leaf_text(ast@runs), collapse = "")
}

# ---------------------------------------------------------------------
# .resolve_col_widths — engine entry point
# ---------------------------------------------------------------------

# Build the resolved cols map for a spec at engine time. Walks
# every visible data column, resolves each width to numeric
# inches (auto -> AFM-measured; percent -> share of available;
# dim string -> parsed; numeric -> pass-through), then distributes
# against the printable area via `.distribute_widths()`.
#
# Returns a name-keyed list of col_spec entries covering every
# data column. Hidden columns retain their input width verbatim
# (their resolved width is not consumed by backends).
#
# Args:
#   spec        the `tabular_spec` (post-engine_format).
#   cells_text  decimal-aligned cells matrix (post-engine_decimal).
#               Column names = data column names; used to drive
#               measurement.
#   col_labels_ast  named list of `inline_ast` per data column;
#                   header text is the AST flattened.
#   chrome      header, title and note styles; a header cell's own margin
#               counts towards its column.
#   cells_ast   the runs of the cells, for the images in them.
#   headers     spanner rows from `engine_headers()`; the columns under a
#               spanner share what its longest word needs beyond them.
#   panels      the column names on each page across; NULL for one page.
.resolve_col_widths <- function(
  spec,
  cells_text,
  col_labels_ast,
  cols_override = NULL,
  cells_style = NULL,
  chrome = NULL,
  headers = NULL,
  cells_ast = NULL,
  panels = NULL
) {
  col_names <- names(spec@data)
  full_cols <- if (!is.null(cols_override)) {
    cols_override
  } else {
    .cols_by_name(spec@cols, col_names)
  }
  if (length(full_cols) == 0L) {
    return(full_cols)
  }
  preset <- .effective_preset(spec)
  available <- .available_content_width(preset)

  visible <- vapply(
    full_cols,
    function(cs) isTRUE(cs@visible),
    logical(1L)
  )
  vis_names <- col_names[visible]
  if (length(vis_names) == 0L) {
    return(full_cols)
  }

  measure <- function(wrap_cells, wrap_header) {
    .measure_cols(
      full_cols,
      vis_names,
      cells_text,
      col_labels_ast,
      preset,
      available,
      cells_style,
      chrome,
      headers,
      cells_ast,
      wrap_cells,
      wrap_header
    )
  }
  # A finished table is laid out as in a browser: one line for each text while
  # the page has room, else narrower, down to the longest word.
  finished <- .is_imported(spec)
  widths <- measure(FALSE, !finished)
  least <- if (finished) measure(TRUE, TRUE)
  warned <- FALSE
  resolved <- withCallingHandlers(
    lapply(unique(panels %||% list(vis_names)), \(on) {
      on <- intersect(on, vis_names)
      wanted <- if (finished) {
        .fit_pins(widths[on], least[on], available)
      } else {
        widths[on]
      }
      .distribute_widths(wanted, available, preset@width_mode, least[on])
    }),
    tabular_warning_layout = \(w) {
      if (warned) {
        invokeRestart("muffleWarning")
      }
      warned <<- TRUE
    }
  )
  # A column repeated on several pages has one width.
  resolved <- unlist(resolved)
  resolved <- vapply(vis_names, \(nm) min(resolved[names(resolved) == nm]), 0)

  for (nm in vis_names) {
    full_cols[[nm]] <- S7::set_props(
      full_cols[[nm]],
      width = unname(resolved[[nm]])
    )
  }
  full_cols
}

# A column exactly as wide as its longest text wraps in Word: Courier New
# letters are 600.098 units wide, not the 600 of the font table. So a measured
# column gets up to 1 pt more, only from room that is free.
.wrap_room <- function(widths, available) {
  min(1 / 72, max(0, available - sum(widths)) / length(widths))
}

# The set widths of a finished table on paper. A column grows to its longest
# word, which cannot be cut, and the columns with room to spare give way when
# the page is full: paper does not scroll.
.fit_pins <- function(widths, least, available) {
  kind <- vapply(widths, \(w) w$kind, "")
  value <- vapply(widths, \(w) w$value, 0)
  low <- vapply(least, \(w) w$value, 0)
  low[kind == "auto"] <- pmin(low, value)[kind == "auto"]
  low[kind == "pct"] <- value[kind == "pct"] / 100 * available
  low[kind == "pin"] <- low[kind == "pin"] + .wrap_room(low, available)
  if (sum(low) > available + 1e-6) {
    cli::cli_warn(
      c(
        "The table is wider than the page, even with its text wrapped.",
        "i" = "It needs {round(sum(low), 2)} in; available {round(available, 2)} in.",
        "i" = "Turn the page, or split the columns over pages with {.fn paginate} and {.arg panels}."
      ),
      class = "tabular_warning_layout"
    )
  }
  pin <- kind == "pin"
  wide <- pmax(value, low)[pin]
  spare <- wide - low[pin]
  over <- sum(wide) - (available - sum(low[!pin]))
  if (over > 0 && sum(spare) > 0) {
    wide <- wide - spare * min(1, over / sum(spare))
  }
  widths[pin] <- lapply(unname(wide), \(w) list(kind = "pin", value = w))
  widths
}

# How wide each visible column wants to be, as the records that
# `.distribute_widths()` takes.
.measure_cols <- function(
  full_cols,
  vis_names,
  cells_text,
  col_labels_ast,
  preset,
  available,
  cells_style,
  chrome,
  headers,
  cells_ast,
  wrap_cells,
  wrap_header
) {
  # Horizontal cell-padding SSOT: a resolved per-side body padding
  # override (from preset(padding=list(body=)) / style(part = "body"))
  # drives measurement so auto widths track the rendered cell margin;
  # else the preset default. This is the SAME pair
  # `.resolve_cell_padding_lr()` returns to the backends at render time.
  base_pad <- if (is.null(cells_style)) {
    .cell_padding_lr(preset)
  } else {
    .resolve_cell_padding_lr(cells_style, preset)
  }
  pad_h <- sum(base_pad)

  widths <- vector("list", length(vis_names))
  names(widths) <- vis_names
  # Cells that look alike are measured together, each look in its own font
  # and with its own margin.
  styled <- .is_style_grid(cells_style)
  nodes <- if (styled) attr(cells_style, "nodes") else list(.blank_style())
  fonts <- .node_fonts(nodes, preset)
  pads <- vapply(
    nodes,
    function(node) {
      own <- .node_padding(node)[c("left", "right")]
      sum(ifelse(is.na(own), base_pad, own))
    },
    numeric(1L)
  )
  look <- paste(
    vapply(fonts, \(f) paste(f$afm, f$pt), character(1L)),
    pmax(pads, pad_h)
  )
  look <- paste(
    look,
    vapply(nodes, .is_turned, NA),
    vapply(nodes, \(n) n@wrap, NA)
  )
  # A turned cell is as wide as its lines are high.
  turned_width <- function(text, font, pad) {
    lines <- lengths(strsplit(text, "\n", fixed = TRUE))
    high <- max(1L, lines) *
      font$pt *
      .line_ratio(.effective_font_family(preset))
    max((high + pad) / 72, .min_auto_width_in)
  }
  # Text over several columns asks nothing of one column.
  if (styled) {
    cells_text[.over_columns(cells_style, full_cols)] <- ""
  }
  # An image stands beside the text on its own line of the cell.
  images <- if (is.null(cells_ast)) 0 else .image_width(cells_ast)
  with_image <- which(matrix(images > 0, nrow(cells_text), ncol(cells_text)))
  image_col <- colnames(cells_text)[
    (with_image - 1L) %/% nrow(cells_text) + 1L
  ]
  image_need <- function(nm) {
    vapply(
      with_image[image_col == nm],
      function(k) {
        id <- if (styled) unclass(cells_style)[[k]] else 1L
        pad <- max(pads[[id]], pad_h)
        text <- .fn_width_text(cells_text[[k]])
        lines <- strsplit(text, "\n", fixed = TRUE)[[1L]]
        words <- .text_width_em(lines, fonts[[id]]$afm)
        own <- .image_line_widths(cells_ast[[k]])
        length(words) <- length(own) <- max(length(words), length(own))
        words[is.na(words)] <- 0
        own[is.na(own)] <- 0
        max(own + words / 1000 * fonts[[id]]$pt / 72) + pad / 72
      },
      0
    )
  }
  # Finished header cells over several columns ask for width together.
  labels <- .label_runs(col_labels_ast, vis_names, chrome)
  joined <- unlist(lapply(labels, function(run) {
    if (run$length > 1L) {
      vis_names[match(run$col, vis_names) + seq_len(run$length) - 1L]
    }
  }))
  auto_width <- function(nm) {
    label <- if (nm %in% joined) .parse_plain("") else col_labels_ast[[nm]]
    head <- .header_node(chrome, nm)
    head_pad <- .node_padding(head)[c("left", "right")]
    width <- .compute_col_width(
      character(0L),
      .ast_flatten_text(label),
      preset,
      max(pad_h, sum(ifelse(is.na(head_pad), base_pad, head_pad))),
      head_font = .node_fonts(list(head), preset, bold = TRUE)[[1L]],
      wrap_header = wrap_header && !isFALSE(head@wrap)
    )
    if (.is_turned(head)) {
      width <- turned_width(
        .ast_flatten_text(label),
        .node_fonts(list(head), preset, bold = TRUE)[[1L]],
        max(pad_h, sum(ifelse(is.na(head_pad), base_pad, head_pad)))
      )
    }
    if (!nm %in% colnames(cells_text)) {
      return(width)
    }
    ids <- if (styled) {
      unclass(cells_style)[, nm]
    } else {
      rep(1L, nrow(cells_text))
    }
    for (one in unique(look[ids])) {
      k <- match(one, look)
      if (.is_turned(nodes[[k]])) {
        text <- cells_text[look[ids] == one, nm]
        width <- max(
          width,
          turned_width(text, fonts[[k]], max(pads[[k]], pad_h))
        )
        next
      }
      width <- max(
        width,
        .compute_col_width(
          cells_text[look[ids] == one, nm],
          "",
          preset,
          max(pads[[k]], pad_h),
          font = fonts[[k]],
          wrap_cells = wrap_cells && !isFALSE(nodes[[k]]@wrap)
        )
      )
    }
    max(width, image_need(nm))
  }
  for (nm in vis_names) {
    # With the text wrapped, the question is what the column needs at least.
    set <- if (wrap_cells) "auto" else full_cols[[nm]]@width
    widths[[nm]] <- .classify_width(set, auto_width(nm))
  }

  spanners <- lapply(
    rev(seq_along(unique(headers$depth))),
    \(k) .header_runs(headers, k, vis_names, chrome)
  )
  if (length(joined) > 0L) {
    spanners <- c(list(labels), spanners)
  }
  for (runs in spanners) {
    end <- 0L
    for (run in runs) {
      under <- vis_names[end + seq_len(run$length)]
      end <- end + run$length
      auto <- under[vapply(widths[under], \(w) w$kind == "auto", logical(1L))]
      text <- run$value %||% .ast_flatten_text(run$ast)
      if (is.na(text) || run$down == 0L || length(auto) == 0L) {
        next
      }
      pad <- .node_padding(run$node)[c("left", "right")]
      need <- .compute_col_width(
        character(0L),
        .fn_width_text(text),
        preset,
        max(pad_h, sum(ifelse(is.na(pad), base_pad, pad))),
        head_font = .node_fonts(list(run$node), preset, bold = TRUE)[[1L]],
        wrap_header = wrap_header
      )
      have <- vapply(
        widths[under],
        \(w) if (w$kind == "pct") w$value / 100 * available else w$value,
        numeric(1L)
      )
      more <- max(0, need - sum(have)) / length(auto)
      for (nm in auto) {
        widths[[nm]]$value <- widths[[nm]]$value + more
      }
    }
  }

  widths
}

# Look-up of the padding a single cell sets for itself: `f(i, col_name)`
# gives c(top, right, bottom, left) in pt, NA on a side that follows the
# table. A side equal to the table-wide value counts as following it.
.own_padding <- function(cells_style, preset) {
  none <- .node_padding(.blank_style())
  if (!.is_style_grid(cells_style) || !is_preset_spec(preset)) {
    return(function(i, col_name) none)
  }
  table <- .node_padding(.grid_default(cells_style))
  table[c("left", "right")] <- .resolve_cell_padding_lr(cells_style, preset)
  own <- lapply(attr(cells_style, "nodes"), function(node) {
    sides <- .node_padding(node)
    sides[!is.na(table) & sides == table] <- NA
    sides
  })
  ids <- unclass(cells_style)
  function(i, col_name) {
    if (col_name %in% colnames(ids)) own[[ids[[i, col_name]]]] else none
  }
}

# Look-up of the font a cell is set in: `f(i, col_name)` gives
# list(afm = , pt = , pad = ), `pad` being the width of U+00A0 in pt.
.own_font <- function(cells_style, preset) {
  if (!is_preset_spec(preset)) {
    return(function(i, col_name) {
      list(afm = NULL, pt = NA_real_, pad = NA_real_)
    })
  }
  styled <- .is_style_grid(cells_style)
  nodes <- if (styled) attr(cells_style, "nodes") else list(NULL)
  fonts <- lapply(.node_fonts(c(list(NULL), nodes), preset), function(f) {
    c(f, pad = .text_width_em(.nbsp, f$afm) / 1000 * f$pt)
  })
  ids <- if (styled) unclass(cells_style)
  function(i, col_name) {
    k <- if (col_name %in% colnames(ids)) ids[[i, col_name]] + 1L else 1L
    fonts[[k]]
  }
}

# Classify a raw col_spec@width value into the (kind, value) record
# `.distribute_widths()` consumes. `auto` is the width in inches that fits
# the column's text; it is only worked out when `w` asks for it.
.classify_width <- function(w, auto) {
  if (.is_auto_width(w)) {
    list(kind = "auto", value = auto)
  } else if (is.numeric(w)) {
    list(kind = "pin", value = as.numeric(w))
  } else {
    parsed <- .parse_dim(w, allow_percent = TRUE)
    if (identical(parsed$unit, "%")) {
      list(kind = "pct", value = parsed$value)
    } else {
      list(
        kind = "pin",
        value = parsed$value * .tabular_unit_inches[[parsed$unit]]
      )
    }
  }
}

# ---------------------------------------------------------------------
# .distribute_widths
# ---------------------------------------------------------------------

# Resolve a list of mixed-kind column widths against an available
# content width. Returns a named numeric vector of inches.
#
# Input `widths` is a named list. Each entry is a length-2 list:
#
#   list(kind = "pin",  value = <numeric inches>)
#   list(kind = "auto", value = <numeric inches, pre-computed by
#                                 .compute_col_width>)
#   list(kind = "pct",  value = <numeric percent 0-100>)
#
# Rules:
#   - Pinned and resolved-percent widths take priority.
#   - remaining = available - sum(pinned) - sum(resolved_percent).
#   - If remaining <= 0: pinned overflow. Warn (class
#     "tabular_warning_layout") and return widths as-is (auto values
#     unchanged, percent values resolved).
#   - "content" mode: keep auto widths, plus up to 1 pt each of free room
#     (Word AutoFit-to-Contents). Don't expand to fill; don't shrink on
#     overflow.
#     Warn (class "tabular_warning_layout") when the natural total
#     exceeds the page so the user can pin widths or switch mode.
#   - With `least`, the records of the narrowest widths (a finished table):
#     what does not fit shrinks towards those, as CSS lays out a table.
.distribute_widths <- function(
  widths,
  available,
  mode = "content",
  least = NULL
) {
  if (length(widths) == 0L) {
    return(numeric(0L))
  }
  kinds <- vapply(widths, function(w) w$kind, character(1L))
  values <- vapply(widths, function(w) as.numeric(w$value), numeric(1L))
  names(values) <- names(widths)

  is_pin <- kinds == "pin"
  is_auto <- kinds == "auto"
  is_pct <- kinds == "pct"

  resolved <- values
  resolved[is_pct] <- values[is_pct] / 100 * available

  reserved <- sum(resolved[is_pin]) + sum(resolved[is_pct])
  remaining <- available - reserved

  if (!any(is_auto)) {
    return(resolved)
  }

  if (!is.null(least) && sum(values[is_auto]) > remaining) {
    low <- vapply(least[is_auto], \(w) as.numeric(w$value), 0)
    low <- pmin(low, values[is_auto])
    low <- low + .wrap_room(low, remaining)
    spare <- pmax(values[is_auto] - low, 0)
    share <- max(0, remaining - sum(low)) / sum(spare)
    resolved[is_auto] <- low + spare * if (is.finite(share)) share else 0
    return(resolved)
  }

  if (remaining <= 0) {
    cli::cli_warn(
      c(
        # "Reserved" covers both pin and percent columns, either of which
        # can be the cause; "Pinned" alone was misleading for a pct overflow.
        "Reserved column widths exceed the available content width.",
        "i" = "Reserved: {round(reserved, 2)} in; available: {round(available, 2)} in.",
        "i" = "Auto-sized columns left at their natural width; layout may overflow."
      ),
      class = "tabular_warning_layout"
    )
    return(resolved)
  }

  # Table-level width_mode dispatch. "content" (default) keeps the
  # natural-fit shrink behavior; "window" scales auto cols proportionally
  # to their natural width to fill the residual (Word's Auto-fit Window);
  # "fixed" collapses auto cols to the minimum sliver so only pinned +
  # percent drive the layout (Word's Fixed Column Width).
  if (identical(mode, "fixed")) {
    resolved[is_auto] <- .min_auto_width_in
    return(resolved)
  }
  if (identical(mode, "window")) {
    # Scale each auto column by its natural width so the group fills the
    # residual page width while preserving content proportions (Word
    # AutoFit Window). sum(values[is_auto]) is always > 0 here: every
    # auto width is floored at .min_auto_width_in in measurement, and the
    # remaining <= 0 overflow case already returned above.
    resolved[is_auto] <- values[is_auto] * (remaining / sum(values[is_auto]))
    return(resolved)
  }

  # mode == "content" (default): Word AutoFit-to-Contents. Each auto
  # column keeps its natural measured width, never silently shrunk. If
  # the natural total overflows, warn and overflow rather than
  # cramming text into too-narrow columns.
  sum_auto <- sum(values[is_auto])
  if (sum_auto > remaining) {
    cli::cli_warn(
      c(
        "Auto-sized columns exceed the available content width.",
        "i" = "Natural width {round(reserved + sum_auto, 2)} in; available {round(available, 2)} in.",
        "i" = "Columns kept at natural width; the table will overflow. Set {.code define_cols(width = ...)} or {.code preset(width_mode = \"fixed\")} to constrain it."
      ),
      class = "tabular_warning_layout"
    )
  }
  resolved[is_auto] <- resolved[is_auto] +
    .wrap_room(values[is_auto], remaining)
  resolved
}
