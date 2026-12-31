# style_grid.R — the resolved style of every body cell.
#
# A style grid is an integer matrix of ids plus one table of distinct
# `style_node`s in its "nodes" attribute. A 5,000-row table with three
# looks holds three nodes, not one per cell, so a style layer costs one
# merge per distinct look it touches, however many cells it covers.
#
# `dim()`, `nrow()` and `colnames()` work as on any matrix. `x[[i, j]]`
# returns the cell's style_node, so readers need not know about ids.
# Id 1 is always the empty (all-NA) node.
#
# The "default" attribute is the look asked for on the body as a whole, by
# `preset()` or by a `style()` layer without a row or column filter. The
# writers take table-wide settings (row spacing, cell margins, the body
# colour) from it, never from what single cells happen to hold.

.style_grid <- function(nrow, ncol, col_names = NULL) {
  structure(
    matrix(1L, nrow, ncol, dimnames = .grid_dimnames(col_names)),
    nodes = list(.blank_style()),
    class = "style_grid"
  )
}

# Table-wide body style of a grid; the empty node when none was set.
.grid_default <- function(x) attr(x, "default") %||% .blank_style()

.grid_dimnames <- function(col_names) {
  if (is.null(col_names)) NULL else list(NULL, col_names)
}

.is_style_grid <- function(x) inherits(x, "style_grid")

# Accept a plain list-matrix of style_nodes as well. A cell that holds no
# style_node takes the default.
.as_style_grid <- function(x) {
  if (.is_style_grid(x)) {
    return(x)
  }
  out <- .style_grid(nrow(x), ncol(x), colnames(x))
  for (k in which(vapply(x, is_style_node, logical(1L)))) {
    out[[k]] <- x[[k]]
  }
  out
}

# Rewrite the styles of the cells at `rows` x `cols` with `fn(node)`,
# called once per distinct style found there.
.restyle <- function(x, rows, cols, fn) {
  if (length(rows) == 0L || length(cols) == 0L) {
    return(x)
  }
  nodes <- attr(x, "nodes")
  ids <- unclass(x)
  hit <- ids[rows, cols]
  from <- unique(as.vector(hit))
  ids[rows, cols] <- length(nodes) + match(hit, from)
  attr(ids, "nodes") <- c(nodes, lapply(nodes[from], fn))
  structure(ids, class = "style_grid")
}

#' @export
`[[.style_grid` <- function(x, i, j) {
  id <- if (missing(j)) .subset2(x, i) else .subset2(x, i, j)
  attr(x, "nodes")[[id]]
}

#' @export
`[[<-.style_grid` <- function(x, i, j, value) {
  nodes <- attr(x, "nodes")
  ids <- unclass(x)
  # The last node is the one a loop over neighbouring cells just added.
  n <- length(nodes)
  id <- if (identical(value, nodes[[n]])) n else n + 1L
  if (missing(j)) {
    ids[[i]] <- id
  } else {
    ids[[i, j]] <- id
  }
  nodes[[id]] <- value
  attr(ids, "nodes") <- nodes
  structure(ids, class = "style_grid")
}

# A matrix result stays a style grid. A row or column that drops to a
# vector becomes a list of style_nodes, as it would from a list-matrix.
#' @export
`[.style_grid` <- function(x, ...) {
  nodes <- attr(x, "nodes")
  ids <- unclass(x)
  default <- attr(x, "default")
  attributes(ids) <- attributes(ids)[c("dim", "dimnames")]
  ids <- ids[...]
  if (is.null(dim(ids))) {
    return(stats::setNames(nodes[ids], names(ids)))
  }
  structure(ids, nodes = nodes, default = default, class = "style_grid")
}

#' @export
as.list.style_grid <- function(x, ...) {
  attr(x, "nodes")[as.vector(unclass(x))]
}

#' @export
rbind.style_grid <- function(..., deparse.level = 1) {
  parts <- lapply(list(...), .as_style_grid)
  before <- cumsum(c(
    0L,
    vapply(parts, \(p) length(attr(p, "nodes")), integer(1L))
  ))
  ids <- Map(
    function(p, n) {
      attributes(p) <- attributes(p)[c("dim", "dimnames")]
      p + n
    },
    parts,
    before[seq_along(parts)]
  )
  structure(
    do.call(rbind, ids),
    nodes = unlist(lapply(parts, attr, "nodes"), recursive = FALSE),
    # Pieces of one table share a default; padding rows carry none.
    default = Reduce(`%||%`, lapply(parts, attr, "default")),
    class = "style_grid"
  )
}
