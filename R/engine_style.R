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
# The default table rules come before both. `cells_table()` borders join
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

  call <- rlang::caller_env()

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
      col_names = col_names,
      call = call
    )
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
      is.null(loc$j) &&
      is.null(loc$where)
  }
  layers <- .collect_cascade_layers(spec, keep = whole_body)
  Reduce(.merge_style_node, lapply(layers, \(l) l@style), style_node())
}

# Apply one style_layer to the grid. Only body-surface layers
# affect the per-cell style matrix; layers with any other surface
# (headers, footnotes, table-edges, etc.) are routed by other
# engines and are silently ignored here.
.apply_style_layer <- function(layer, grid, source, col_names, call) {
  loc <- layer@location
  if (!identical(loc$surface, "body")) {
    return(grid)
  }
  target_rows <- .resolve_layer_rows(loc, source, call = call)
  if (length(target_rows) == 0L) {
    return(grid)
  }
  target_cols <- .resolve_layer_cols(loc, col_names, call = call)
  overrides <- .style_node_overrides(layer@style)
  .restyle(grid, target_rows, target_cols, function(node) {
    do.call(S7::set_props, c(list(node), overrides))
  })
}

# Resolve a location's row filters (`i` and/or `where`) to positions in
# the current rows. Both are read against the input table, so a row keeps
# its number after sorting and inside a subgroup. `source` comes from
# `.spec_source()`. Every row matches when no filter is set.
.resolve_layer_rows <- function(loc, source, call) {
  n <- nrow(source$data)
  if (!is.null(loc$where)) {
    mask <- .eval_row_mask(loc$where, source$data, "cells_body", call = call)
    return(which(mask[source$rows]))
  }
  i <- loc$i
  if (is.logical(i)) {
    if (length(i) != 1L && length(i) != n) {
      cli::cli_abort(
        "Logical {.arg i} must be length 1 or {.code nrow(data)} ({n}).",
        class = "tabular_error_input",
        call = call
      )
    }
    i <- which(rep_len(i, n))
  } else if (is.numeric(i)) {
    if (any(i > n)) {
      cli::cli_abort(
        c(
          "{.arg i} out of bounds.",
          "x" = "Row {.val {as.integer(i[i > n])}} exceeds nrow(data) = {n}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    i <- seq_len(n)[i]
  } else {
    if (!is.null(i)) {
      cli::cli_warn(
        "Character row indices on {.fn cells_body} are not yet supported; applying to every row.",
        class = "tabular_warning_input",
        call = call
      )
    }
    return(seq_along(source$rows))
  }
  which(source$rows %in% i)
}

# Evaluate a `where` condition to one TRUE / FALSE per row of `data`. A
# single value covers every row; a missing result counts as FALSE.
.eval_row_mask <- function(quo, data, verb, call) {
  result <- .eval_style_where(quo, data, call = call)
  if (!is.logical(result)) {
    cli::cli_abort(
      c(
        "{.fn {verb}} {.arg where} must evaluate to a logical vector.",
        "x" = "Got {.obj_type_friendly {result}} of length {length(result)}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  if (length(result) == 1L) {
    result <- rep(result, nrow(data))
  }
  if (length(result) != nrow(data)) {
    cli::cli_abort(
      c(
        "{.fn {verb}} {.arg where} returned length {length(result)}, expected {nrow(data)}.",
        "i" = "The expression must evaluate to a length-{.code nrow} logical vector (or length 1)."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  result & !is.na(result)
}

# Resolve a location's column filter (`j`) to column indices. Returns
# every column when no filter is set.
.resolve_layer_cols <- function(loc, col_names, call) {
  j <- loc$j
  if (is.null(j)) {
    return(seq_along(col_names))
  }
  if (is.character(j)) {
    matched <- match(j, col_names)
    if (anyNA(matched)) {
      missing <- j[is.na(matched)]
      cli::cli_abort(
        c(
          "Unknown column{?s} in {.arg j}: {.val {missing}}.",
          "i" = "Available: {.val {col_names}}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(matched)
  }
  if (is.numeric(j)) {
    if (any(j > length(col_names))) {
      cli::cli_abort(
        c(
          "{.arg j} out of bounds.",
          "x" = "Column {.val {as.integer(j[j > length(col_names)])}} exceeds ncol(data) = {length(col_names)}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(as.integer(j))
  }
  seq_along(col_names)
}

# Evaluate the `where` quosure against the data mask. Errors are
# rewrapped as tabular_error_input so the verb's class contract
# holds end-to-end.
.eval_style_where <- function(quo, data, call) {
  # Wrap in a tidyverse data mask so users can write `.data$col` and
  # `.env$var` pronouns (dplyr-style); bare column references continue
  # to work because the mask is permissive about implicit lookup.
  # Missing columns produce a clear "Column `xxx` not found in `.data`"
  # error courtesy of the rlang mask machinery.
  mask <- rlang::as_data_mask(as.list(data))
  tryCatch(
    rlang::eval_tidy(quo, data = mask),
    error = function(e) {
      cli::cli_abort(
        c(
          "Failed to evaluate {.fn style} {.arg where}.",
          "x" = "Underlying error: {conditionMessage(e)}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
  )
}

# Merge `incoming` into `existing` field-by-field. A non-NA value on
# the incoming style_node overrides; NA / length-0 leaves the
# existing field intact. Matches the col_spec merge contract.
#
# `.build_style_node` in R/style.R guarantees at least one non-
# default field on every incoming node (the verb errored if the user
# supplied no attributes), so the override list is always non-empty.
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
