# ---------------------------------------------------------------------
# body_layout.R -- the rows of one page, resolved once for every writer
# ---------------------------------------------------------------------
#
# A writer walks `rows` and only turns each cell into its own markup.
# What a row is, which cells it holds, how many columns a cell spans, and
# which style, indent and alignment it has are decided here.

# Returns the `.body_text()` fields plus `rows`, one entry per row:
#   kind   "data", "group" (one label across the table) or "blank"
#   keep   TRUE when no page break may follow the row
#   cells  list of cells, left to right:
#     col     first column (NA for a group row without a label)
#     span    number of columns
#     node    style_node
#     depth   indent levels
#     halign, valign   NA where the writer's own default applies
#
# `glue` is the keep value of every row but the last when the page
# carries no `keep_with_next` of its own (a grid built by hand).
.body_layout <- function(
  cells_text,
  cells_ast = NULL,
  cols = NULL,
  col_names = colnames(cells_text),
  cells_style = NULL,
  cells_indent = NULL,
  is_header_row = NULL,
  is_blank_row = NULL,
  keep_with_next = NULL,
  preset = NULL,
  glue = FALSE,
  strip = TRUE
) {
  nr <- nrow(cells_text)
  nc <- ncol(cells_text)
  col_names <- col_names %||% rep(NA_character_, nc)
  indent_size <- if (is_preset_spec(preset)) preset@indent_size else 2L
  indent_unit <- nchar(.indent_text_unit(indent_size))
  out <- .body_text(
    cells_text,
    cells_ast,
    cells_indent,
    is_header_row,
    indent_unit,
    strip
  )

  depth <- matrix(0L, nr, nc)
  if (!is.null(cells_indent) && indent_unit > 0L) {
    depth[] <- unclass(cells_indent)
    depth[is.na(depth) | depth < 0L | is.na(cells_text)] <- 0L
  }
  kind <- rep("data", nr)
  kind[is_header_row %in% TRUE] <- "group"
  kind[is_blank_row %in% TRUE] <- "blank"
  keep <- if (is.null(keep_with_next)) {
    rep(glue, nr) & seq_len(nr) < nr
  } else {
    seq_len(nr) %in% which(keep_with_next)
  }
  specs <- lapply(col_names, \(nm) if (!is.na(nm)) cols[[nm]])

  one_cell <- function(i, j, span) {
    node <- if (is.na(j)) {
      style_node()
    } else {
      .cell_style_at(cells_style, i, col_names[[j]])
    }
    spec <- if (span == 1L && !is.na(j)) specs[[j]]
    list(
      col = j,
      span = span,
      node = node,
      depth = if (is.na(j)) 0L else depth[[i, j]],
      halign = .effective_body_halign(node, spec),
      valign = .effective_body_valign(node, spec)
    )
  }
  out$rows <- lapply(seq_len(nr), function(i) {
    cells <- switch(
      kind[[i]],
      blank = list(one_cell(i, 1L, nc)),
      group = list(one_cell(i, out$host[[i]], nc)),
      lapply(seq_len(nc), \(j) one_cell(i, j, 1L))
    )
    list(kind = kind[[i]], keep = keep[[i]], cells = cells)
  })
  out
}
