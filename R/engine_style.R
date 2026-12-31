# engine_style.R — resolve-engine phase that materialises the
# style cascade on spec into a style grid (see style_grid.R) with
# nrow(spec@data) rows and ncol(spec@data) columns. Cells with no
# matched layer carry the default (all-NA) style_node. Backends index
# the grid by (row, col) when rendering body cells.
#
# Cascade ordering (low -> high priority):
#   1. The preset's @style layers: the session preset as it stood when
#      the table was built, then those added via `preset(spec, ...)`
#   2. Per-spec @styles@layers: set via `spec |> style(...)`
# The default table rules come before both. `table` borders join
# the same pass (see engine_borders.R), so a border on a cell outranks the
# rules of a preset.
#
# Layers are applied in source-order within each tier; within one
# style_node merge a non-NA field on the incoming style overrides
# the existing field, an NA field leaves it intact. Later layers
# (higher tiers, or later index within a tier) win per attribute.

#' Resolve the style cascade to a per-cell style matrix
#'
#' Pure function. Called by the resolve engine after `engine_sort()`
#' so predicates see the final row order. Returns a style grid
#' aligned with `spec@data`: `[i, j]` holds the resolved
#' `style_node` for the cell at row `i`, column `j`.
#'
#' @param spec A `tabular_spec`.
#' @return A style grid of `style_node`s with `nrow(spec@data)`
#'   rows and `ncol(spec@data)` columns. Column names are preserved.
#'   Empty cells carry the default `style_node()`.
#' @keywords internal
#' @noRd
engine_style <- function(spec) {
  data <- spec@data
  nrow_data <- nrow(data)
  ncol_data <- ncol(data)
  col_names <- names(data)

  grid <- .style_grid(nrow_data, ncol_data, col_names)

  attr(grid, "default") <- .body_default_style(spec)

  source <- .spec_source(spec)
  visible_idx <- .visible_col_indices(spec, col_names)
  layers <- .collect_cascade_layers(spec, defaults = .default_rule_layers())
  for (layer in layers) {
    if (identical(layer@location$surface, "table")) {
      grid <- .apply_table_layer(layer, grid, visible_idx)
      next
    }
    grid <- .apply_style_layer(
      layer = layer,
      grid = grid,
      source = source,
      col_names = col_names
    )
  }
  if (.is_imported(spec)) {
    grid <- .overlay_grid(grid, spec@imported$body)
  }
  grid
}

# ---------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------

# The look of the body as a whole: its layers without any filter, merged.
.body_default_style <- function(spec) {
  whole_body <- function(layer) {
    loc <- layer@location
    identical(loc$surface, "body") &&
      is.null(loc$i) &&
      is.null(loc$j)
  }
  layers <- .collect_cascade_layers(spec, keep = whole_body)
  Reduce(.merge_style_node, lapply(layers, \(l) l@style), .blank_style())
}

# Apply one style_layer to the grid. Only body-surface layers
# affect the per-cell style matrix; layers with any other surface
# (headers, footnotes, table-edges, etc.) are routed by other
# engines and are silently ignored here.
.apply_style_layer <- function(layer, grid, source, col_names) {
  loc <- layer@location
  if (!identical(loc$surface, "body")) {
    return(grid)
  }
  target_rows <- .resolve_layer_rows(loc, source)
  if (length(target_rows) == 0L) {
    return(grid)
  }
  target_cols <- .resolve_layer_cols(loc, col_names)
  overrides <- .style_node_overrides(layer@style)
  .restyle(grid, target_rows, target_cols, function(node) {
    do.call(S7::set_props, c(list(node), overrides))
  })
}

# Positions in the current rows that a location selects. `loc$i` holds row
# numbers of the input data, so a row keeps its style after sorting and
# inside a subgroup. `source` comes from `.spec_source()`.
.resolve_layer_rows <- function(loc, source) {
  if (is.null(loc$i)) {
    return(seq_along(source$rows))
  }
  which(source$rows %in% loc$i)
}

.resolve_layer_cols <- function(loc, col_names) {
  if (is.null(loc$j)) seq_along(col_names) else match(loc$j, col_names)
}

# Merge `incoming` into `existing` field-by-field. A non-NA value on
# the incoming style_node overrides; NA / length-0 leaves the
# existing field intact. Matches the col_spec merge contract.
#
# `style()` refuses a call without properties, so the override list is
# never empty.
.merge_style_node <- function(existing, incoming) {
  do.call(
    S7::set_props,
    c(list(existing), .style_node_overrides(incoming))
  )
}

# Extract a style_node's non-default fields as a named list, ready for
# one set_props() call. Shared by the per-layer stamp loop (hoisted out
# of the per-cell path) and .merge_style_node.
.style_node_overrides <- function(incoming) {
  overrides <- list()
  for (f in c(.style_node_fields, "merge", "decimal")) {
    v <- S7::prop(incoming, f)
    if (.style_field_is_default(v)) {
      next
    }
    overrides[[f]] <- v
  }
  overrides
}

# Detect "no override" state on a style_node field. Defaults across
# style_node properties are all some form of NA (or zero-length); a
# length-1 NA or length-0 vector means "leave the existing field
# alone" in the merge. A length-1 non-NA value or any length>=2 value
# is a real override.
.style_field_is_default <- function(v) {
  length(v) == 0L || (length(v) == 1L && is.na(v))
}
