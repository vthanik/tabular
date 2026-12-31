# chrome_style.R — parallel sidecar for non-body styling decisions.
#
# `cells_style` is shaped `(nrow(data), ncol(data))` and holds one
# `style_node` per body cell. That contract is load-bearing for the
# slice helpers (`.slice_list_matrix()` in as_grid.R) and every backend's
# body-cell loop. Chrome surfaces — the page-head band, the column-
# header block, the subgroup banner, the footnote block, the page-foot
# band — live OUTSIDE that matrix, so they need their own sidecar so
# `engine_style()`'s `surface`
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
#   `style(part = )` and the `preset()` / `set_preset()` knobs.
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
# per-part layers map onto.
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
# part layers attached via style().
.chrome_surface_keys <- c(
  "pagehead",
  "title",
  "header",
  "subgroup",
  "footer",
  "pagefoot"
)

# Mapping from a part location surface to the chrome_style
# surface key it writes text properties onto. Used by
# engine_chrome_borders() when walking the four-tier cascade.
.location_to_chrome_surface <- c(
  pagehead = "pagehead",
  title = "title",
  headers = "header",
  spanners = "header",
  subgroup_labels = "subgroup",
  footnotes = "footer",
  pagefoot = "pagefoot"
)

# Surfaces a figure can be styled at: it has no body, column headers or
# subgroup banner.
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
  # `style(part = "pagehead")` targets one slot;
  # `slot = NULL` broadcasts to all three. `.chrome_surface_at_slot()`
  # reads them; `.chrome_surface_at()` returns the merged (broadcast)
  # view for legacy callers.
  slot_nodes <- function() {
    s <- lapply(.location_band_slots, function(x) .blank_style())
    names(s) <- .location_band_slots
    s
  }
  surfaces <- lapply(.chrome_surface_keys, function(k) {
    if (k %in% c("pagehead", "pagefoot")) slot_nodes() else .blank_style()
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
    return(.blank_style())
  }
  node <- cs$surfaces[[surface]]
  if (is_style_node(node)) {
    return(node)
  }
  if (is.list(node)) {
    return(.chrome_surface_at_slot(cs, surface, slot = NULL))
  }
  .blank_style()
}

# Look up the text-prop node for one slot of a slot-keyed page-band
# surface (pagehead / pagefoot). `slot = NULL` returns the merge of all
# three slots (the broadcast view). For a flat surface returns its
# single node regardless of `slot`. Returns a no-op style_node when `cs`
# is NULL or the key / slot is missing.
.chrome_surface_at_slot <- function(cs, surface, slot = NULL) {
  if (!is.list(cs) || !is.list(cs$surfaces)) {
    return(.blank_style())
  }
  data <- cs$surfaces[[surface]]
  if (is_style_node(data)) {
    return(data)
  }
  if (!is.list(data)) {
    return(.blank_style())
  }
  if (is.null(slot)) {
    merged <- .blank_style()
    for (s in .location_band_slots) {
      n <- data[[s]]
      if (is_style_node(n)) {
        merged <- .merge_style_node(merged, n)
      }
    }
    return(merged)
  }
  n <- data[[slot]]
  if (is_style_node(n)) n else .blank_style()
}

# Style of one line of the titles or footnotes, or of the subgroup banner
# (where `i` is the input row its first body row came from). Layers aimed
# at single lines are kept in `cs$lines` in cascade order, together with
# the ones for the whole surface, so the later one wins.
.chrome_line_node <- function(cs, surface, i) {
  layers <- if (is.list(cs)) cs$lines[[surface]]
  if (is.null(layers)) {
    return(.chrome_surface_at(cs, surface))
  }
  hit <- vapply(
    layers,
    function(l) is.null(l@location$i) || any(i %in% l@location$i),
    logical(1L)
  )
  Reduce(.merge_style_node, lapply(layers[hit], \(l) l@style), .blank_style())
}

# The borders above and below line `i` of the `n` titles or footnotes, as
# list(top, bottom) with NULL for none. A style draws them round the titles:
# above the first line and below the last. Those round the notes are the
# regions "footer_top" and "footer_bottom". A line of a table made from
# finished cells has borders of its own.
.chrome_line_borders <- function(cs, surface, i, n) {
  node <- .chrome_line_node(cs, surface, i)
  if (isTRUE(cs$own_cells)) {
    i <- n <- 1L
  } else if (surface == "footer") {
    return(list())
  }
  list(
    top = if (i == 1L) .effective_border("top", node),
    bottom = if (i == n) .effective_border("bottom", node)
  )
}

# The lines beside title or note line `i`. Only an imported table has them:
# style() has no `border_left` for a title or note.
.chrome_line_sides <- function(cs, surface, i) {
  node <- .chrome_line_node(cs, surface, i)
  list(
    left = .effective_border("left", node),
    right = .effective_border("right", node)
  )
}

# Note lines are counted with the marked notes, so only the finished block
# can tell whether a line exists.
.check_note_lines <- function(cs, n, call) {
  asked <- unlist(lapply(cs$lines$footer, \(l) l@location$i))
  if (any(asked > n)) {
    cli::cli_abort(
      c(
        "{.arg rows} asks for footnote line {.val {max(asked)}}.",
        "i" = "There {cli::qty(n)}{?is/are} {n}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
}

# `cs` as the banner of `page` needs it: a style aimed at one subgroup
# replaces the look all banners share.
.subgroup_cs <- function(cs, page) {
  if (!is.null(page$subgroup_node)) {
    cs$surfaces$subgroup <- page$subgroup_node
  }
  cs
}

# ---------------------------------------------------------------------
# Header cells
# ---------------------------------------------------------------------
#
# `cs$header` is one style grid for the whole column header: a row for
# each band, top first, then the column labels, and a column for each data
# column. Layers for the header without a filter also land on `cs$surfaces$header` and
# `cs$borders`, which hold what applies to the header as a whole.

.header_is_filtered <- function(loc) {
  identical(loc$surface, "spanners") || !is.null(loc$j) || !is.null(loc$level)
}

# A layer reaches a band only when it selects every visible column the
# band covers, so half a spanner is never painted. A layer that asks for
# spanners by row or by name says so when it had to leave one out.
.header_style_grid <- function(
  spec,
  layers,
  col_rule = NULL,
  call = rlang::caller_env()
) {
  col_names <- names(spec@data)
  headers <- engine_headers(spec)
  depths <- sort(unique(headers$depth))
  n_rows <- length(depths) + 1L
  grid <- .style_grid(n_rows, length(col_names), col_names)
  # Room above and below a label: at least this, or the cell padding of the
  # preset. Every layer below wins. A finished table has its own look.
  if (!.is_imported(spec)) {
    pad <- pmax(
      .cell_padding_sides(.effective_preset(spec)),
      .tabular_header_pad_pt
    )
    grid <- .restyle(grid, seq_len(n_rows), seq_along(col_names), \(old) {
      S7::set_props(
        old,
        padding_top = pad[["top"]],
        padding_bottom = pad[["bottom"]]
      )
    })
  }
  shown <- col_names[.visible_col_indices(spec, col_names)]
  # The rules between columns run up through the header. They stop at a
  # spanner, which has one rule on its left; the layers below win.
  if (!is.null(col_rule)) {
    for (r in seq_len(n_rows)) {
      cols <- shown[-1L]
      if (r < n_rows) {
        band <- .band_rows_for_depth(headers, depths[[r]], shown)
        run <- rle(paste(band))$lengths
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
  # `define_cols(align = )`, the header as a whole does not.
  aligned <- list(halign = character(), valign = character())

  for (layer in layers) {
    loc <- layer@location
    if (
      !loc$surface %in% c("headers", "spanners") ||
        !is.null(loc$chrome_region)
    ) {
      next
    }
    filtered <- .header_is_filtered(loc)
    # The top and bottom of the header as a whole are its outer rules.
    node <- if (filtered) layer@style else .without_rules(layer@style)
    target <- .header_targets(loc, spec, headers, call)
    .check_header_target(target, call)
    for (r in which(lengths(target$cols) > 0L)) {
      cols <- target$cols[[r]]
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

.without_rules <- function(node) {
  rules <- grep("^border_(top|bottom)_", .style_node_fields, value = TRUE)
  empty <- S7::props(.blank_style(), rules)
  do.call(S7::set_props, c(list(node), empty))
}

# `node` without its fill, borders and padding.
.without_box <- function(node) {
  box <- c(
    "background",
    grep("^(border|padding)_", .style_node_fields, value = TRUE)
  )
  do.call(S7::set_props, c(list(node), S7::props(.blank_style(), box)))
}

# Which header cells a location selects. `cols` holds the column names per
# header row, top row first and the column labels last; `split` the
# spanners that were only partly selected, and `bands` the rows of
# `headers` that were selected whole. Level 1 is the column labels for the
# header, and the row just above them for the spanners.
.header_targets <- function(loc, spec, headers, call) {
  col_names <- names(spec@data)
  shown <- col_names[.visible_col_indices(spec, col_names)]
  depths <- sort(unique(headers$depth))
  n_bands <- length(depths)
  picked <- loc$j %||% col_names
  spanner <- identical(loc$surface, "spanners")

  unknown <- setdiff(loc$labels, headers$label)
  if (length(unknown) > 0L) {
    known <- unique(headers$label)
    cli::cli_abort(
      c(
        "{.arg rows} names {.val {unknown}}, which no spanner shows.",
        "i" = if (length(known) > 0L) "The spanners are {.val {known}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  if (spanner && any(loc$level > n_bands)) {
    cli::cli_abort(
      c(
        "{.arg rows} asks for spanner level {max(loc$level)}.",
        "i" = "The table has {n_bands} level{?s} of spanners, counted from the column labels up."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  rows <- seq_len(n_bands)
  if (!is.null(loc$level)) {
    rows <- if (spanner) n_bands + 1L - loc$level
  }

  cols <- vector("list", n_bands + 1L)
  if (!spanner) {
    cols[[n_bands + 1L]] <- intersect(picked, col_names)
  }
  whole <- integer()
  split <- character()
  for (r in rows) {
    at <- which(headers$depth == depths[[r]])
    bands <- headers[at, , drop = FALSE]
    spans <- lapply(bands$span_cols, intersect, y = shown)
    named <- is.null(loc$labels) | bands$label %in% loc$labels
    share <- vapply(spans, \(s) mean(s %in% picked), numeric(1L))
    hit <- named & share %in% 1
    whole <- c(whole, at[hit])
    split <- c(split, bands$label[named & share > 0 & share < 1])
    # Never NULL, which would take the row out of the list.
    cols[[r]] <- c(
      character(),
      unlist(spans[hit]),
      # The cells beside the spanners belong to the header as a whole.
      if (!spanner) setdiff(picked, unlist(spans))
    )
  }
  if (
    spanner &&
      !all(lengths(loc[c("j", "level", "labels")]) == 0L) &&
      length(whole) == 0L &&
      length(split) == 0L
  ) {
    cli::cli_abort(
      c(
        "{.arg rows} and {.arg cols} choose no spanner.",
        "i" = "Select every column under a spanner to reach it."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  # In the whole header, leaving out half a spanner is what the caller
  # expects.
  list(cols = cols, bands = whole, split = if (spanner) unique(split))
}

.check_header_target <- function(target, call) {
  any_cell <- any(lengths(target$cols) > 0L)
  split <- target$split
  if (length(split) > 0L) {
    say <- if (any_cell) cli::cli_warn else cli::cli_abort
    say(
      c(
        "Spanner{?s} {.val {split}} {?is/are} only partly selected and left out.",
        "i" = "Select every column under a spanner to reach it."
      ),
      class = if (any_cell) {
        "tabular_warning_input"
      } else {
        "tabular_error_input"
      },
      call = call
    )
  }
}

# `node` with the left and right padding `sides` where it sets none.
.pad_sides <- function(node, sides) {
  own <- .node_padding(node)[c("left", "right")]
  sides <- ifelse(is.na(own), sides, own)
  S7::set_props(
    node,
    padding_left = sides[["left"]],
    padding_right = sides[["right"]]
  )
}

# The same for the column header, the spanners and the subgroup banner.
.pad_chrome <- function(cs, sides) {
  if (all(is.na(sides))) {
    return(cs)
  }
  pad <- \(node) .pad_sides(node, sides)
  if (!is.null(cs$header)) {
    all_of <- dim(cs$header)
    cs$header <- .restyle(
      cs$header,
      seq_len(all_of[[1L]]),
      seq_len(all_of[[2L]]),
      pad
    )
  }
  for (surface in c("header", "subgroup")) {
    cs$surfaces[[surface]] <- pad(.chrome_surface_at(cs, surface))
  }
  cs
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

# One band row as runs of one spanner and equal style, left to right.
# `value` is NA over columns without a band. Finished cells (`new_tabular()`)
# are never joined by their label, only by their merge number. They carry
# their text as runs in `ast`, and `down`: the rows a cell covers, 0 for the
# part of it that belongs to a row above.
.header_runs <- function(headers, row, col_names_vis, cs) {
  if (isTRUE(cs$own_cells)) {
    at <- which(headers$depth == row)
    text <- function(nm) {
      k <- at[vapply(headers$span_cols[at], \(s) nm %in% s, NA)]
      list(value = headers$label[[k]], ast = headers$ast[[k]])
    }
    return(.own_header_cells(row, col_names_vis, cs, text))
  }
  depth <- sort(unique(headers$depth))[[row]]
  bands <- .band_rows_for_depth(headers, depth, col_names_vis)
  look <- rep(1L, length(col_names_vis))
  if (is.list(cs) && !is.null(cs$header)) {
    look <- unclass(cs$header)[row, col_names_vis]
  }
  runs <- rle(paste(bands, look))
  Map(
    function(end, n) {
      list(
        value = headers$label[bands[[end]]],
        length = n,
        down = 1L,
        node = .header_node(cs, col_names_vis[[end]], row)
      )
    },
    cumsum(runs$lengths),
    runs$lengths
  )
}

# The cells of the column-label row, shaped as those of `.header_runs()`,
# with `col`, the column whose settings a cell follows.
.label_runs <- function(col_labels_ast, col_names_vis, cs) {
  text <- \(nm) list(ast = col_labels_ast[[nm]])
  if (isTRUE(cs$own_cells)) {
    return(.own_header_cells(nrow(cs$header), col_names_vis, cs, text))
  }
  lapply(col_names_vis, function(nm) {
    list(
      col = nm,
      ast = col_labels_ast[[nm]],
      length = 1L,
      down = 1L,
      node = .header_node(cs, nm)
    )
  })
}

# One header row of finished cells. Cells are merged among the visible
# columns, so a spanner cut by a panel keeps its text in both parts.
.own_header_cells <- function(row, col_names_vis, cs, text) {
  nodes <- attr(cs$header, "nodes")
  id <- unclass(cs$header)[, col_names_vis, drop = FALSE]
  merged <- .merged_cells(nodes, id, rep(TRUE, nrow(id)))
  out <- list()
  j <- 1L
  while (j <= length(col_names_vis)) {
    one <- Find(\(m) row %in% m$rows && j == m$cols[[1L]], merged)
    rows <- one$rows %||% row
    cols <- one$cols %||% j
    cell <- list(
      col = col_names_vis[[j]],
      length = length(cols),
      down = if (row == rows[[1L]]) length(rows) else 0L,
      node = .merged_node(
        nodes[[id[[rows[[1L]], j]]]],
        nodes[[id[[rows[[1L]], cols[[length(cols)]]]]]],
        nodes[[id[[rows[[length(rows)]], j]]]]
      )
    )
    out[[length(out) + 1L]] <- c(cell, text(col_names_vis[[j]]))
    j <- j + length(cols)
  }
  out
}

# `target` widened to whole cells: what is asked of one column of a merged
# header cell is asked of all of it.
.whole_header_cells <- function(target, headers, grid) {
  number <- vapply(attr(grid, "nodes"), \(x) x@merge, 0L)[unclass(grid)]
  number <- matrix(number, nrow(grid), dimnames = dimnames(grid))
  n <- nrow(grid)
  band <- number[cbind(headers$depth, headers$col_start)]
  asked <- c(number[n, target$cols[[n]]], band[target$bands])
  asked <- asked[!is.na(asked)]
  target$cols[[n]] <- union(
    target$cols[[n]],
    colnames(grid)[number[n, ] %in% asked]
  )
  target$bands <- union(target$bands, which(band %in% asked))
  target
}

# Alignment of a column label (`side` is "halign" or "valign"): a style
# aimed at this header, then the column's own, then the header as a whole,
# then `default`. A decimal column's header is centred over it.
.header_label_align <- function(
  cs,
  col_name,
  col,
  side,
  default,
  node = .header_node(cs, col_name)
) {
  own <- S7::prop(node, side)
  aimed <- is.list(cs) &&
    col_name %in% attr(cs$header, "aligned")[[side]]
  col_value <- if (side == "halign") .effective_header_halign(col)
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
# wins when the user set `style(blank_above = N, part = "title")`;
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
