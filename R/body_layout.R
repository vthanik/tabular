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
#   height least height in points, NA when no cell asks for one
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
  strip = TRUE,
  rules = TRUE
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
  # Rules between columns run through a blank row, so it keeps its cells.
  # The no-break space gives it the height of a line.
  if (rules) {
    for (i in which(kind == "blank" & .has_left_rule(cells_style, nr))) {
      kind[[i]] <- "data"
      out$text[[i, 1L]] <- "\u00a0"
    }
  }
  keep <- if (is.null(keep_with_next)) {
    rep(glue, nr) & seq_len(nr) < nr
  } else {
    seq_len(nr) %in% which(keep_with_next)
  }
  # Styles are few and cells are many: look each style up once.
  nodes <- list(style_node())
  id <- matrix(1L, nr, nc)
  known <- which(col_names %in% colnames(cells_style))
  if (length(known) > 0L) {
    grid <- .as_style_grid(cells_style)
    nodes <- c(nodes, attr(grid, "nodes"))
    id[, known] <- unclass(grid)[, col_names[known]] + 1L
  }
  height <- vapply(nodes, \(x) x@row_height, 0)
  halign <- vapply(nodes, .effective_body_halign, "", NULL)
  valign <- vapply(nodes, .effective_body_valign, "", NULL)
  specs <- lapply(col_names, \(nm) if (!is.na(nm)) cols[[nm]])
  col_halign <- vapply(specs, \(x) .effective_body_halign(NULL, x), "")
  col_valign <- vapply(specs, \(x) .effective_body_valign(NULL, x), "")

  one_cell <- function(i, j, span) {
    k <- if (is.na(j)) 1L else id[[i, j]]
    h <- halign[[k]]
    v <- valign[[k]]
    # A column aligns its own cells, not one that spans the table.
    if (span == 1L && !is.na(j)) {
      if (is.na(h)) {
        h <- col_halign[[j]]
      }
      if (is.na(v)) {
        v <- col_valign[[j]]
      }
    }
    list(
      col = j,
      span = span,
      node = nodes[[k]],
      depth = if (is.na(j)) 0L else depth[[i, j]],
      halign = h,
      valign = v
    )
  }
  out$rows <- lapply(seq_len(nr), function(i) {
    cells <- switch(
      kind[[i]],
      blank = list(one_cell(i, 1L, nc)),
      group = list(one_cell(i, out$host[[i]], nc)),
      lapply(seq_len(nc), \(j) one_cell(i, j, 1L))
    )
    own <- height[id[i, ]]
    list(
      kind = kind[[i]],
      keep = keep[[i]],
      height = if (all(is.na(own))) NA_real_ else max(own, na.rm = TRUE),
      cells = cells
    )
  })
  out
}

# TRUE for each row with a rule on the left of any cell.
.has_left_rule <- function(cells_style, nr) {
  if (is.null(cells_style)) {
    return(rep(FALSE, nr))
  }
  grid <- .as_style_grid(cells_style)
  ruled <- vapply(
    attr(grid, "nodes"),
    \(x) !is.null(.style_node_border_triple(x, "left")),
    NA
  )
  rowSums(matrix(ruled[unclass(grid)], nr)) > 0
}
