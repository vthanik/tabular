# chrome_style.R — parallel sidecar for non-body styling decisions.
#
# `cells_style` is shaped `(nrow(data), ncol(data))` and holds one
# `style_node` per body cell. That contract is load-bearing for the
# slice helpers (`.slice_list_matrix()` in as_grid.R) and every backend's
# body-cell loop. Chrome surfaces — the page-head band, the column-
# header block, the subgroup banner, the footnote block, the page-foot
# band — live OUTSIDE that matrix, so they need their own sidecar so
# `engine_borders()` and (in Phase 2) `engine_style()`'s `surface`
# predicates can stamp them without warping the body matrix.
#
# Phase 1 scope — chrome_style$borders.
#
#   The borders sub-list holds one (style, width, color) triple per
#   chrome region. Backends read this when emitting the chrome rules
#   that used to be hardcoded `\hline` / `\trowd \brdrb` / `<hr>`
#   directives. `NULL` means "use the backend's built-in default rule";
#   any other value (including the explicit-clear sentinel produced by
#   `borders = list(<region> = "none")`) overrides the default.
#
# Phase 2 scope — chrome_style$surfaces (live).
#
#   Per-surface `style_node` carrying the seven text properties
#   (font_family, font_size, bold, italic, underline, color, background)
#   plus alignment and blank-line spacing (blank_above / blank_below).
#   Populated by `engine_chrome_borders()` from layers attached via
#   `style(at = cells_*())` and `set_preset(style = template)`.
#   Every backend layers this on top of its built-in defaults when
#   rendering header / subgroup / footer / title / page-band cells.
#
# Region vocabulary (every key is a chrome surface; body regions stay
# on `cells_style`):
#
#   pagehead_bottom   bottom edge of the page-head band
#   header_top        top of the column-header block
#   header_bottom     bottom of the column-header block
#   header_between    between rows of a multi-band column-header
#   subgroup_top      above the subgroup banner row
#   subgroup_bottom   below the subgroup banner row (legacy
#                     `subgroup` alias resolves here)
#   footer_top        above the footnote block
#   footer_bottom     below the footnote block
#   pagefoot_top      top edge of the page-foot band

# Recognised chrome surfaces. Used by `chrome_style()` to seed the
# borders sub-list with the canonical key set, and by
# `engine_chrome_borders()` to know what region names the lowered
# `cells_<chrome surface>()` layers map onto.
.chrome_border_regions <- c(
  "pagehead_bottom",
  "title_top",
  "title_bottom",
  "header_top",
  "header_bottom",
  "header_between",
  "subgroup_top",
  "subgroup_bottom",
  "footer_top",
  "footer_bottom",
  "pagefoot_top"
)

# Recognised chrome surfaces for the Phase 2 text-prop cascade.
# Populated by the cascade routing in engine_chrome_borders() from
# cells_*() layers attached via style().
.chrome_surface_keys <- c(
  "pagehead",
  "title",
  "header",
  "subgroup",
  "footer",
  "pagefoot"
)

# Mapping from a `cells_*()` location surface to the chrome_style
# surface key it writes text properties onto. Used by
# engine_chrome_borders() when walking the four-tier cascade.
.location_to_chrome_surface <- c(
  pagehead = "pagehead",
  title = "title",
  headers = "header",
  subgroup_labels = "subgroup",
  footnotes = "footer",
  pagefoot = "pagefoot"
)

# The cells_*() LOCATION surfaces a figure can be styled at. A figure
# carries the canonical submission chrome (titles, footnotes, page
# header / footer) but has no body, column-header band, or subgroup
# banner, so style() / preset() cosmetic knobs targeting those reject.
# Used by `style()` (figure branch) and `.check_figure_preset_knobs()`.
.figure_style_surfaces <- c("title", "footnotes", "pagehead", "pagefoot")

# Build an empty chrome_style. Each border slot defaults to NULL
# (= backend uses its built-in default rule); each surface slot
# defaults to a no-op style_node (= no theme-side text-prop override).
#
# Returned shape:
#
#   list(
#     borders  = list(pagehead_bottom = NULL, header_top = NULL, ...),
#     surfaces = list(pagehead = style_node(), header = style_node(), ...)
#   )
#
# Treated as a plain list rather than an S7 class so it slots into
# `tabular_grid@metadata` (already a list) without a new class
# property. Backends and the resolve engine introspect by key.
chrome_style <- function() {
  borders <- vector("list", length(.chrome_border_regions))
  names(borders) <- .chrome_border_regions
  # Flat surfaces carry a single text-prop node. The page bands
  # (pagehead / pagefoot) are SLOT-KEYED (left / center / right) so
  # `style(.at = cells_pagehead(slot = "center"))` targets one slot;
  # `slot = NULL` broadcasts to all three. `.chrome_surface_at_slot()`
  # reads them; `.chrome_surface_at()` returns the merged (broadcast)
  # view for legacy callers.
  slot_nodes <- function() {
    s <- lapply(.location_band_slots, function(x) style_node())
    names(s) <- .location_band_slots
    s
  }
  surfaces <- lapply(.chrome_surface_keys, function(k) {
    if (k %in% c("pagehead", "pagefoot")) slot_nodes() else style_node()
  })
  names(surfaces) <- .chrome_surface_keys
  list(
    borders = borders,
    surfaces = surfaces
  )
}

# Look up the resolved border triple for a chrome region. Returns
# NULL when the region has no override (caller uses backend default)
# or when `cs` is NULL / missing the region key.
#
# Used by backends that consume chrome_style in place of the older
# hardcoded chrome-rule emission paths.
.chrome_border_at <- function(cs, region) {
  if (!is.list(cs) || !is.list(cs$borders)) {
    return(NULL)
  }
  cs$borders[[region]]
}

# Look up the resolved style_node for a chrome surface. Returns a
# default (no-op) style_node when `cs` is NULL or the key is missing.
# For a slot-keyed page-band surface (pagehead / pagefoot) returns the
# merge of all three slots as the uniform / broadcast view, so legacy
# callers that don't distinguish slots still get a node; per-slot
# consumers use `.chrome_surface_at_slot()`.
.chrome_surface_at <- function(cs, surface) {
  if (!is.list(cs) || !is.list(cs$surfaces)) {
    return(style_node())
  }
  node <- cs$surfaces[[surface]]
  if (is_style_node(node)) {
    return(node)
  }
  if (is.list(node)) {
    return(.chrome_surface_at_slot(cs, surface, slot = NULL))
  }
  style_node()
}

# Look up the text-prop node for one slot of a slot-keyed page-band
# surface (pagehead / pagefoot). `slot = NULL` returns the merge of all
# three slots (the broadcast view). For a flat surface returns its
# single node regardless of `slot`. Returns a no-op style_node when `cs`
# is NULL or the key / slot is missing.
.chrome_surface_at_slot <- function(cs, surface, slot = NULL) {
  if (!is.list(cs) || !is.list(cs$surfaces)) {
    return(style_node())
  }
  data <- cs$surfaces[[surface]]
  if (is_style_node(data)) {
    return(data)
  }
  if (!is.list(data)) {
    return(style_node())
  }
  if (is.null(slot)) {
    merged <- style_node()
    for (s in .location_band_slots) {
      n <- data[[s]]
      if (is_style_node(n)) {
        merged <- .merge_style_node(merged, n)
      }
    }
    return(merged)
  }
  n <- data[[slot]]
  if (is_style_node(n)) n else style_node()
}

# ---------------------------------------------------------------------
# Header cells
# ---------------------------------------------------------------------
#
# `cs$header` is one style grid for the whole column header: a row for
# each band, top first, then the column labels, and a column for each data
# column. Layers without a filter also land on `cs$surfaces$header` and
# `cs$borders`, which hold what applies to the header as a whole.

.header_is_filtered <- function(loc) {
  !is.null(loc$j) || !is.null(loc$level) || !is.null(loc$labels)
}

# A layer reaches a band only when it selects every visible column the
# band covers, so half a spanner is never painted.
.header_style_grid <- function(spec, layers, col_rule = NULL) {
  col_names <- names(spec@data)
  headers <- engine_headers(spec)
  depths <- sort(unique(headers$depth))
  n_rows <- length(depths) + 1L
  grid <- .style_grid(n_rows, length(col_names), col_names)
  shown <- col_names[.visible_col_indices(spec, col_names)]
  # The rules between columns run up through the header. They stop at a
  # spanner, which has one rule on its left; the layers below win.
  if (!is.null(col_rule)) {
    for (r in seq_len(n_rows)) {
      cols <- shown[-1L]
      if (r < n_rows) {
        band <- .band_labels_for_depth(headers, depths[[r]], shown)
        run <- rle(paste(is.na(band), band))$lengths
        cols <- shown[-seq_len(run[[1L]])]
      }
      grid <- .stamp_body_cols_force(
        grid,
        c(NA, match(cols, col_names)),
        col_rule,
        rows = r
      )
    }
  }
  # Label columns whose alignment a filtered layer sets; those win over
  # `col_spec(align = )`, the header as a whole does not.
  aligned <- list(halign = character(), valign = character())

  for (layer in layers) {
    loc <- layer@location
    if (!identical(loc$surface, "headers") || !is.null(loc$chrome_region)) {
      next
    }
    filtered <- .header_is_filtered(loc)
    # Borders of the header as a whole are drawn as its outer rules.
    node <- if (filtered) layer@style else .without_borders(layer@style)
    for (r in .header_layer_rows(loc, n_rows)) {
      cols <- if (r == n_rows) {
        .header_label_cols(loc, spec, col_names)
      } else {
        .header_band_cols(
          loc,
          headers[headers$depth == depths[[r]], , drop = FALSE],
          col_names,
          shown
        )
      }
      grid <- .restyle(grid, r, match(cols, col_names), function(old) {
        .merge_style_node(old, node)
      })
      if (filtered && r == n_rows) {
        for (side in names(aligned)) {
          if (!is.na(S7::prop(node, side))) {
            aligned[[side]] <- union(aligned[[side]], cols)
          }
        }
      }
    }
  }
  attr(grid, "aligned") <- aligned
  grid
}

.without_borders <- function(node) {
  borders <- grep("^border_", .style_node_fields, value = TRUE)
  empty <- S7::props(style_node(), borders)
  do.call(S7::set_props, c(list(node), empty))
}

# `level` counts from the top; -1 is the column labels.
.header_layer_rows <- function(loc, n_rows) {
  if (is.null(loc$level)) {
    return(seq_len(n_rows))
  }
  row <- if (loc$level < 0L) n_rows + 1L + loc$level else loc$level
  intersect(row, seq_len(n_rows))
}

.header_label_cols <- function(loc, spec, col_names) {
  cols <- col_names[.resolve_layer_cols(loc, col_names, rlang::caller_env())]
  if (is.null(loc$labels)) {
    return(cols)
  }
  label <- vapply(
    cols,
    function(nm) {
      cs <- spec@cols[[nm]]
      if (is_col_spec(cs) && length(cs@label) == 1L && !is.na(cs@label)) {
        as.character(cs@label)
      } else {
        nm
      }
    },
    character(1L)
  )
  cols[label %in% loc$labels | cols %in% loc$labels]
}

.header_band_cols <- function(loc, bands, col_names, shown) {
  picked <- col_names[.resolve_layer_cols(
    loc,
    col_names,
    rlang::caller_env()
  )]
  spans <- lapply(bands$span_cols, intersect, y = shown)
  hit <- vapply(
    seq_along(spans),
    function(k) {
      all(spans[[k]] %in% picked) &&
        (is.null(loc$labels) || bands$label[[k]] %in% loc$labels)
    },
    logical(1L)
  )
  blank <- if (is.null(loc$labels)) setdiff(picked, unlist(spans))
  c(unlist(spans[hit]), blank)
}

# Style of one header cell; `row = NULL` is the column-label row. A `cs`
# without a header grid (built by hand) has one style for every cell.
.header_node <- function(cs, col_name, row = NULL) {
  grid <- if (is.list(cs)) cs$header
  if (is.null(grid) || !(col_name %in% colnames(grid))) {
    return(.chrome_surface_at(cs, "header"))
  }
  grid[[row %||% nrow(grid), col_name]]
}

# One band row as runs of equal label and equal style, left to right.
# `value` is NA over columns without a band.
.header_runs <- function(headers, row, col_names_vis, cs) {
  depth <- sort(unique(headers$depth))[[row]]
  labels <- .band_labels_for_depth(headers, depth, col_names_vis)
  look <- rep(1L, length(col_names_vis))
  if (is.list(cs) && !is.null(cs$header)) {
    look <- unclass(cs$header)[row, col_names_vis]
  }
  runs <- rle(paste(is.na(labels), labels, look))
  Map(
    function(end, n) {
      list(
        value = labels[[end]],
        length = n,
        node = .header_node(cs, col_names_vis[[end]], row)
      )
    },
    cumsum(runs$lengths),
    runs$lengths
  )
}

# Alignment of a column label (`side` is "halign" or "valign"): a style
# aimed at this header, then the column's own, then the header as a whole,
# then `default`. A decimal column's header is centred over it.
.header_label_align <- function(cs, col_name, col, side, default) {
  node <- .header_node(cs, col_name)
  own <- S7::prop(node, side)
  aimed <- is.list(cs) &&
    col_name %in% attr(cs$header, "aligned")[[side]]
  col_value <- if (side == "halign") {
    .effective_header_halign(col)
  } else {
    .effective_header_valign(col)
  }
  for (value in list(if (aimed) own, col_value, own)) {
    if (length(value) == 1L && !is.na(value)) {
      return(value)
    }
  }
  default
}

# Halign / valign for a chrome surface: an explicit style-node value
# wins, else the backend's baked default for that surface (NA when the
# backend's markup layer supplies the default itself, e.g. HTML CSS).
.surface_halign <- function(node, default = NA_character_) {
  if (
    is_style_node(node) && length(node@halign) == 1L && !is.na(node@halign)
  ) {
    node@halign
  } else {
    default
  }
}

.surface_valign <- function(node, default = NA_character_) {
  if (
    is_style_node(node) && length(node@valign) == 1L && !is.na(node@valign)
  ) {
    node@valign
  } else {
    default
  }
}

# Resolve the blank-line count for a chrome surface side. chrome_style
# wins when the user set `style(blank_above = N, at = cells_title())`;
# otherwise the legacy preset `*_pad_*` scalar fills in. Shared by
# every backend.
.chrome_blank_count <- function(cs, surface, side, legacy) {
  node <- .chrome_surface_at(cs, surface)
  prop <- if (identical(side, "above")) node@blank_above else node@blank_below
  if (length(prop) == 1L && !is.na(prop)) {
    return(max(0L, as.integer(prop)))
  }
  max(0L, as.integer(legacy))
}
