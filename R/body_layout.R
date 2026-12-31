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
#     down    number of rows; 0 for the part of a merged cell that belongs
#             to the row above
#     node    style_node
#     depth   indent levels
#     halign, valign   NA where the writer's own default applies
#
# `glue` is the keep value of every row but the last when the page
# carries no `keep_with_next` of its own (a grid built by hand).
# `whole` is for writers that cannot break a merged cell over two pages.
# They get one only where its rows stay on one page; any other is split
# into a cell per row, the first with the text.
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
  rules = TRUE,
  whole = FALSE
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
  nodes <- list(.blank_style())
  id <- matrix(1L, nr, nc)
  known <- which(col_names %in% colnames(cells_style))
  if (length(known) > 0L) {
    grid <- .as_style_grid(cells_style)
    nodes <- c(nodes, attr(grid, "nodes"))
    id[, known] <- unclass(grid)[, col_names[known]] + 1L
  }
  # A line through or under the text, or a fill behind it, must not cover
  # the padding of an aligned number: it moves from the cell to the text.
  marked <- vapply(nodes, .marks_text, NA)
  padded <- if (any(marked)) {
    which(
      marked[id] &
        kind == "data" &
        grepl("(^|\n)\u00a0|\u00a0(\n|$)", .fn_peel(out$text)$base)
    )
  }
  for (at in padded) {
    out$rich[[at]] <- .mark_runs(
      out$rich[[at]],
      out$text[[at]],
      nodes[[id[[at]]]]
    )
  }
  for (k in unique(id[padded])) {
    nodes[[length(nodes) + 1L]] <- .without_marks(nodes[[k]])
    id[padded[id[padded] == k]] <- length(nodes)
  }
  height <- vapply(nodes, \(x) x@row_height, 0)
  turned <- vapply(nodes, .is_turned, NA)
  halign <- vapply(nodes, .effective_body_halign, "", NULL)
  valign <- vapply(nodes, .effective_body_valign, "")
  specs <- lapply(col_names, \(nm) if (!is.na(nm)) cols[[nm]])
  col_halign <- vapply(specs, \(x) .effective_body_halign(NULL, x), "")

  merges <- .merged_cells(nodes, id, kind == "data", if (whole) keep)
  merges_in <- vector("list", nr)
  for (k in seq_along(merges)) {
    one <- merges[[k]]
    for (i in one$rows) {
      merges_in[[i]] <- c(merges_in[[i]], k)
      for (j in one$cols) {
        if (i > one$rows[[1L]] || j > one$cols[[1L]]) {
          out$text[[i, j]] <- ""
          out$rich[i, j] <- list(NULL)
          depth[[i, j]] <- 0L
        }
      }
    }
  }
  if (whole) {
    merged <- unlist(lapply(merges, \(one) {
      outer(one$rows, (one$cols - 1L) * nr, `+`)
    }))
    skip <- c(which(kind[row(id)] != "data"), merged)
    out <- .break_long_words(out, skip, nodes, id, depth, specs, preset)
  }
  one_cell <- function(i, j, span) {
    k <- if (is.na(j)) 1L else id[[i, j]]
    h <- halign[[k]]
    # A column aligns its own cells, not one that spans the table.
    if (kind[[i]] == "data" && is.na(h)) {
      h <- col_halign[[j]]
    }
    list(
      col = j,
      span = span,
      down = 1L,
      node = nodes[[k]],
      depth = if (is.na(j)) 0L else depth[[i, j]],
      halign = h,
      valign = valign[[k]]
    )
  }
  # A merged cell looks like its top left cell, but its right and bottom
  # borders are those of the cells that lie there. When split, each row has
  # borders of its own.
  merged_cell <- function(one, i) {
    top <- one$rows[[1L]]
    end <- one$rows[[length(one$rows)]]
    left <- one$cols[[1L]]
    cell <- one_cell(top, left, length(one$cols))
    if (one$split) {
      cell$depth <- depth[[i, left]]
      top <- end <- i
    } else {
      cell$down <- if (i == top) length(one$rows) else 0L
    }
    cell$node <- .merged_node(
      cell$node,
      nodes[[id[[top, one$cols[[length(one$cols)]]]]]],
      nodes[[id[[end, left]]]],
      nodes[[id[[top, left]]]]
    )
    cell
  }
  data_cells <- function(i) {
    cells <- lapply(seq_len(nc), \(j) one_cell(i, j, 1L))
    for (one in merges[merges_in[[i]]]) {
      cells[one$cols] <- list(NULL)
      cells[[one$cols[[1L]]]] <- merged_cell(one, i)
    }
    Filter(Negate(is.null), cells)
  }
  out$rows <- lapply(seq_len(nr), function(i) {
    cells <- switch(
      kind[[i]],
      blank = list(one_cell(i, 1L, nc)),
      group = list(one_cell(i, out$host[[i]], nc)),
      data_cells(i)
    )
    own <- height[id[i, ]]
    for (j in which(turned[id[i, ]])) {
      need <- .turned_row_pt(out$text[[i, j]], nodes[[id[[i, j]]]], preset)
      own[[j]] <- max(own[[j]], need, na.rm = TRUE)
    }
    list(
      kind = kind[[i]],
      keep = keep[[i]],
      height = if (all(is.na(own))) NA_real_ else max(own, na.rm = TRUE),
      cells = cells
    )
  })
  out
}

# Word breaks a word that is wider than its column; the PDF engines let it run
# over the next one. Give such a word places to break: a zero-width space
# behind each hyphen and slash, or between all letters of a longer part.
# `room` is in 1/1000 em.
.break_words <- function(text, room, afm) {
  at <- gregexpr("[^ \t\r\n\u00a0]+", text)
  words <- regmatches(text, at)
  regmatches(text, at) <- lapply(words, function(word) {
    long <- .text_width_em(word, afm) > room
    word[long] <- vapply(
      word[long],
      function(one) {
        parts <- regmatches(one, gregexpr("[^-/]*[-/]+|[^-/]+", one))[[1L]]
        long <- .text_width_em(parts, afm) > room
        parts[long] <- gsub(
          "(?<=.)(?=\\P{M})",
          "\u200b",
          parts[long],
          perl = TRUE
        )
        paste(parts, collapse = "\u200b")
      },
      ""
    )
    word
  })
  text
}

# Do so in the body cells of `out`, all but those in `skip`.
.break_long_words <- function(out, skip, nodes, id, depth, specs, preset) {
  if (!is_preset_spec(preset)) {
    return(out)
  }
  width <- vapply(specs, .text_track_pt, 0)
  own <- which(!vapply(nodes, \(x) .is_turned(x) || isFALSE(x@wrap), NA))
  own <- which(id %in% own & is.finite(width[col(id)]) & nzchar(out$text))
  own <- setdiff(own, skip)
  if (length(own) == 0L) {
    return(out)
  }
  fonts <- .node_fonts(nodes, preset)
  pad <- vapply(nodes, .side_padding, 0, preset)
  indent <- .indent_native_pt_per_level(preset)
  for (one in split(own, list(id[own], col(id)[own], depth[own]), TRUE)) {
    k <- id[[one[[1L]]]]
    font <- fonts[[k]]
    # Half a point more, as the column may be measured to fit exactly.
    room <- width[[col(id)[[one[[1L]]]]]] -
      pad[[k]] -
      indent * depth[[one[[1L]]]] +
      0.5
    room <- room / font$pt * 1000
    peeled <- .fn_peel(out$text[one])
    text <- .break_words(peeled$base, room, font$afm)
    new <- text != peeled$base
    for (n in which(new)) {
      at <- one[[n]]
      tail <- substring(out$text[[at]], nchar(peeled$base[[n]]) + 1L)
      out$text[[at]] <- paste0(text[[n]], tail)
      if (!is.null(out$rich[[at]])) {
        out$rich[[at]] <- .ast_map_text(
          out$rich[[at]],
          \(x) .break_words(x, room, font$afm)
        )
      }
    }
  }
  out
}

# The text of one column label, its long words able to break.
.break_label <- function(run, cols, preset) {
  width <- .text_track_pt(cols[[run$col]])
  if (
    is.null(run$ast) ||
      run$length > 1L ||
      !is.finite(width) ||
      !is_preset_spec(preset) ||
      .is_turned(run$node) ||
      isFALSE(run$node@wrap)
  ) {
    return(run$ast)
  }
  font <- .node_fonts(list(run$node), preset, bold = TRUE)[[1L]]
  room <- width - .side_padding(run$node, preset) + 0.5
  .ast_map_text(
    run$ast,
    \(x) .break_words(x, room / font$pt * 1000, font$afm)
  )
}

# The set width of a column in points, NA without one.
.text_track_pt <- function(spec) {
  width <- if (is_col_spec(spec)) spec@width
  if (is.numeric(width) && length(width) == 1L) width * 72 else NA_real_
}

# Space at the left and right of a cell in points.
.side_padding <- function(node, preset) {
  pad <- .node_padding(node)[c("left", "right")]
  sum(ifelse(is.na(pad), .cell_padding_lr(preset), pad))
}

# The merged cells of a page: a list of `rows`, `cols` and `split`. Cells
# that carry one number but no longer lie side by side (a sort or a hidden
# column came between them) make several merged cells. `keep` says which
# rows stay with the next one; a merged cell that is not kept together is
# marked `split`. NULL splits none.
.merged_cells <- function(nodes, id, is_data, keep = NULL) {
  number <- vapply(nodes, \(x) x@merge, 0L)
  if (all(is.na(number))) {
    return(list())
  }
  nr <- nrow(id)
  nc <- ncol(id)
  m <- matrix(number[id], nr, nc)
  m[!is_data, ] <- NA
  out <- list()
  for (at in which(!is.na(t(m)))) {
    i <- (at - 1L) %/% nc + 1L
    j <- (at - 1L) %% nc + 1L
    one <- m[[i, j]]
    if (is.na(one)) {
      next
    }
    right <- j
    while (right < nc && m[[i, right + 1L]] %in% one) {
      right <- right + 1L
    }
    down <- i
    while (down < nr && all(m[down + 1L, j:right] %in% one)) {
      down <- down + 1L
    }
    m[i:down, j:right] <- NA
    if (right > j || down > i) {
      out[[length(out) + 1L]] <- list(
        rows = i:down,
        cols = j:right,
        split = !is.null(keep) && !all(keep[seq_len(down - i) + i - 1L])
      )
    }
  }
  out
}

# Style of a merged cell: that of its first cell, with the borders of the
# cells at its other sides.
.merged_node <- function(first, right, bottom, top = first) {
  side <- list(top = top, right = right, bottom = bottom)
  for (s in names(side)) {
    parts <- paste("border", s, c("style", "width", "color"), sep = "_")
    border <- S7::props(side[[s]], parts)
    first <- do.call(S7::set_props, c(list(first), border))
  }
  first
}

# TRUE for the cells whose text runs over several visible columns.
.over_columns <- function(grid, cols) {
  out <- matrix(FALSE, nrow(grid), ncol(grid))
  seen <- which(vapply(
    colnames(grid),
    \(nm) !is_col_spec(cols[[nm]]) || !isFALSE(cols[[nm]]@visible),
    NA
  ))
  id <- unclass(grid)[, seen, drop = FALSE]
  for (one in .merged_cells(attr(grid, "nodes"), id, rep(TRUE, nrow(id)))) {
    if (length(one$cols) > 1L) {
      out[one$rows, seen[one$cols]] <- TRUE
    }
  }
  out
}

# Does the style draw on the text itself, not only set its letters?
.marks_text <- function(node) {
  isTRUE(node@underline) || isTRUE(node@strike) || !is.na(node@highlight)
}

.without_marks <- function(node) {
  S7::set_props(
    node,
    underline = NA,
    strike = NA,
    highlight = NA_character_
  )
}

# The runs of a cell with the underline, strike and highlight of `node` on
# its words, and none on the padding at the ends of a line.
.mark_runs <- function(ast, text, node) {
  runs <- if (is.null(ast)) {
    peeled <- .fn_peel(text)
    c(
      .plain_runs_with_newlines(peeled$base),
      if (peeled$has) {
        note <- list(type = "plain", text = peeled$marker)
        list(list(type = "sup", children = list(note)))
      }
    )
  } else {
    ast@runs
  }
  mark <- style_node(
    underline = node@underline,
    strike = node@strike,
    highlight = node@highlight
  )
  leaf <- vapply(runs, \(r) length(r$children) == 0L && r$type == "plain", NA)
  # A line starts or ends at a break, at the cell's edge and at its marker.
  line_end <- c(
    TRUE,
    vapply(runs, \(r) r$type %in% c("newline", "sup"), NA),
    TRUE
  )
  out <- list()
  for (k in seq_along(runs)) {
    run <- runs[[k]]
    lead <- trail <- ""
    if (leaf[[k]]) {
      if (line_end[[k]]) {
        lead <- sub("[^\u00a0].*$", "", run$text)
        run$text <- substring(run$text, nchar(lead) + 1L)
      }
      if (line_end[[k + 2L]]) {
        core <- sub("\u00a0+$", "", run$text)
        trail <- substring(run$text, nchar(core) + 1L)
        run$text <- core
      }
    }
    pad <- \(x) if (nzchar(x)) list(list(type = "plain", text = x))
    keep <- run$type %in% c("newline", "sup") || (leaf[[k]] && run$text == "")
    out <- c(
      out,
      pad(lead),
      if (!keep) {
        list(list(type = "span", node = mark, children = list(run)))
      } else if (run$type != "plain") {
        list(run)
      },
      pad(trail)
    )
  }
  inline_ast(runs = out)
}

# Is the text of a cell turned on its side?
.is_turned <- function(node) {
  is_style_node(node) && node@rotate %in% c(90, 270)
}

# Length in points of a turned cell's longest line.
.turned_length_pt <- function(text, node, preset, bold = FALSE) {
  font <- .node_fonts(list(node), preset, bold)[[1L]]
  lines <- strsplit(.fn_width_text(text), "\n", fixed = TRUE)[[1L]]
  max(0, .text_width_em(lines, font$afm)) / 1000 * font$pt
}

# The row height that a turned cell needs: its text, and the space above
# and below it (2pt where unset, as in the PDF formats).
.turned_row_pt <- function(text, node, preset, bold = FALSE) {
  if (!is_preset_spec(preset)) {
    return(NA_real_)
  }
  pad <- .node_padding(node)[c("top", "bottom")]
  .turned_length_pt(text, node, preset, bold) +
    sum(ifelse(is.na(pad), 2, pad))
}

# The least height that a Word or RTF file gives a row, in points: without the
# padding of its cells, which Word adds to it. NA when the row needs none.
.word_row_height <- function(height, nodes, preset = NULL) {
  if (is.na(height)) {
    return(NA_real_)
  }
  base <- c(top = 0, bottom = 0)
  if (is_preset_spec(preset)) {
    base <- .cell_padding_sides(preset)[names(base)]
  }
  pads <- vapply(
    nodes,
    function(node) {
      pad <- .node_padding(node)[names(base)]
      pad <- ifelse(is.na(pad), base, pad)
      pad - c(0, .text_tail(node, preset) / 20)
    },
    base
  )
  height <- height - max(pads["top", ]) - max(pads["bottom", ])
  if (height > 0) height else NA_real_
}

# The least height of a row of labels (`.label_runs()`), NA when none is
# turned.
.label_row_height <- function(runs, preset) {
  need <- vapply(
    runs,
    function(run) {
      if (.is_turned(run$node) && run$down == 1L) {
        text <- if (is.null(run$ast)) {
          run$col
        } else {
          .ast_flatten_text(run$ast)
        }
        .turned_row_pt(text, run$node, preset, bold = TRUE)
      } else {
        NA_real_
      }
    },
    0
  )
  if (all(is.na(need))) {
    return(NA_real_)
  }
  .word_row_height(
    max(need, na.rm = TRUE),
    lapply(runs, `[[`, "node"),
    preset
  )
}

# Word and RTF align turned text along its own direction. `halign` and
# `valign` always mean the page, so swap them for those two.
.turned_align <- function(node, halign, valign) {
  if (!.is_turned(node)) {
    return(list(halign = halign, valign = valign))
  }
  h <- match(halign, c("left", "center", "right"), nomatch = 1L)
  v <- match(valign, c("top", "middle", "bottom"), nomatch = 1L)
  if (node@rotate == 90) {
    v <- 4L - v
  } else {
    h <- 4L - h
  }
  list(
    halign = c("left", "center", "right")[[v]],
    valign = c("top", "middle", "bottom")[[h]]
  )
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
