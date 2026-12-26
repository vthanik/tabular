# engine_footnotes.R — auto-numbered footnote resolution.
#
# `footnote()` records (text, id, symbol, location) on
# `tabular_spec@footnote_refs`. The engine assigns markers ONCE, at the
# spec level, in reading order, deduped by id, so the marker at the
# anchor is byte-identical across every backend and every page. The
# registry is then threaded (immutable) into each per-subgroup grid
# resolve, where the marker is STAMPED at locally-resolved cells:
# global identity, local placement.
#
# Two injection surfaces, dictated by the render pipeline:
#   * body cells render from the flat `cells_text` matrix AFTER decimal
#     alignment, so a marker is appended as a private-use sentinel
#     (`.fn_sentinel`) at the cell end -- never disturbing the decimal
#     pad -- and expanded by each backend's `*_escape_cell`.
#   * column labels / titles render from the inline AST, so a marker is
#     a native `sup` run appended to the relevant `inline_ast`.
#
# Reading order is a (surface, subgroup, row, col) ladder; body anchors
# are subgroup-major (a note whose cells live only in a later subgroup
# is lettered after earlier ones), which is why `.engine_footnotes_assign`
# consumes the already-split `groups`.

# ---------------------------------------------------------------------
# Marker generators
# ---------------------------------------------------------------------

# Bijective base-26: 1 -> a, 26 -> z, 27 -> aa, 28 -> ab, ...
#' @noRd
.fn_marker_letters <- function(i) {
  out <- character(0L)
  repeat {
    i <- i - 1L
    out <- c(letters[(i %% 26L) + 1L], out)
    i <- i %/% 26L
    if (i == 0L) break
  }
  paste0(out, collapse = "")
}

#' @noRd
.fn_marker_numbers <- function(i) as.character(i)

# Leslie Lamport's standard LaTeX `\fnsymbol` sequence: asterisk,
# dagger, double-dagger, section, paragraph, double-vertical-bar
# (verified against The LaTeX Companion, 3rd ed., Table 3.7). After
# the six base glyphs the symbol is duplicated (`**`, daggerdagger,
# ...), so a marker is never silently reused once the set is exhausted.
#' @noRd
.fn_marker_symbols <- function(i) {
  sym <- c("*", "\u2020", "\u2021", "\u00a7", "\u00b6", "\u2016")
  base <- sym[((i - 1L) %% length(sym)) + 1L]
  strrep(base, ((i - 1L) %/% length(sym)) + 1L)
}

#' @noRd
.fn_marker <- function(i, scheme) {
  switch(
    scheme,
    letters = .fn_marker_letters(i),
    numbers = .fn_marker_numbers(i),
    symbols = .fn_marker_symbols(i),
    .fn_marker_letters(i)
  )
}

# ---------------------------------------------------------------------
# Registry: id -> marker, assigned once in reading order
# ---------------------------------------------------------------------

#' @noRd
.fn_registry_seed <- function() {
  list(
    seq = 0L,
    used = character(0L),
    markers = list(),
    order = character(0L)
  )
}

# Assign a marker to `id` (idempotent: dedup by id). A user-pinned
# `symbol` is used verbatim AND reserved so the auto-allocator skips it.
#' @noRd
.fn_assign <- function(reg, id, symbol, scheme) {
  if (!is.null(reg$markers[[id]])) {
    return(reg)
  }
  if (!is.null(symbol)) {
    m <- symbol
  } else {
    repeat {
      reg$seq <- reg$seq + 1L
      m <- .fn_marker(reg$seq, scheme)
      if (!m %in% reg$used) break
    }
  }
  reg$markers[[id]] <- m
  reg$used <- c(reg$used, m)
  reg$order <- c(reg$order, id)
  reg
}

# ---------------------------------------------------------------------
# Sentinel (body-cell marker carrier through cells_text -> backend)
# ---------------------------------------------------------------------

# Private-use delimiters: cannot appear in user data, survive width
# measurement, and are split out by each backend before escaping.
.FN_OPEN <- "\uE000"
.FN_CLOSE <- "\uE001"

#' @noRd
.fn_sentinel <- function(markers) {
  paste0(.FN_OPEN, paste0(markers, collapse = ","), .FN_CLOSE)
}

# Substitute the sentinel with its bare marker glyph(s) so column-width
# measurement reserves room for the rendered superscript.
#' @noRd
.fn_width_text <- function(x) {
  gsub(paste0(.FN_OPEN, "(.*?)", .FN_CLOSE), "\\1", x, perl = TRUE)
}

# Vectorized: peel the trailing marker sentinel off each element. Returns
# the base text, the marker payload (NA where absent), and a `has` mask.
# Each backend's body `*_escape_cell` calls this, escapes the base as
# usual, and re-attaches the marker as its native superscript markup.
#' @noRd
.fn_peel <- function(text) {
  marker <- rep(NA_character_, length(text))
  has <- grepl(.FN_OPEN, text, fixed = TRUE)
  if (any(has)) {
    marker[has] <- sub(
      paste0("^.*", .FN_OPEN, "(.*)", .FN_CLOSE, "$"),
      "\\1",
      text[has]
    )
    text[has] <- sub(paste0(.FN_OPEN, ".*", .FN_CLOSE, "$"), "", text[has])
  }
  list(base = text, marker = marker, has = has)
}

# ---------------------------------------------------------------------
# Reading-order key
# ---------------------------------------------------------------------

#' @noRd
.fn_keystr <- function(key) {
  sprintf("%03d|%06d|%08d|%06d", key[[1L]], key[[2L]], key[[3L]], key[[4L]])
}

# Rows of the data that carry the text of a group: the first row under a
# heading, and a one-row group printed on a single line. `level` is the
# depth of the heading.
#' @noRd
.fn_group_rows <- function(loc, plan, source) {
  take <- function(col, rows) {
    if (is.null(loc$j) || col %in% loc$j) {
      intersect(rows, .resolve_layer_rows(loc, source))
    }
  }
  heads <- lapply(plan$bands, \(b) take(b$group_col, b$transitions))
  alone <- Filter(Negate(is.null), plan$singleton_meta)
  list(
    heads = heads,
    alone = unlist(lapply(alone, \(m) take(m$group_col, m$data_idx)))
  )
}

# The heading plan of one subgroup, before pages exist.
#' @noRd
.fn_group_plan <- function(spec) {
  fmt <- engine_format(spec)
  engine_group_display(
    cells_text = fmt$cells_text,
    cells_ast = fmt$cells_ast,
    cells_style = NULL,
    cols = .cols_by_name(spec@cols, names(spec@data)),
    row_groups = spec@row_groups,
    data = spec@data,
    subgroup_hide_cols = .subgroup_auto_hide_cols(spec)
  )$header_row_plan
}

# Find what one note marks. Returns the location with everything filled in
# that only the finished spec knows (the first visible column, the title
# line, the spanners) and `key`, its place in reading order: the block it
# sits in, subgroup, row, column. `key` is NULL when nothing is marked,
# and `hidden` then names a hidden column that was asked for.
#' @noRd
.fn_resolve <- function(loc, spec, groups, visible_cols, call) {
  col_names <- names(spec@data)
  found <- function(...) list(location = loc, key = c(...))
  if (identical(loc$surface, "title")) {
    loc$i <- loc$i %||% length(spec@titles)
    return(if (all(loc$i > 0L)) found(1L, 0L, min(loc$i), 0L) else list())
  }
  if (identical(loc$surface, "headers")) {
    if (is.null(loc$level) && is.null(loc$labels)) {
      loc$level <- 1L
    }
    headers <- engine_headers(spec)
    target <- .header_targets(loc, spec, headers, call)
    n_rows <- length(target$cols)
    .check_header_target(target, style_node(), n_rows, call)
    if (.is_imported(spec)) {
      target <- .whole_header_cells(target, headers, spec@imported$header)
    }
    labels <- target$cols[[n_rows]]
    loc$bands <- target$bands
    loc$j <- intersect(labels, visible_cols)
    row <- c(rep(n_rows, length(loc$j)), headers$depth[loc$bands])
    col <- c(match(loc$j, col_names), headers$col_start[loc$bands])
    if (length(row) == 0L) {
      return(list(hidden = labels))
    }
    first <- order(row, col)[[1L]]
    return(found(2L, 0L, row[[first]], col[[first]]))
  }
  if (identical(loc$surface, "body")) {
    asked <- loc$j
    loc$j <- intersect(asked %||% utils::head(visible_cols, 1L), visible_cols)
    if (length(loc$j) == 0L) {
      return(list(hidden = asked))
    }
  }
  # A heading comes before the first cell of its row.
  n_heads <- if (is.null(spec@row_groups)) 0L else length(spec@row_groups@by)
  for (gi in seq_along(groups)) {
    sub <- groups[[gi]]$spec
    source <- .spec_source(sub)
    if (identical(loc$surface, "subgroup_labels")) {
      first <- utils::head(source$rows, 1L)
      if (
        !is.null(groups[[gi]]$runtime) &&
          (is.null(loc$i) || any(first %in% loc$i))
      ) {
        return(found(3L, gi, 0L, 0L))
      }
      next
    }
    if (identical(loc$surface, "group_headers")) {
      hit <- .fn_group_rows(loc, .fn_group_plan(sub), source)
      rows <- c(unlist(hit$heads), hit$alone)
      level <- c(
        rep(seq_along(hit$heads), lengths(hit$heads)),
        rep(1L, length(hit$alone))
      )
      if (length(rows) > 0L) {
        first <- order(rows, level)[[1L]]
        return(found(3L, gi, rows[[first]], level[[first]]))
      }
      next
    }
    rows <- .resolve_layer_rows(loc, source)
    if (length(rows) > 0L) {
      col <- min(match(loc$j, col_names))
      return(found(3L, gi, min(rows), n_heads + col))
    }
  }
  list()
}

# ---------------------------------------------------------------------
# Spec-level marker assignment
# ---------------------------------------------------------------------

# Assign every footnote marker once, in reading order, and assemble the
# marked-footnote block. Notes with the same text share a marker. Returns
# NULL when the spec carries no footnotes (every downstream helper is then
# a no-op).
#' @noRd
.engine_footnotes_assign <- function(
  spec,
  groups,
  call = rlang::caller_env()
) {
  refs <- spec@footnote_refs
  if (length(refs) == 0L) {
    return(NULL)
  }
  ps <- .effective_preset(spec)
  scheme <- if (is_preset_spec(ps)) ps@footnote_markers else "letters"
  label_tmpl <- if (is_preset_spec(ps)) ps@footnote_label else "{m}"
  col_names <- names(spec@data)
  visible_cols <- col_names[.visible_col_indices(spec, col_names)]
  # Numbering follows the rows as the reader sees them, so sort first.
  groups <- lapply(groups, function(g) {
    g$spec <- engine_sort(g$spec)
    g
  })

  enriched <- list()
  for (r in refs) {
    hit <- .fn_resolve(r$location, spec, groups, visible_cols, call)
    if (is.null(hit$key)) {
      cli::cli_warn(
        c(
          "Footnote {.val {(.strip_inline_marker(r$text))}} marks nothing and is dropped.",
          "i" = if (length(hit$hidden) > 0L) {
            "Column {.val {hit$hidden}} is hidden."
          } else {
            "Check {.arg rows}, {.arg cols} and {.arg part}."
          }
        ),
        class = "tabular_warning_input",
        call = call
      )
      next
    }
    enriched[[length(enriched) + 1L]] <- c(
      list(text = r$text, id = as.character(r$text), symbol = r$symbol),
      hit
    )
  }
  if (length(enriched) == 0L) {
    return(NULL)
  }

  keystr <- vapply(enriched, function(e) .fn_keystr(e$key), character(1L))
  reg <- .fn_registry_seed()
  # Symbols the user picked are taken from the start, so an automatic
  # marker never repeats one, wherever it falls in reading order.
  picked <- list()
  for (e in enriched) {
    picked[[e$id]] <- picked[[e$id]] %||% e$symbol
  }
  reg$used <- unique(unlist(picked, use.names = FALSE))
  for (e in enriched[order(keystr)]) {
    reg <- .fn_assign(reg, e$id, picked[[e$id]], scheme)
  }
  for (i in seq_along(enriched)) {
    enriched[[i]]$marker <- reg$markers[[enriched[[i]]$id]]
  }

  block <- lapply(reg$order, function(id) {
    text <- Find(\(e) identical(e$id, id), enriched)$text
    .fn_block_line(label_tmpl, reg$markers[[id]], text)
  })
  list(refs = enriched, markers = reg$markers, block_ast = block)
}

# The markers of the notes on one surface that `keep` accepts.
#' @noRd
.fn_refs <- function(registry, surface) {
  Filter(\(e) identical(e$location$surface, surface), registry$refs)
}

# Compose one marked-footnote line: the label (with `{m}` replaced by
# the marker) + a space + the footnote text, as a single inline_ast.
#' @noRd
.fn_block_line <- function(label_tmpl, marker, text) {
  label_str <- gsub("{m}", marker, label_tmpl, fixed = TRUE)
  runs <- c(
    .parse_inline(label_str)@runs,
    list(list(type = "plain", text = " ")),
    .parse_inline(text)@runs
  )
  inline_ast(runs = runs)
}

# ---------------------------------------------------------------------
# Injection (per single grid)
# ---------------------------------------------------------------------

# Append the marker sentinel to every body cell the footnotes mark,
# resolving rows against THIS (sub)grid. Runs after engine_decimal so the
# sentinel sits past the padded field and alignment is untouched. `plan`
# is the heading plan: a one-row group prints on its data row.
#' @noRd
.engine_footnotes_mark_body <- function(
  cells_text,
  registry,
  source,
  col_names,
  plan = NULL
) {
  marks <- list()
  add <- function(rows, cols, marker) {
    for (key in as.vector(outer(rows, cols, paste, sep = "|"))) {
      marks[[key]] <<- c(marks[[key]], marker)
    }
  }
  for (e in .fn_refs(registry, "group_headers")) {
    alone <- .fn_group_rows(e$location, plan, source)$alone
    add(alone, match(plan$host_col, col_names), e$marker)
  }
  for (e in .fn_refs(registry, "body")) {
    rows <- .resolve_layer_rows(e$location, source)
    add(rows, .resolve_layer_cols(e$location, col_names), e$marker)
  }
  for (key in names(marks)) {
    at <- as.integer(strsplit(key, "|", fixed = TRUE)[[1L]])
    cells_text[at[[1L]], at[[2L]]] <- .fn_append(
      cells_text[at[[1L]], at[[2L]]],
      marks[[key]]
    )
  }
  cells_text
}

#' @noRd
.fn_append <- function(text, markers) {
  paste0(if (!is.na(text)) text, .fn_sentinel(markers))
}

# Append markers to the headings of the groups they aim at.
#' @noRd
.engine_footnotes_mark_groups <- function(plan, registry, source) {
  refs <- .fn_refs(registry, "group_headers")
  for (b in seq_along(plan$bands)) {
    marks <- list()
    for (e in refs) {
      for (r in .fn_group_rows(e$location, plan, source)$heads[[b]]) {
        key <- as.character(r)
        marks[[key]] <- c(marks[[key]], e$marker)
      }
    }
    for (key in names(marks)) {
      r <- as.integer(key)
      text <- .fn_append(plan$bands[[b]]$group_values[[r]], marks[[key]])
      plan$bands[[b]]$group_values[[r]] <- text
      ast <- plan$bands[[b]]$group_asts[r]
      plan$bands[[b]]$group_asts[r] <- .weave_rich_cells(ast, text)
    }
  }
  plan
}

# Append markers to the spanners they aim at.
#' @noRd
.engine_footnotes_mark_bands <- function(headers, registry) {
  marks <- list()
  for (e in .fn_refs(registry, "headers")) {
    for (k in as.character(e$location$bands)) {
      marks[[k]] <- c(marks[[k]], e$marker)
    }
  }
  for (k in names(marks)) {
    r <- as.integer(k)
    headers$label[[r]] <- .fn_append(headers$label[[r]], marks[[k]])
    if (!is.null(headers$ast)) {
      note <- paste(marks[[k]], collapse = ",")
      headers$ast[[r]] <- .fn_append_sup(headers$ast[[r]], note)
    }
  }
  headers
}

# Markers for the banner of one subgroup, whose first row came from input
# row `first`.
#' @noRd
.engine_footnotes_mark_banner <- function(ast, registry, first) {
  for (e in .fn_refs(registry, "subgroup_labels")) {
    i <- e$location$i
    if (is.null(i) || any(first %in% i)) {
      ast <- .fn_append_sup(ast, e$marker)
    }
  }
  ast
}

# Append a native superscript run to every column label / title line
# the footnotes anchor to. These surfaces never pass through
# engine_decimal, so order is unconstrained.
#' @noRd
.engine_footnotes_mark_ast <- function(
  col_labels_ast,
  titles_ast,
  registry
) {
  if (is.null(registry)) {
    return(list(col_labels_ast = col_labels_ast, titles_ast = titles_ast))
  }
  for (e in .fn_refs(registry, "headers")) {
    for (nm in e$location$j) {
      col_labels_ast[[nm]] <- .fn_append_sup(col_labels_ast[[nm]], e$marker)
    }
  }
  if (length(titles_ast) > 0L) {
    for (e in .fn_refs(registry, "title")) {
      for (i in e$location$i) {
        titles_ast[[i]] <- .fn_append_sup(titles_ast[[i]], e$marker)
      }
    }
  }
  list(col_labels_ast = col_labels_ast, titles_ast = titles_ast)
}

#' @noRd
.fn_append_sup <- function(ast, marker) {
  sup_run <- list(
    type = "sup",
    children = list(list(type = "plain", text = marker))
  )
  if (is_inline_ast(ast)) {
    return(inline_ast(runs = c(ast@runs, list(sup_run))))
  }
  inline_ast(runs = list(sup_run))
}

# Append the assembled marked-footnote block after any manual footnote
# lines. Identical for every subgroup, so the first-subgroup-only grid
# merge carries it correctly with no merge-side change.
#' @noRd
.engine_footnotes_append_block <- function(footnotes_ast, registry) {
  if (is.null(registry) || length(registry$block_ast) == 0L) {
    return(footnotes_ast)
  }
  c(footnotes_ast, registry$block_ast)
}
