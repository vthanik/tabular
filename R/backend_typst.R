# backend_typst.R — Typst backend using the native `#table` element.
# Consumes a resolved `tabular_grid` and writes a self-contained UTF-8
# `.typ` document that compiles standalone via `typst compile` (or
# `quarto typst compile`; Quarto >= 1.4 bundles the typst binary).
# Typst >= 0.11 is the floor — every construct below exists there.
#
# Why native `#table`. Typst's built-in table gives regulatory-grade
# tables everything the LaTeX backend gets from tabularray, natively:
#
# * **Repeating chrome** via `table.header(repeat: true)` /
#   `table.footer(repeat: true)` — titles, header bands, and footnotes
#   replay on every physical page while typst paginates the body.
# * **Per-cell colspan** via `table.cell(colspan: N)` for header
#   bands, group-header rows, and the subgroup banner.
# * **Scoped rules** via `table.hline(start:, end:)` and
#   `table.vline(x:, start:, end:)` — declarative, pagination-aware.
# * **Per-cell fills and strokes** via `table.cell(fill:, stroke:)` —
#   body, group and header cells keep the borders and fills set on them.
# * **Page chrome** via `#set page(header:, footer:)` with
#   `context counter(page)` for `{page}` / `{npages}` tokens.
#
# Output layout — ONE `#table` per (subgroup x panel) group, with
# `#pagebreak()` between groups. Typst paginates the body natively; the
# title block rides the repeating `table.header` (one full-span cell) and
# the footnotes ride `table.footer`. This mirrors the LaTeX backend's
# longtblr model (one environment per group, head/foot templates).
#
# Keep-with-next: typst's `#table` has no per-row no-break terminator
# (longtblr `\\*`, RTF `\keepn`, DOCX `keepNext`), so the engine's keep
# mask is enforced through a hidden 0pt first column instead — each
# keep run carries one `table.cell(rowspan: L, breakable: false)[]`
# there, which typst refuses to split across pages. The column exists
# only when the mask has a TRUE (see `.typst_keep_leads`).
#
# KNOWN DEVIATIONS from the LaTeX backend (documented, by design):
#
# * **Spanner underline trim is inset-based.** The band underline is a
#   `#line(length: 100%)` inside the spanning cell, so it is trimmed by
#   the cell's horizontal inset at BOTH ends (HTML's inset-gradient
#   tier); LaTeX keeps outer edges flush via cmidrule `leftpos`/`rightpos`.
#
# Inline ASTs (cell text, titles, footnotes, col labels) render through
# `.render_typst_inline()` — a recursive walker over `inline_ast@runs`:
#
#   plain    -> escaped text (typst markup specials backslash-escaped)
#   bold     -> #text(weight: "bold")[...]
#   italic   -> #text(style: "italic")[...]
#               (`#strong` and `#emph` add to the weight and toggle the
#               slant of whatever is inside, so nested text could not
#               switch them off)
#   sup      -> #super[...]
#   sub      -> #sub[...]
#   code     -> #raw("...")          (flattened text; typst raw font)
#   link     -> #link("url")[...]
#   span     -> children only        (parity with the LaTeX renderer)
#   newline  -> ` \ `                (typst linebreak)

# ---------------------------------------------------------------------
# Backend entry — receives the resolved grid + a writable file path
# ---------------------------------------------------------------------

# Render `grid` to a self-contained UTF-8 .typ file. Called by
# `emit()` via the backend registry. Returns the file path
# invisibly.
backend_typst <- function(grid, file) {
  grids <- .as_grids(grid)
  docs <- lapply(grids, function(g) {
    if (.is_figure_grid(g)) {
      .render_typst_figure(g, file)
    } else {
      .render_typst_doc(g)
    }
  })
  lines <- if (length(docs) == 1L) docs[[1L]] else .typst_stack(docs)
  .write_cell_images(grids, file, ".typ")
  lines <- append(lines, .typst_double_definition(lines), after = 2L)
  writeLines(lines, file, useBytes = FALSE)
  invisible(file)
}

# ---------------------------------------------------------------------
# Document shell + page composition
# ---------------------------------------------------------------------

# Several documents in one. Each keeps its own page setup and text settings
# inside a block of its own, and a `#set page` starts a new page. The first
# two lines are the same comment in every document.
.typst_stack <- function(docs) {
  blocks <- lapply(docs, \(lines) c("#[", lines[-(1:2)], "]"))
  c(docs[[1L]][1:2], unlist(blocks, use.names = FALSE))
}

# Compose the full Typst document: prelude (`#set` rules) + per-panel
# table blocks. Returns a character vector of lines ready for
# `writeLines()`. Pure — no I/O.
.render_typst_doc <- function(grid) {
  pages <- grid@pages
  total <- length(pages)
  meta <- grid@metadata
  cs <- meta$chrome_style %||% chrome_style()

  prelude <- .typst_prelude(
    preset = meta$preset,
    pagehead_ast = meta$pagehead_ast,
    pagefoot_ast = meta$pagefoot_ast,
    cs = cs,
    continuation = if (total > 0L) grid@pages[[1L]]$continuation,
    # Typst gives a rule no height, and Word does. That below the table comes
    # off the page when no notes under it make room for it.
    spare = if (!.typst_notes_repeat(meta)) {
      .rule_pt(meta$body_borders$outer_bottom)
    } else {
      0
    }
  )

  if (!.grid_has_columns(grid)) {
    return(c(prelude, .render_typst_empty(grid)))
  }

  # No long-table warning here: the LaTeX backend warns because
  # tabularray re-measures the whole buffered body (super-linear compile
  # cost); typst's layout engine has no such pathology.

  panels <- .group_pages_into_panels(pages)
  body <- list()
  for (k in seq_along(panels)) {
    if (k > 1L) {
      body[[length(body) + 1L]] <- "#pagebreak()"
    }
    body[[length(body) + 1L]] <- .render_typst_panel(panels[[k]], meta, cs)
  }
  c(prelude, unlist(body, use.names = FALSE))
}

# ---------------------------------------------------------------------
# Figure rendering (metadata$content_type == "figure")
# ---------------------------------------------------------------------

# Compose a figure document: the same prelude (page chrome) as a table,
# then one page per plot with the title block, the `#image()` of an
# image SIDECAR written next to the `.typ`, and the footnote block.
# `#v(1fr)` glue around the image carries valign (it absorbs whatever
# slack remains, so the figure can never overflow the page — the same
# rationale as the LaTeX backend's `\vfill`); `#align()` carries halign.
# `#pagebreak()` separates pages. Writes the sidecars as a side effect
# (the PDF compile resolves them source-relative; a `.typ` emit keeps
# them next to the file).
.render_typst_figure <- function(grid, file) {
  meta <- grid@metadata
  pages <- grid@pages
  cs <- meta$chrome_style %||% chrome_style()
  prelude <- .typst_prelude(
    preset = meta$preset,
    pagehead_ast = meta$pagehead_ast,
    pagefoot_ast = meta$pagefoot_ast,
    cs = cs
  )

  stem <- tools::file_path_sans_ext(basename(file))
  out_dir <- dirname(file)
  sidecars <- character(0)

  blank_line <- .typst_blank_line(meta$preset)
  pad_above_title <- .chrome_blank_count(
    cs,
    "title",
    "above",
    .meta_gap(meta, "above_title", 1L)
  )
  pad_title_to_body <- .chrome_blank_count(
    cs,
    "title",
    "below",
    .meta_gap(meta, "title_to_body", 1L)
  )
  pad_body_to_foot <- .chrome_blank_count(
    cs,
    "footer",
    "above",
    .meta_gap(meta, "body_to_footnote", 0L)
  )

  body <- list()
  for (i in seq_along(pages)) {
    pg <- pages[[i]]
    if (i > 1L) {
      body[[length(body) + 1L]] <- "#pagebreak()"
    }
    sidecar_name <- .figure_sidecar_name(stem, i, pg, meta)
    writeBin(pg$image_bytes, file.path(out_dir, sidecar_name))
    sidecars <- c(sidecars, file.path(out_dir, sidecar_name))
    title_block <- .typst_title_block(
      pg$titles_ast,
      preset = meta$preset,
      cs = cs
    )
    title_part <- if (length(title_block) > 0L) {
      c(
        rep(blank_line, pad_above_title),
        title_block,
        rep(blank_line, pad_title_to_body)
      )
    } else {
      character()
    }
    foot_block <- .typst_footnote_block(
      pg$footnotes_ast,
      preset = meta$preset,
      cs = cs
    )
    foot_part <- if (length(foot_block) > 0L) {
      c(rep(blank_line, pad_body_to_foot), foot_block)
    } else {
      character()
    }
    body[[length(body) + 1L]] <- c(
      title_part,
      .typst_figure_image_block(pg, sidecar_name),
      foot_part
    )
  }

  .figure_inform_sidecars(out_dir, sidecars, ".typ")
  c(prelude, unlist(body, use.names = FALSE))
}

# One figure image placed in the page's body with `#v(1fr)` glue.
#
# valign maps to the glue around the image: top = image then #v(1fr)
# (image rides the top, footnotes pushed to the page bottom); middle =
# glue on both sides; bottom = #v(1fr) then image. halign rides
# `#align()`. `fit: "contain"` is the keepaspectratio safety net (the
# drawn dims already match the image aspect). Fractional glue absorbs
# whatever slack remains, so the figure can never overflow the page.
.typst_figure_image_block <- function(pg, sidecar_name) {
  place <- pg$place %||% list(halign = "center", valign = "middle")
  halign <- .typst_halign(place$halign %||% "center")
  img <- sprintf(
    "#align(%s)[#image(\"%s\", width: %sin, height: %sin, fit: \"contain\")]",
    halign,
    .typst_escape_str(sidecar_name),
    .typst_num(round(pg$draw_w_in, 2L)),
    .typst_num(round(pg$draw_h_in, 2L))
  )
  switch(
    place$valign %||% "middle",
    top = c(img, "#v(1fr)"),
    bottom = c("#v(1fr)", img),
    c("#v(1fr)", img, "#v(1fr)")
  )
}

# Render the Typst skeleton for a spec whose grid has zero pages
# (empty data + no body content). Titles + footnotes still appear;
# the table block is replaced with a centred empty-state message so
# the reader sees the table exists but is empty.
.render_typst_empty <- function(grid) {
  meta <- grid@metadata
  cs <- meta$chrome_style %||% chrome_style()
  msg <- if (is.null(meta$empty_text_ast)) {
    .tabular_empty_text_default
  } else {
    .render_typst_inline(meta$empty_text_ast)
  }
  c(
    .typst_title_block(meta$titles_ast, preset = meta$preset, cs = cs),
    .typst_blank_line(meta$preset),
    sprintf("#align(center)[%s]", msg),
    .typst_blank_line(meta$preset),
    .typst_footnote_block(
      meta$footnotes_ast,
      preset = meta$preset,
      cs = cs
    )
  )
}

# Render one panel as ONE `#table`. The title block rides the repeating
# `table.header` (so it repeats on every physical page while typst
# paginates the body) and the footnotes ride `table.footer`;
# `#pagebreak()` between panels is emitted by the caller.
.render_typst_panel <- function(panel_pages, meta, cs) {
  first <- panel_pages[[1L]]

  # Default to "everything repeats" (the regulatory norm) when a grid
  # carries no repeat flags (e.g. a hand-built fixture).
  rep_titles <- meta$repeat_titles %||% TRUE
  rep_footnotes <- meta$repeat_footnotes %||% TRUE

  is_cont_panel <- isTRUE((first$panel_index %||% 1L) > 1L)
  continuation <- first$continuation %||% character()
  body <- .concat_panel_body(panel_pages)

  # Titles that must NOT repeat are emitted once before the table;
  # repeating titles ride the header block inside the table.
  pre_table <- character()
  titles_in_header <- isTRUE(rep_titles)
  if (!titles_in_header && length(meta$titles_ast) > 0L) {
    pad_top <- .chrome_blank_count(
      cs,
      "title",
      "above",
      .meta_gap(meta, "above_title", 1L)
    )
    pad_bottom <- .chrome_blank_count(
      cs,
      "title",
      "below",
      .meta_gap(meta, "title_to_body", 1L)
    )
    blank_line <- .typst_blank_line(meta$preset)
    pre_table <- c(
      rep(blank_line, pad_top),
      .typst_title_block(meta$titles_ast, preset = meta$preset, cs = cs),
      rep(blank_line, pad_bottom)
    )
  }

  tbl <- .render_typst_table(
    first,
    meta,
    cs,
    body = body,
    titles_in_header = titles_in_header,
    rep_footnotes = rep_footnotes,
    is_cont_panel = is_cont_panel,
    continuation = continuation
  )
  start <- if (length(continuation) > 0L && nzchar(continuation[[1L]])) {
    "#metadata(none)<tabular-start>"
  }
  c(pre_table, start, tbl)
}

# ---------------------------------------------------------------------
# Title + footnote blocks
# ---------------------------------------------------------------------

# Title block: each title line renders bold with the alignment cascade
# (`chrome_style$surfaces$title@halign` wins; else the preset title
# halign; default centre). Consecutive lines sharing one alignment join
# into a single `#align()[.. \ ..]` block so they stack at the normal
# line pitch (typst inserts block spacing BETWEEN `#align` blocks, so
# per-line blocks would read double-spaced; a mixed-alignment title
# gains that block gap only at the alignment changes).
.typst_title_block <- function(titles_ast, preset = NULL, cs = NULL) {
  if (length(titles_ast) == 0L) {
    return(character())
  }
  .typst_chrome_lines(
    titles_ast,
    cs,
    "title",
    default_halign = "center",
    bold = TRUE,
    ws_preserve = .preset_ws_preserve(preset)
  )
}

# Footnote block: each footnote line renders in the table's font size
# with the alignment cascade (`chrome_style$surfaces$footer`
# wins; else the preset footnote halign; default left). Same-alignment
# grouping as the title block.
.typst_footnote_block <- function(
  footnotes_ast,
  preset = NULL,
  cs = NULL
) {
  if (length(footnotes_ast) == 0L) {
    return(character())
  }
  lines <- .typst_chrome_lines(
    footnotes_ast,
    cs,
    "footer",
    default_halign = "left",
    bold = FALSE,
    ws_preserve = .preset_ws_preserve(preset)
  )
  # A little air keeps the rules off the letters.
  above <- .typst_rule_line(.chrome_border_at(cs, "footer_top"))
  below <- .typst_rule_line(.chrome_border_at(cs, "footer_bottom"))
  c(
    if (length(above) > 0L) c(above, "#v(2pt)"),
    lines,
    if (length(below) > 0L) c("#v(2pt)", below)
  )
}

# Shared title/footnote per-line renderer. Each line resolves its halign
# from its own style (falling back to
# `default_halign`), optionally wraps in bold unless the
# surface node explicitly sets `bold = FALSE`, threads the surface
# text props, and groups same-alignment runs via
# `.typst_aligned_lines()`.
.typst_chrome_lines <- function(
  ast,
  cs,
  surface,
  default_halign,
  bold,
  ws_preserve
) {
  n <- length(ast)
  rules <- lapply(seq_len(n), function(i) {
    lapply(.chrome_line_borders(cs, surface, i, n), .typst_rule_line)
  })
  pairs <- lapply(seq_len(n), \(i) .chrome_line_sides(cs, surface, i))
  is_pair <- \(side) identical(side$style, "double")
  sides <- lapply(pairs, \(p) {
    lapply(p[!vapply(p, is_pair, NA)], .typst_stroke)
  })
  pairs <- vapply(pairs, \(p) .typst_side_pairs(Filter(is_pair, p)), "")
  haligns <- character(n)
  bodies <- character(n)
  fills <- rep(NA_character_, n)
  insets <- rep(NA_character_, n)
  for (i in seq_len(n)) {
    surface_node <- .chrome_line_node(cs, surface, i)
    pad <- .node_padding(surface_node)
    if (!all(is.na(pad))) {
      pad[is.na(pad)] <- 0
      insets[[i]] <- .typst_inset(pad[c("top", "right", "bottom", "left")])
    }
    fills[[i]] <- .typst_fill(surface_node) %||% NA_character_
    haligns[[i]] <- .surface_halign(surface_node, default_halign)
    inner <- .typst_box_words(
      .render_typst_inline(ast[[i]], preserve = ws_preserve)
    )
    if (
      bold &&
        !(is_style_node(surface_node) && isTRUE(surface_node@bold == FALSE))
    ) {
      inner <- paste0("#text(weight: \"bold\")[", inner, "]")
    }
    bodies[[i]] <- .typst_wrap_text_props(inner, surface_node)
  }
  # A fill covers the full width, so lines that share one share a block. A
  # rule between two lines ends it, and so does padding.
  has <- \(side) vapply(rules, \(r) length(r[[side]]) > 0L, NA)
  padded <- !is.na(insets)
  part <- cumsum(
    has("top") | c(FALSE, has("bottom")[-n]) | padded | c(FALSE, padded[-n])
  )
  # A fill is drawn after the rule above it and would hide half of that rule,
  # so a filled line has its rules on the box itself.
  for (i in which(!is.na(fills))) {
    edges <- lapply(.chrome_line_borders(cs, surface, i, n), .typst_stroke)
    for (side in names(Filter(Negate(is.null), edges))) {
      if (!startsWith(edges[[side]], "tabular-double")) {
        sides[[i]][[side]] <- edges[[side]]
        rules[[i]][[side]] <- character()
      }
    }
  }
  beside <- vapply(sides, .typst_sides, "")
  runs <- rle(paste(part, fills, beside, pairs))
  ends <- cumsum(runs$lengths)
  unlist(Map(
    function(from, to) {
      lines <- .typst_aligned_lines(bodies[from:to], haligns[from:to])
      fill <- fills[[from]]
      box <- c(
        if (!is.na(fill)) paste("fill:", fill),
        if (padded[[from]]) paste("inset:", insets[[from]]),
        if (nzchar(beside[[from]])) paste("stroke:", beside[[from]])
      )
      if (length(box) > 0L) {
        lines <- c(
          sprintf("#block(width: 100%%, %s)[", paste(box, collapse = ", ")),
          lines,
          "]"
        )
      }
      if (nzchar(pairs[[from]])) {
        lines <- c(pairs[[from]], lines, "]]")
      }
      c(rules[[from]]$top, lines, rules[[to]]$bottom)
    },
    ends - runs$lengths + 1L,
    ends,
    USE.NAMES = FALSE
  ))
}

# Strokes named by side as a Typst dictionary, or "" when there are none.
.typst_sides <- function(strokes) {
  strokes <- Filter(Negate(is.null), strokes)
  if (length(strokes) == 0L) {
    return("")
  }
  paste0("(", paste0(names(strokes), ": ", strokes, collapse = ", "), ")")
}

# The start of two boxes, one a line width outside the edge and one inside it,
# that draw double side lines; `]]` closes them. The tile of
# `tabular-double()` starts at the page and misses the edge of a box.
.typst_side_pairs <- function(sides) {
  if (length(sides) == 0L) {
    return("")
  }
  one <- function(sign) {
    out <- lapply(sides, \(s) {
      paste0(sign, .typst_num(s$width %||% .tabular_rule_width), "pt")
    })
    line <- lapply(sides, \(s) {
      s$style <- "solid"
      .typst_stroke(s)
    })
    sprintf(
      "#block(width: 100%%, outset: %s, stroke: %s)[",
      .typst_sides(out),
      .typst_sides(line)
    )
  }
  paste0(one(""), one("-"))
}

# Group consecutive same-alignment lines into single `#align()` blocks
# joined by typst linebreaks, so a homogeneous block (the common case)
# stacks at the normal line pitch.
.typst_aligned_lines <- function(bodies, haligns) {
  runs <- .group_contiguous_runs(haligns)
  out <- character()
  cursor <- 1L
  for (run in runs) {
    idx <- seq.int(cursor, cursor + run$length - 1L)
    out <- c(
      out,
      sprintf(
        "#align(%s)[%s]",
        .typst_halign(run$value),
        paste(bodies[idx], collapse = " \\ ")
      )
    )
    cursor <- cursor + run$length
  }
  out
}

# One full-height blank line: vertical space equal to the body line
# pitch (font size x the shared baseline ratio). The typst analogue of
# the LaTeX `{\strut\par}` blank line.
.typst_blank_line <- function(preset) {
  sprintf("#v(%spt)", .typst_num(.typst_line_pt(preset)))
}

# Body line pitch in points.
.typst_line_pt <- function(preset) {
  size <- if (is_preset_spec(preset)) {
    as.numeric(.effective_font_size(preset))
  } else {
    NA_real_
  }
  if (length(size) != 1L || !is.finite(size)) {
    size <- .latex_default_class_pt
  }
  round(size * .line_ratio(.effective_font_family(preset)), 2L)
}

# ---------------------------------------------------------------------
# Table assembly: the #table element
# ---------------------------------------------------------------------

# Render one panel's table as a `#table(...)` block. Typst paginates the
# body natively and replays `table.header` on every page.
.render_typst_table <- function(
  page,
  meta,
  cs = NULL,
  body = NULL,
  titles_in_header = TRUE,
  rep_footnotes = TRUE,
  is_cont_panel = FALSE,
  continuation = character()
) {
  col_names_vis <- page$col_names
  cols <- meta$cols %||% list()
  n_cols <- length(col_names_vis)

  src <- body %||%
    list(
      cells_text = page$cells_text,
      cells_ast = page$cells_ast,
      cells_style = page$cells_style,
      cells_indent = page$cells_indent,
      is_header_row = page$is_header_row,
      is_blank_row = page$is_blank_row,
      host_col = page$host_col,
      keep_with_next = page$keep_with_next
    )

  # Discardable group separators: plain blank rows become `row-gutter`
  # entries, which typst DISCARDS when its page break lands at that
  # boundary — a real blank row would sit as a stray gap above the
  # repeated closing rule at every page bottom (RTF/DOCX parity: Word
  # swallows the blank into the margin). Mid-page the gutter renders
  # at the blank row's exact height. Skipped when rules run through
  # the body interior (`.separator_gap_convertible()`), where the
  # blank row is part of the ruled grid.
  gap_before <- integer(0)
  if (
    !isTRUE(page$is_empty_page) &&
      .separator_gap_convertible(meta$body_borders)
  ) {
    sep <- .drop_blank_separators(src)
    src <- sep$src
    gap_before <- sep$gap_before
  }

  # Per-page BigN: one table per subgroup, so read that subgroup's
  # SUFFIXED bands + leaf labels from the page descriptor via the shared
  # resolver. Inert (global metadata) without big_n.
  page_hdr <- .page_header_for_render(meta, page)

  # The engine's keep mask is enforced through a hidden 0pt first
  # column: each keep run carries a `table.cell(rowspan: L,
  # breakable: false)[]` in that column, which typst refuses to split
  # across pages — the native-pagination analogue of longtblr's `\\*`
  # / RTF's `\keepn`. The column only exists when the mask has at
  # least one TRUE, so keep-free tables emit unchanged.
  hidden_col <- !isTRUE(page$is_empty_page) &&
    is.logical(src$keep_with_next) &&
    any(src$keep_with_next %in% TRUE)
  row_lead <- if (hidden_col) "[], " else ""

  header_block <- .typst_header_block(
    page = page,
    meta = meta,
    cs = cs,
    page_headers = page_hdr$headers,
    page_col_labels_ast = page_hdr$col_labels_ast,
    col_names_vis = col_names_vis,
    cols = cols,
    titles_in_header = titles_in_header,
    is_cont_panel = is_cont_panel,
    continuation = continuation,
    row_lead = row_lead,
    cells_style = src$cells_style,
    first_is_data = !isTRUE(page$is_empty_page) &&
      !isTRUE(src$is_header_row[1L])
  )

  body_rows <- if (isTRUE(page$is_empty_page)) {
    # Zero-row page: the body is ONE full-span, horizontally centred
    # message row, so the empty page renders as a normal short table.
    .typst_empty_message_row(meta, n_cols)
  } else {
    .render_typst_body_rows(
      src$cells_text,
      cells_ast = src$cells_ast,
      col_names_vis = col_names_vis,
      cells_style = src$cells_style,
      cells_indent = src$cells_indent,
      is_header_row = src$is_header_row,
      is_blank_row = src$is_blank_row,
      cols = cols,
      preset = meta$preset,
      body_valign = .typst_valign("top"),
      rows_triple = if (is.list(meta$body_borders)) {
        meta$body_borders$rows
      } else {
        NULL
      },
      keep_with_next = if (hidden_col) src$keep_with_next else NULL
    )
  }

  # Body bottom closer (the SSOT bottomrule / an explicit outer_bottom
  # border): a positional hline after the last body row. As the last
  # thing before the end of the table, or before its repeated footer,
  # typst draws it at the end of every page (parity with tabularray's
  # hline{nrow + 1}).
  bottom_rule <- character()
  if (
    is.list(meta$body_borders) && !is.null(meta$body_borders$outer_bottom)
  ) {
    stroke <- .typst_stroke(meta$body_borders$outer_bottom)
    if (!is.null(stroke)) {
      bottom_rule <- sprintf("  table.hline(stroke: %s),", stroke)
    }
  }

  vlines <- .typst_vline_directives(
    meta$body_borders,
    n_cols = n_cols,
    n_title_rows = header_block$n_title_rows,
    n_header_rows = header_block$n_rows,
    nrow_body = body_rows$n_rows,
    x_offset = if (hidden_col) 1L else 0L
  )

  columns <- .typst_columns(col_names_vis, cols, hidden_col = hidden_col)
  inset_arg <- .typst_table_inset(src$cells_style, meta$preset)
  footer_block <- .typst_footer_block(
    meta,
    cs,
    n_cols = n_cols,
    columns = columns,
    inset = inset_arg,
    rep_footnotes = rep_footnotes,
    row_lead = row_lead
  )

  # Separator gaps land as row-gutter entries. The gutter array is
  # positional over EVERY table row (header rows included): entry g is
  # the gutter after table row g, so the gap above body row k sits at
  # index n_header_rows + k - 1. Typst discards a gutter that
  # coincides with a page break (verified empirically), which is the
  # whole point of the conversion above.
  gutter_arg <- if (length(gap_before) > 0L) {
    total_rows <- header_block$n_rows + body_rows$n_rows
    # Typst repeats the last entry for all later rows, so end on zero.
    gutters <- rep("0pt", total_rows)
    idx <- header_block$n_rows + gap_before - 1L
    idx <- idx[idx >= 1L & idx < total_rows]
    gutters[idx] <- sprintf(
      "%spt",
      .typst_num(.separator_gap_pt(src$cells_style, meta$preset))
    )
    sprintf("  row-gutter: (%s,),", paste(gutters, collapse = ", "))
  } else {
    character()
  }
  args <- c(
    sprintf("  columns: %s,", columns),
    sprintf(
      "  align: %s,",
      .typst_align_array(col_names_vis, cols, meta$preset, hidden_col)
    ),
    "  stroke: none,",
    if (length(inset_arg) > 0L) sprintf("  inset: %s,", inset_arg),
    gutter_arg
  )

  # The whole table centres on the page (the canonical submission
  # layout's centred data block — RTF/LaTeX/DOCX parity). `#align`
  # does not affect breakability: the table still paginates natively
  # with its repeating header. A full-window table centres as a no-op.
  whole_rows <- .typst_rows_fit_page(src, col_names_vis, cols, meta$preset)
  table <- c(
    "#table(",
    args,
    header_block$lines,
    vlines,
    body_rows$lines,
    bottom_rule,
    if (rep_footnotes) c(footer_block, ")]") else c(")", footer_block, "]")
  )
  c(
    "#align(center)[",
    if (whole_rows) "#set table.cell(breakable: false)",
    # What `tabular-double-edge()` reaches across to get to the cell's edge.
    # A row that may break has no height to draw in: `none`.
    if (any(grepl("inside: tabular-inset", table, fixed = TRUE))) {
      sprintf(
        "#let tabular-inset = %s",
        if (whole_rows && length(inset_arg) > 0L) inset_arg else "none"
      )
    },
    table
  )
}

# FALSE when a row might need more than half a page. Typst cuts off a row
# that may not break and is taller than its page, so such a table keeps
# rows that break; in every other table a row moves to the next page whole,
# as in the other formats.
# ponytail: counts 0.6em a character and half a page for the titles and
# notes; measure the row with the font metrics if a table needs it closer.
.typst_rows_fit_page <- function(src, col_names, cols, preset) {
  text <- src$cells_text
  if (length(text) == 0L || !is_preset_spec(preset)) {
    return(TRUE)
  }
  body <- .effective_font_size(preset)
  sizes <- lines <- heights <- 0
  for (node in attr(.as_style_grid(src$cells_style), "nodes")) {
    sizes <- max(sizes, node@font_size, na.rm = TRUE)
    lines <- max(lines, node@line_height, na.rm = TRUE)
    heights <- max(heights, node@row_height, na.rm = TRUE)
  }
  size <- max(body, sizes)
  width <- .typst_content_widths_pt(col_names, cols, src$cells_style, preset)
  per_line <- pmax(1, floor(width / (0.6 * size)))
  per_line[is.na(per_line)] <- 1
  wrapped <- ceiling(t(nchar(text)) / per_line) +
    t(1 + nchar(text) - nchar(gsub("\n", "", text, fixed = TRUE)))
  tallest <- max(
    heights,
    max(wrapped, na.rm = TRUE) *
      size *
      .line_ratio(preset@font_family) *
      max(1, lines)
  )
  page <- .paper_dims_twips(preset@paper_size, preset@orientation)[[
    "height"
  ]] -
    sum(.margin_top_bottom_twips(preset@margins))
  tallest <= page / 20 / 2
}

# One full-span, horizontally centred empty-state message row for a
# zero-row page, occupying the body slot of the normal `#table`.
.typst_empty_message_row <- function(meta, n_cols) {
  msg <- if (is.null(meta$empty_text_ast)) {
    .tabular_empty_text_default
  } else {
    .render_typst_inline(meta$empty_text_ast)
  }
  list(
    lines = sprintf(
      "  %s,",
      .typst_cell(
        msg,
        colspan = if (n_cols > 1L) n_cols else NULL,
        align = "center + top"
      )
    ),
    n_rows = 1L
  )
}

# ---------------------------------------------------------------------
# Repeating header block: titles + banner + bands + column labels
# ---------------------------------------------------------------------

# Build the `table.header(repeat: true, ...)` block. Row anatomy (each
# a full-width element):
#
#   1. title cell        — ONE spanning cell carrying the continuation
#                          marker + every title line + blank-line pads
#                          (only when `titles_in_header`)
#   2. [outer frame top] — body_borders$outer_top hline (above banner)
#   3. banner cell       — ONE spanning cell: blank pads + subgroup
#                          banner text
#   4. header_top hline  — full-width rule on top of the band
#   5. band rows         — spanner cells; the underline is a
#                          `#line(length: 100%)` INSIDE each spanning
#                          cell (trimmed by the cell inset at both ends)
#   6. column-labels row
#   7. header_bottom hline
#
# Returns `list(lines, n_rows, n_title_rows)`; the row counts feed the
# vline start/end computation so vertical rules skip the title band and
# the footer (parity with LaTeX, where titles/footnotes live outside
# the table).
.typst_header_block <- function(
  page,
  meta,
  cs,
  page_headers,
  page_col_labels_ast,
  col_names_vis,
  cols,
  titles_in_header = TRUE,
  is_cont_panel = FALSE,
  continuation = character(),
  row_lead = "",
  cells_style = NULL,
  first_is_data = FALSE
) {
  n_cols <- length(col_names_vis)
  out <- character()
  n_rows <- 0L
  n_title_rows <- 0L

  # -- title cell ------------------------------------------------------
  cont_text <- if (length(continuation) > 0L) {
    as.character(continuation)[[1L]]
  } else {
    ""
  }
  cont_marker <- if (isTRUE(is_cont_panel) && nzchar(cont_text)) {
    sprintf(
      "#align(left)[#text(style: \"italic\")[%s]]",
      .typst_escape(cont_text)
    )
  } else {
    character()
  }
  title_lines <- if (titles_in_header) {
    .typst_title_block(meta$titles_ast, preset = meta$preset, cs = cs)
  } else {
    character()
  }
  # Where `.typst_continuation()` draws the marker on a continued page.
  cont_spot <- if (!isTRUE(is_cont_panel) && nzchar(cont_text)) {
    "#metadata(none)<tabular-head>"
  }
  if (length(c(title_lines, cont_marker, cont_spot)) > 0L) {
    pad_top <- .chrome_blank_count(
      cs,
      "title",
      "above",
      .meta_gap(meta, "above_title", 1L)
    )
    pad_bottom <- .chrome_blank_count(
      cs,
      "title",
      "below",
      .meta_gap(meta, "title_to_body", 1L)
    )
    blank_line <- .typst_blank_line(meta$preset)
    if (length(title_lines) == 0L) {
      pad_top <- pad_bottom <- 0L
    }
    # A panel's own marker takes the place of a blank line under the titles.
    content <- c(
      rep(blank_line, pad_top),
      title_lines,
      rep(blank_line, max(0L, pad_bottom - length(cont_marker))),
      cont_marker,
      cont_spot
    )
    out <- c(
      out,
      sprintf(
        "    %s%s,",
        row_lead,
        .typst_cell(
          # Newline-joined: `#set` lines inside the block need a line
          # break before the following markup.
          paste(content, collapse = "\n"),
          colspan = if (n_cols > 1L) n_cols else NULL,
          align = "left + top",
          inset = "(left: 0pt, right: 0pt, top: 0pt, bottom: 0pt)"
        )
      )
    )
    n_rows <- n_rows + 1L
    n_title_rows <- 1L
  }

  # -- outer frame top (above the banner + band, below the titles) -----
  if (is.list(meta$body_borders) && !is.null(meta$body_borders$outer_top)) {
    stroke <- .typst_stroke(meta$body_borders$outer_top)
    if (!is.null(stroke)) {
      out <- c(out, sprintf("    table.hline(stroke: %s),", stroke))
    }
  }

  # -- subgroup banner cell ---------------------------------------------
  banner <- .typst_subgroup_banner_cell(
    page$subgroup_line_ast,
    n_cols = n_cols,
    meta = meta,
    cs = .subgroup_cs(cs, page),
    row_lead = row_lead,
    cells_style = cells_style
  )
  if (length(banner) > 0L) {
    out <- c(out, banner)
    n_rows <- n_rows + 1L
  }

  # -- header_top rule ---------------------------------------------------
  # When the outer frame top is set and there is no banner between them,
  # both rules would land on the same boundary; the frame wins (LaTeX
  # parity: tabularray's last-written directive wins on a shared index).
  frame_top_set <- is.list(meta$body_borders) &&
    !is.null(meta$body_borders$outer_top)
  if (!(frame_top_set && length(banner) == 0L)) {
    top_stroke <- .typst_chrome_stroke(cs, "header_top")
    if (!is.null(top_stroke)) {
      out <- c(out, sprintf("    table.hline(stroke: %s),", top_stroke))
    }
  }

  # -- spanner band rows -------------------------------------------------
  # Each header row makes room for the rules above and below it.
  rule <- function(region) {
    triple <- .chrome_border_at(cs, region)
    if (is.null(triple)) .tabular_rule_width else .rule_pt(triple)
  }
  top <- if (frame_top_set) {
    .rule_pt(meta$body_borders$outer_top)
  } else {
    rule("header_top")
  }
  # Word lets the last of them run into the space above the first row.
  first_pad <- .row_padding(cells_style, meta$preset)[["top"]]
  if (first_is_data) {
    pads <- vapply(
      cells_style[1L, ],
      \(node) {
        if (is_style_node(node)) .node_padding(node)[["top"]] else NA_real_
      },
      numeric(1L)
    )
    first_pad <- max(ifelse(is.na(pads), first_pad, pads))
  }
  band <- .render_typst_header_bands(
    page_headers,
    col_names_vis,
    cs,
    row_lead = row_lead,
    preset = meta$preset,
    cols = cols,
    # Word takes the rule below a spanner from the padding above it.
    rules = c(top = top, bottom = 0)
  )
  out <- c(out, band$lines)
  n_rows <- n_rows + band$n_rows

  # -- column-labels row -------------------------------------------------
  if (!isTRUE(cs$no_header)) {
    out <- c(
      out,
      .render_typst_col_labels_row(
        page_col_labels_ast,
        col_names_vis,
        cols,
        cs,
        preset = meta$preset,
        row_lead = row_lead,
        rules = c(
          top = if (band$n_rows == 0L) top else 0,
          bottom = max(0, rule("header_bottom") - first_pad)
        )
      )
    )
    n_rows <- n_rows + 1L
  }

  # -- header_bottom rule ------------------------------------------------
  bottom_stroke <- .typst_chrome_stroke(cs, "header_bottom")
  if (!is.null(bottom_stroke)) {
    out <- c(out, sprintf("    table.hline(stroke: %s),", bottom_stroke))
    # This rule hides the top borders of the first body row, so draw those
    # over it.
    for (j in if (first_is_data) seq_len(n_cols)) {
      own <- .typst_stroke(.effective_border("top", cells_style[[1L, j]]))
      if (!is.null(own)) {
        at <- j - 1L + nzchar(row_lead)
        out <- c(
          out,
          sprintf(
            "    table.hline(start: %d, end: %d, stroke: %s),",
            at,
            at + 1L,
            own
          )
        )
      }
    }
  }

  list(
    lines = if (n_rows > 0L) {
      c("  table.header(", "    repeat: true,", out, "  ),")
    } else {
      out
    },
    n_rows = n_rows,
    n_title_rows = n_title_rows
  )
}

# The subgroup banner as ONE spanning cell: blank-line pads above /
# below ride `#v()` inside the cell (from the `subgroup` spacing gaps).
# Returns character(0) when the page has no subgroup runtime.
.typst_subgroup_banner_cell <- function(
  subgroup_line_ast,
  n_cols,
  meta,
  cs = NULL,
  row_lead = "",
  cells_style = NULL
) {
  if (
    is.null(subgroup_line_ast) ||
      !is_inline_ast(subgroup_line_ast) ||
      length(subgroup_line_ast@runs) == 0L ||
      n_cols < 1L
  ) {
    return(character())
  }
  inner <- .typst_box_words(.render_typst_inline(subgroup_line_ast))
  surface_node <- .chrome_surface_at(cs, "subgroup")
  halign <- .surface_halign(surface_node, "left")
  if (!(is_style_node(surface_node) && isTRUE(surface_node@bold == FALSE))) {
    inner <- paste0("#text(weight: \"bold\")[", inner, "]")
  }
  body <- .typst_wrap_text_props(inner, surface_node)
  line <- sprintf("#align(%s)[%s]", .typst_halign(halign), body)
  # The cell also holds the blank lines around the banner, so its rules and
  # padding go on a block of its own, inside the cell's side margins.
  margin <- .resolve_cell_padding_lr(cells_style, meta$preset)
  inset <- .node_padding(surface_node)
  inset[c("left", "right")] <- inset[c("left", "right")] - margin
  inset <- .typst_inset(inset[!inset %in% 0])
  rules <- c(
    top = .typst_stroke(.chrome_border_at(cs, "subgroup_top")),
    bottom = .typst_stroke(.chrome_border_at(cs, "subgroup_bottom"))
  )
  box <- c(
    if (length(rules) > 0L) {
      # The rules run through those margins, as wide as the table.
      sprintf(
        "stroke: (%s), outset: (left: %spt, right: %spt)",
        paste(names(rules), rules, sep = ": ", collapse = ", "),
        .typst_num(margin[[1L]]),
        .typst_num(margin[[2L]])
      )
    },
    if (!is.null(inset)) {
      paste("inset:", inset)
    }
  )
  if (length(box) > 0L) {
    line <- sprintf(
      "#block(width: 100%%, %s)[%s]",
      paste(box, collapse = ", "),
      line
    )
  }
  blank_line <- .typst_blank_line(meta$preset)
  pad_above <- rep(blank_line, .meta_gap(meta, "subgroup_above", 1L))
  pad_below <- rep(blank_line, .meta_gap(meta, "subgroup_to_body", 1L))
  content <- paste(
    c(
      pad_above,
      line,
      pad_below
    ),
    collapse = "\n"
  )
  sprintf(
    "    %s%s,",
    row_lead,
    .typst_cell(
      content,
      colspan = if (n_cols > 1L) n_cols else NULL,
      align = "left + top",
      fill = .typst_fill(surface_node),
      inset = "(top: 0pt, bottom: 0pt)"
    )
  )
}

# Render multi-level header bands. For each band-row depth (top first)
# we walk visible columns left to right, group contiguous runs sharing
# the same band label (or none), and emit one spanning cell per run.
# The band underline (the SSOT spanrule, chrome region `header_between`)
# is a `#line(length: 100%)` as the LAST content of each spanning cell:
# `100%` is the cell's CONTENT width, so the rule is trimmed by the
# horizontal inset at both ends — typst's equivalent of booktabs
# `\cmidrule(lr)` / HTML's inset gradient. The cell's bottom inset is
# zeroed so the rule sits flush on the row boundary.
#
# Returns `list(lines, n_rows)`.
.render_typst_header_bands <- function(
  headers,
  col_names_visible,
  cs = NULL,
  row_lead = "",
  preset = NULL,
  cols = list(),
  rules = c(top = 0, bottom = 0)
) {
  if (!is.data.frame(headers) || nrow(headers) == 0L) {
    return(list(lines = character(), n_rows = 0L))
  }
  band_stroke <- .typst_chrome_stroke(cs, "header_between")
  depths <- sort(unique(headers$depth))
  lines <- character()
  for (k in seq_along(depths)) {
    runs <- .header_runs(headers, k, col_names_visible, cs)
    if (k > 1L) {
      rules[["top"]] <- 0
    }
    if (isTRUE(cs$own_cells)) {
      lines <- c(
        lines,
        .render_typst_col_labels_row(
          NULL,
          col_names_visible,
          cols,
          cs,
          preset,
          row_lead,
          runs,
          rules
        )
      )
      next
    }
    cells <- character()
    for (run in runs) {
      span <- run$length
      surface_node <- run$node
      fill <- .typst_fill(surface_node)
      stroke <- .typst_cell_stroke(surface_node)
      if (is.na(run$value)) {
        blank <- .typst_cell("", fill = fill, stroke = stroke)
        cells <- c(cells, rep(blank, span))
        next
      }
      lbl <- .typst_wrap_text_props(
        .typst_escape_cell(run$value, preserve = FALSE),
        surface_node,
        bold_default = TRUE
      )
      valign <- .typst_valign(.surface_valign(surface_node, "bottom"))
      align <- paste(
        .typst_halign(.surface_halign(surface_node, "center")),
        "+",
        valign
      )
      content <- sprintf("#align(%s)[%s]", align, lbl)
      inset <- .typst_cell_inset(surface_node, rules, preset)
      if (!is.null(band_stroke)) {
        # The rule is part of the cell, so the padding goes above it.
        gap <- .node_padding(surface_node)[["bottom"]]
        rule <- sprintf("line(length: 100%%, stroke: %s)", band_stroke)
        # It stays at the bottom when the text does not.
        if (valign != "bottom") {
          rule <- sprintf("place(bottom + left, %s)", rule)
        }
        content <- sprintf(
          "%s #v(%spt) #%s",
          content,
          .typst_num(max(gap, 0, na.rm = TRUE)),
          rule
        )
        inset <- .typst_cell_inset(
          S7::set_props(surface_node, padding_bottom = 0),
          rules,
          preset
        )
      }
      cells <- c(
        cells,
        .typst_cell(
          content,
          colspan = if (span > 1L) span else NULL,
          align = align,
          fill = fill,
          stroke = stroke,
          inset = inset
        )
      )
    }
    lines <- c(
      lines,
      sprintf("    %s%s,", row_lead, paste(cells, collapse = ", "))
    )
  }
  list(lines = lines, n_rows = length(depths))
}

# Render the column-labels row: one cell per visible column, pulled
# from `col_labels_ast`. Falls back to the column name when the spec
# did not set a label for that column. Every cell emits an explicit
# align pair (the table `align:` array carries the BODY baseline, so
# the header needs its own — valign cascade default bottom, halign
# decimal -> center, else col align, else surface halign, else left).
.render_typst_col_labels_row <- function(
  col_labels_ast,
  col_names_visible,
  cols,
  cs = NULL,
  preset = NULL,
  row_lead = "",
  runs = .label_runs(col_labels_ast, col_names_visible, cs),
  rules = c(top = 0, bottom = 0)
) {
  ws_preserve <- .preset_ws_preserve(preset)
  afm <- if (is_preset_spec(preset)) {
    .resolve_afm_name(preset@font_family, bold = TRUE)
  }
  # Does one word fit the column, inside the label's own margins?
  fits <- function(word, nm, node) {
    width <- if (is_col_spec(cols[[nm]])) cols[[nm]]@width else NA
    if (is.null(afm) || !is.numeric(width)) {
      return(FALSE)
    }
    pad <- .node_padding(node)[c("left", "right")]
    pad <- sum(ifelse(is.na(pad), .cell_padding_lr(preset), pad))
    size <- if (is.na(node@font_size)) preset@font_size else node@font_size
    .typst_cell_fits(word, width * 72 - pad, afm, size)
  }
  cells <- vapply(
    Filter(\(run) run$down > 0L, runs),
    function(run) {
      nm <- run$col
      surface_node <- run$node
      ast <- .break_label(run, cols, preset)
      raw <- if (is.null(ast)) {
        .typst_escape(nm)
      } else {
        .render_typst_inline(ast, preserve = ws_preserve)
      }
      words <- strsplit(
        if (is.null(ast)) nm else .ast_flatten_text(ast),
        "[ \t\r\n]+"
      )[[1L]]
      if (all(vapply(words, fits, NA, nm = nm, node = surface_node))) {
        raw <- .typst_box_words(raw)
      }
      body <- .typst_wrap_text_props(raw, surface_node, bold_default = TRUE)
      body <- .typst_turn(
        body,
        if (is.null(ast)) nm else .ast_flatten_text(ast),
        surface_node,
        preset,
        bold = TRUE
      )
      col <- cols[[nm]]
      halign <- .header_label_align(
        cs,
        nm,
        col,
        "halign",
        "left",
        surface_node
      )
      valign <- .header_label_align(
        cs,
        nm,
        col,
        "valign",
        "bottom",
        surface_node
      )
      # Background and padding from the header surface node ride the
      # CELL (fill / partial inset), matching the band spanner cells —
      # the label row previously dropped both, making the header
      # colors / padding knobs silent no-ops on typst.
      .typst_cell(
        body,
        align = paste(.typst_halign(halign), "+", .typst_valign(valign)),
        fill = .typst_fill(surface_node),
        stroke = .typst_cell_stroke(surface_node),
        inset = .typst_cell_inset(surface_node, rules, preset),
        colspan = if (run$length > 1L) run$length,
        rowspan = if (run$down > 1L) run$down
      )
    },
    character(1L)
  )
  sprintf("    %s%s,", row_lead, paste(cells, collapse = ", "))
}

# ---------------------------------------------------------------------
# Footer block: user footnotes ride table.footer
# ---------------------------------------------------------------------

# Do the footnotes stand below the table on every page?
.typst_notes_repeat <- function(meta) {
  length(meta$footnotes_ast) > 0L && isTRUE(meta$repeat_footnotes %||% TRUE)
}

# Build the `table.footer(repeat:, ...)` block carrying the user
# footnotes as ONE spanning cell (blank pads + the opt-in footnote
# opening rule + the footnote lines). `repeat: true` replays the
# footnotes on every physical page. Footnotes for the final page only
# (lastfoot parity) are a table of their own, with the same `columns`,
# right below: typst draws a closing rule on every page only when it is
# the last thing in its table. Empty footnotes emit nothing.
.typst_footer_block <- function(
  meta,
  cs,
  n_cols,
  columns,
  inset = character(),
  rep_footnotes = TRUE,
  row_lead = ""
) {
  fn <- .typst_footnote_block(
    meta$footnotes_ast,
    preset = meta$preset,
    cs = cs
  )
  if (length(fn) == 0L) {
    return(character())
  }
  pad_above <- .chrome_blank_count(
    cs,
    "footer",
    "above",
    .meta_gap(meta, "body_to_footnote", 0L)
  )
  blank_line <- .typst_blank_line(meta$preset)
  # Newline-joined: the footnote block opens with a scoped `#set`,
  # which needs a line break before the following markup.
  content <- paste(
    c(
      rep(blank_line, pad_above),
      fn
    ),
    collapse = "\n"
  )
  cell <- sprintf(
    "    %s%s,",
    row_lead,
    .typst_cell(
      content,
      colspan = if (n_cols > 1L) n_cols else NULL,
      align = "left + top",
      inset = .typst_inset(c(
        left = 0,
        right = 0,
        top = if (.typst_notes_repeat(meta)) {
          .rule_pt(meta$body_borders$outer_bottom)
        } else {
          0
        },
        bottom = 0
      ))
    )
  )
  if (isTRUE(rep_footnotes)) {
    return(c("  table.footer(repeat: true,", cell, "  ),"))
  }
  c(
    "#block(above: 0pt)[#table(",
    sprintf("  columns: %s,", columns),
    "  stroke: none,",
    if (length(inset) > 0L) sprintf("  inset: %s,", inset),
    cell,
    ")]"
  )
}

# ---------------------------------------------------------------------
# Body rows
# ---------------------------------------------------------------------

# Render one body row per data row. Cell text is the post-engine_decimal
# `cells_text` slice; embedded `\n` becomes a typst linebreak inside the
# cell. Markup specials are escaped. Per-cell predicate overrides from
# `cells_style@halign / @valign` emit an explicit `align:` pair on the
# cell; column-level alignment is carried by the table `align:` array.
# The engine's keep-with-next mask arrives as `keep_with_next` (non-NULL
# only when the table carries the hidden keep column) and is enforced
# through per-row lead cells in that column (see `.typst_keep_leads`).
#
# Returns `list(lines, n_rows)` where `lines` may interleave
# `table.hline` directives (the body `rows` rules) between row lines.
.render_typst_body_rows <- function(
  cells_text,
  cells_ast = NULL,
  col_names_vis = NULL,
  cells_style = NULL,
  cells_indent = NULL,
  is_header_row = NULL,
  is_blank_row = NULL,
  cols = NULL,
  preset = NULL,
  body_valign = "top",
  rows_triple = NULL,
  keep_with_next = NULL
) {
  nrow_data <- nrow(cells_text)
  if (nrow_data == 0L) {
    return(list(lines = character(), n_rows = 0L))
  }
  ncol_data <- ncol(cells_text)
  col_names_vis <- col_names_vis %||% rep(NA_character_, ncol_data)
  indent_pt_per_level <- .indent_native_pt_per_level(preset)
  ws_preserve <- .preset_ws_preserve(preset)
  body <- .body_layout(
    cells_text,
    cells_ast,
    cols,
    col_names_vis,
    cells_style,
    cells_indent,
    is_header_row,
    is_blank_row,
    keep_with_next,
    preset,
    whole = TRUE
  )
  rows_stroke <- .typst_stroke(rows_triple)
  # Per-column CONTENT width in pt (track width minus the horizontal
  # inset) plus the measuring metrics, for the no-wrap fit test in the
  # cell loop. NA content width (auto track) never boxes — typst sizes
  # auto tracks to the natural content, so they cannot force a wrap.
  content_pt <- .typst_content_widths_pt(
    col_names_vis,
    cols,
    cells_style,
    preset
  )
  # The font of each cell, and the width in pt of one U+00A0 in it: the
  # unit of the decimal padding that becomes inset below.
  own_font <- .own_font(cells_style, preset)
  pad_lr <- stats::setNames(
    .resolve_cell_padding_lr(cells_style, preset),
    c("left", "right")
  )
  own_padding <- .own_padding(cells_style, preset)
  row_pad <- .row_padding(cells_style, preset)
  # Typst draws a rule over the edge of two rows, where Word gives it a
  # height of its own: the row below it gets that much more padding.
  rules <- .row_rules_pt(body$rows)
  row_leads <- .typst_keep_leads(keep_with_next, nrow_data)
  no_text <- !apply(body$text, 1L, \(x) {
    any(grepl("[^\\s\u00a0]", x, perl = TRUE))
  })

  # One slot per row plus one per possible inter-row rule; filled by
  # index, NULLs dropped by the final unlist (no O(n^2) c() growth).
  lines <- vector("list", 2L * nrow_data)
  for (i in seq_len(nrow_data)) {
    # The cells carry this rule too. It is drawn only where one does not, or
    # it would hide a border that a cell sets for itself.
    tops <- vapply(
      body$rows[[i]]$cells,
      \(cell) is.null(.effective_border("top", cell$node)),
      logical(1L)
    )
    if (i > 1L && !is.null(rows_stroke) && any(tops)) {
      lines[[2L * i - 1L]] <- sprintf(
        "  table.hline(stroke: %s),",
        rows_stroke
      )
    }
    row <- body$rows[[i]]
    first <- row$cells[[1L]]
    if (row$kind == "blank") {
      # Blank separator row: one spanning cell whose hidden strut keeps
      # the row at exactly one text-line height. The stripe fill stamped
      # on the row's style nodes shades it (typst improves on the LaTeX
      # backend, whose text-colorbox stripe cannot reach an empty row).
      lines[[2L * i]] <- sprintf(
        "  %s%s,",
        row_leads[[i]],
        .typst_cell(
          "#hide[X]",
          colspan = if (ncol_data > 1L) ncol_data else NULL,
          fill = .typst_fill(first$node),
          stroke = .typst_cell_stroke(first$node),
          inset = if (rules[[i]] > 0) {
            .typst_inset(c(top = row_pad[["top"]] + rules[[i]]))
          }
        )
      )
      next
    }
    if (row$kind == "group") {
      padding <- if (!is.na(first$col)) {
        own_padding(i, col_names_vis[[first$col]])
      }
      if (rules[[i]] > 0) {
        top <- c(padding["top"], row_pad["top"])
        padding[["top"]] <- top[!is.na(top)][[1L]] + rules[[i]]
      }
      lines[[2L * i]] <- .typst_group_header_row(
        first,
        body,
        i,
        indent_pt_per_level,
        body_valign,
        ws_preserve,
        row_lead = row_leads[[i]],
        padding = padding
      )
      next
    }
    shown <- Filter(\(cell) cell$down > 0L, row$cells)
    # The cell that gives the row its height: the first of one row only.
    tall <- c(Filter(\(cell) cell$down == 1L, shown), shown)
    tall <- if (length(tall) > 0L) tall[[1L]]$col
    pads <- lapply(shown, function(cell) {
      own <- own_padding(i, col_names_vis[[cell$col]])[c("top", "bottom")]
      ifelse(is.na(own), row_pad, own)
    })
    uneven <- length(unique(pads)) > 1L || rules[[i]] > 0
    pads <- lapply(.even_padding(pads), \(pad) pad + c(rules[[i]], 0))
    cells <- vapply(
      seq_along(shown),
      function(k) {
        cell <- shown[[k]]
        j <- cell$col
        raw <- cells_text[i, j]
        nm <- col_names_vis[[j]]
        own <- own_padding(i, nm)[c("left", "right", "top", "bottom")]
        if (uneven) {
          own[c("top", "bottom")] <- pads[[k]]
        }
        font <- own_font(i, nm)
        # The engine's fit decision, re-derived with the SAME AFM
        # machinery that sized the column — measured on the original
        # text (indent spaces still baked, matching what
        # `.compute_col_width` saw).
        no_wrap <- .typst_cell_fits(
          raw,
          sum(content_pt[seq(j, length.out = cell$span)]) +
            sum(pad_lr) * (cell$span - 1L) -
            sum((own - pad_lr[names(own)])[1:2], na.rm = TRUE),
          font$afm,
          font$pt
        )
        no_wrap <- no_wrap || isFALSE(cell$node@wrap)
        # Carry the depth as native left padding (`#pad(left:)` indents
        # wrapped continuation lines too, the SAS PADDINGLEFT contract).
        indent_pt <- indent_pt_per_level * cell$depth
        raw <- body$text[i, j]
        rich <- body$rich[[i, j]]
        # Edge decimal padding (U+00A0 runs from `engine_decimal()`) is
        # geometry, not text: old typst trims NBSP at line edges and its
        # lexer collapses literal NBSP runs in markup, so the padding is
        # lowered to extra per-cell inset instead. Interior NBSP becomes
        # the `~` shorthand inside `.typst_escape_cell()`.
        pad <- .typst_split_edge_pad(raw)
        inset <- own
        # Typst drops the spaces at either end of a line. A cell with
        # several lines keeps its padding behind empty boxes instead.
        lines_padded <- grepl("\n", raw, fixed = TRUE) &&
          grepl(.nbsp, raw, fixed = TRUE)
        if (
          !lines_padded &&
            (pad$lead > 0L || pad$trail > 0L) &&
            is.finite(font$pad)
        ) {
          raw <- pad$body
          if (!is.null(rich)) {
            rich <- .ast_trim(rich, pad$lead, pad$trail)
          }
          sides <- c(
            left = if (pad$lead > 0L) pad$lead * font$pad,
            right = if (pad$trail > 0L) pad$trail * font$pad
          )
          from <- ifelse(is.na(own), pad_lr[names(own)], own)
          inset[names(sides)] <- from[names(sides)] + sides
        }
        # The engine sized the column so a `no_wrap` cell fits on ONE line;
        # non-breaking spaces (same advance width) remove every break
        # point, so sub-point metric drift between the measuring AFM and
        # the shipped face (e.g. Courier New's 1229/2048 em advance vs
        # the AFM's 600/1000) cannot re-wrap it. Typst breaks on strict
        # overflow where TeX absorbs it.
        text <- if (is.null(rich)) {
          # Before the escape, so the spaces of a line break stay (#86).
          if (no_wrap) {
            raw <- if (ws_preserve) raw else gsub(" {2,}", " ", raw)
            raw <- gsub(" ", .nbsp, raw, fixed = TRUE)
          }
          .typst_escape_cell(raw, preserve = ws_preserve)
        } else {
          if (no_wrap) {
            rich <- .ast_map_text(rich, \(x) {
              gsub(" ", .nbsp, x, fixed = TRUE)
            })
          }
          .render_typst_inline(rich, preserve = ws_preserve)
        }
        # A row without any text has no height in typst; a picture has one.
        if (
          cell$col == tall &&
            no_text[i] &&
            !grepl("image(", text, fixed = TRUE)
        ) {
          text <- "#hide[X]"
        }
        if (no_wrap) {
          text <- .typst_box_words(text)
        }
        if (lines_padded) {
          text <- gsub(" \\ ", "#box[]; \\ #box[];", text, fixed = TRUE)
          text <- paste0("#box[];", text, "#box[];")
        }
        sn <- cell$node
        wrapped <- .typst_wrap_text_props(text, sn)
        wrapped <- .typst_indent_wrap(wrapped, indent_pt)
        wrapped <- .typst_paragraph(wrapped, sn, preset)
        wrapped <- .typst_turn(wrapped, body$text[i, j], sn, preset)
        if (cell$col == tall && !is.na(body$rows[[i]]$height)) {
          # A table row has no least height; an empty track of that height
          # beside the first cell's text gives it one.
          wrapped <- sprintf(
            "#grid(columns: (0pt, 1fr), [#v(%spt)], [%s])",
            .typst_num(
              max(0, body$rows[[i]]$height + rules[[i]] - sum(pads[[k]]))
            ),
            wrapped
          )
        }
        .typst_cell(
          wrapped,
          align = .typst_cell_align(sn),
          fill = .typst_fill(sn),
          stroke = .typst_cell_stroke(sn),
          inset = .typst_inset(inset),
          colspan = if (cell$span > 1L) cell$span,
          rowspan = if (cell$down > 1L) cell$down
        )
      },
      character(1L)
    )
    # A row whose cells all belong to the row above adds nothing.
    if (length(cells) > 0L) {
      lines[[2L * i]] <- sprintf(
        "  %s%s,",
        row_leads[[i]],
        paste(cells, collapse = ", ")
      )
    }
  }
  list(lines = as.character(unlist(lines)), n_rows = nrow_data)
}

# Per-row lead cells for the hidden keep column. `keep[i]` TRUE glues
# row i to row i+1 (the engine's keep-with-next mask); each maximal
# glued run emits ONE `table.cell(rowspan: L, breakable: false)[]` on
# its first row — typst refuses to break an unbreakable rowspan across
# pages, so the run moves to the next page whole. Rows covered by an
# active rowspan emit nothing in the hidden column; unglued rows emit
# a bare `[]` (zero width inside the 0pt track). A NULL / all-FALSE
# mask returns empty leads for every row (no hidden column in play).
.typst_keep_leads <- function(keep, nrow_data) {
  leads <- rep("", nrow_data)
  if (!is.logical(keep) || !any(keep %in% TRUE)) {
    return(leads)
  }
  glued <- vapply(
    seq_len(nrow_data),
    function(i) isTRUE(keep[[i]]),
    logical(1L)
  )
  i <- 1L
  while (i <= nrow_data) {
    len <- 1L
    while (i + len <= nrow_data && glued[[i + len - 1L]]) {
      len <- len + 1L
    }
    leads[[i]] <- if (len > 1L) {
      sprintf("table.cell(rowspan: %d, breakable: false)[], ", len)
    } else {
      "[], "
    }
    i <- i + len
  }
  leads
}

# One synthesised group-header row: a full-span left-aligned cell whose
# weight + text props come from the host cell's resolved style_node
# (stamped by `.stamp_group_headers()`): NA bold == bold (default),
# `isFALSE` == off. Band-depth indent rides `#pad(left:)`.
.typst_group_header_row <- function(
  cell,
  body,
  i,
  indent_pt_per_level,
  body_valign,
  ws_preserve,
  row_lead = "",
  padding = NULL
) {
  host_node <- cell$node
  label <- if (is.na(cell$col)) {
    ""
  } else if (is.null(body$rich[[i, cell$col]])) {
    .typst_escape_cell(body$text[i, cell$col], preserve = ws_preserve)
  } else {
    .render_typst_inline(body$rich[[i, cell$col]], preserve = ws_preserve)
  }
  if (!isFALSE(host_node@bold)) {
    label <- paste0("#text(weight: \"bold\")[", label, "]")
  }
  label <- .typst_wrap_text_props(label, host_node)
  label <- .typst_indent_wrap(label, indent_pt_per_level * cell$depth)
  sprintf(
    "  %s%s,",
    row_lead,
    .typst_cell(
      label,
      colspan = if (cell$span > 1L) cell$span else NULL,
      align = paste(
        .typst_halign(.surface_halign(host_node, "left")),
        "+",
        body_valign
      ),
      fill = .typst_fill(host_node),
      stroke = .typst_cell_stroke(host_node),
      inset = .typst_inset(padding)
    )
  )
}

# Per-column content width in pt: the engine-resolved track width
# minus the horizontal inset, i.e. the box a cell's text must fit
# inside. NA for auto tracks and headless (no-preset) grids.
.typst_content_widths_pt <- function(
  col_names_vis,
  cols,
  cells_style,
  preset
) {
  if (!is_preset_spec(preset)) {
    return(rep(NA_real_, length(col_names_vis)))
  }
  lr <- .resolve_cell_padding_lr(cells_style, preset)
  vapply(
    col_names_vis,
    function(nm) {
      cs <- cols[[nm]]
      width <- if (is_col_spec(cs)) cs@width else NA_real_
      if (!is.numeric(width) || length(width) != 1L || is.na(width)) {
        return(NA_real_)
      }
      width * 72 - lr[[1L]] - lr[[2L]]
    },
    numeric(1L)
  )
}

# TRUE when a single-line cell fits its column's content box per the
# SAME AFM measurement the engine used to size the column
# (`.compute_col_width`) — i.e. the engine intends this cell to render
# on one line. Multi-line cells (explicit `\n`) are never boxed: their
# breaks are already explicit. A small epsilon absorbs the rounding of
# the emitted track width.
.typst_cell_fits <- function(text, content_pt, afm, font_pt) {
  if (
    is.null(afm) ||
      !is.finite(content_pt %||% NA_real_) ||
      !is.finite(font_pt %||% NA_real_) ||
      is.null(text) ||
      length(text) != 1L ||
      is.na(text)
  ) {
    return(FALSE)
  }
  if (grepl("\n", text, fixed = TRUE)) {
    return(FALSE)
  }
  width_pt <- (.text_width_em(text, afm) / 1000) * font_pt
  isTRUE(width_pt <= content_pt + 0.01)
}

# Wrap cell content in `#pad(left:)` for indent depth. `pt <= 0`
# returns the content unchanged. `#pad` is block-level inside the cell,
# so a wrapped cell's continuation lines align with the indented first
# line (SAS PADDINGLEFT).
.typst_indent_wrap <- function(content, pt) {
  if (!is.numeric(pt) || length(pt) != 1L || is.na(pt) || pt <= 0) {
    return(content)
  }
  sprintf("#pad(left: %spt)[%s]", .typst_num(pt), content)
}

# ---------------------------------------------------------------------
# Cell + style lowering helpers
# ---------------------------------------------------------------------

# Compose one table cell. All-default attributes collapse to the bare
# `[content]` form; any attribute promotes to `table.cell(...)[content]`.
.typst_cell <- function(
  content,
  colspan = NULL,
  align = NULL,
  fill = NULL,
  stroke = NULL,
  inset = NULL,
  rowspan = NULL
) {
  args <- c(
    if (!is.null(colspan)) sprintf("colspan: %d", as.integer(colspan)),
    if (!is.null(rowspan)) sprintf("rowspan: %d", as.integer(rowspan)),
    if (!is.null(align)) sprintf("align: %s", align),
    if (!is.null(fill)) sprintf("fill: %s", fill),
    if (!is.null(stroke)) sprintf("stroke: %s", stroke),
    if (!is.null(inset)) sprintf("inset: %s", inset)
  )
  double <- attr(stroke, "double")
  if (length(double) > 0L) {
    edges <- sprintf(
      "#tabular-double-edge(%s, tabular-inset, %s);",
      double,
      inset %||% "(:)"
    )
    content <- paste0(paste(edges, collapse = ""), content)
  }
  if (length(args) == 0L) {
    return(sprintf("[%s]", content))
  }
  sprintf("table.cell(%s)[%s]", paste(args, collapse = ", "), content)
}

# Per-cell `align:` pair from a style_node's explicit halign / valign
# overrides (predicate layer). Column-level alignment is carried by the
# table `align:` array; NULL when the style is silent. A single-axis
# override is emitted alone — typst folds a one-axis alignment over the
# array's other axis.
.typst_cell_align <- function(style) {
  if (!is_style_node(style)) {
    return(NULL)
  }
  h <- if (length(style@halign) == 1L && !is.na(style@halign)) {
    .typst_halign(style@halign)
  } else {
    NULL
  }
  v <- if (length(style@valign) == 1L && !is.na(style@valign)) {
    .typst_valign(style@valign)
  } else {
    NULL
  }
  if (is.null(h) && is.null(v)) {
    return(NULL)
  }
  paste(c(h, v), collapse = " + ")
}

# Per-cell `inset:` dict from a style_node's explicit padding
# overrides. Partial by design: unspecified sides inherit the
# table-level inset (typst folds a partial dict over the table's).
# NULL when every side is silent.
# `rules` is the height of the rules above and below the cell, which typst
# draws over its edge.
.typst_cell_inset <- function(style, rules = NULL, preset = NULL) {
  if (!is_style_node(style)) {
    return(NULL)
  }
  sides <- .node_padding(style)
  for (side in names(rules)[rules > 0]) {
    if (is.na(sides[[side]])) {
      sides[[side]] <- .row_padding(NULL, preset)[[side]]
    }
    sides[[side]] <- sides[[side]] + rules[[side]]
  }
  .typst_inset(sides)
}

# `inset:` dict from sides in pt; NULL when all are NA.
.typst_inset <- function(sides) {
  sides <- sides[!is.na(sides)]
  if (length(sides) == 0L) {
    return(NULL)
  }
  parts <- sprintf("%s: %spt", names(sides), vapply(sides, .typst_num, ""))
  sprintf("(%s)", paste(parts, collapse = ", "))
}

# Cell fill from a style_node background (NA = silent -> NULL).
.typst_fill <- function(style) {
  if (!is_style_node(style)) {
    return(NULL)
  }
  bg <- style@background
  if (length(bg) != 1L || is.na(bg) || !nzchar(bg)) {
    return(NULL)
  }
  .typst_color(bg)
}

# Per-cell stroke dict from a style_node's per-side border scalars.
# Typst draws these natively (`table.cell(stroke: (top: ...))`).
# NULL when no side is set. Typst runs every table line on past its ends by
# half its width, which shows under a double one, so `.typst_cell()` draws
# those inside the cell, from the attribute "double".
.typst_cell_stroke <- function(style) {
  if (!is_style_node(style)) {
    return(NULL)
  }
  sides <- c("top", "right", "bottom", "left")
  parts <- character()
  double <- character()
  for (s in sides) {
    triple <- .effective_border(s, style)
    if (is.null(triple)) {
      next
    }
    stroke <- .typst_stroke(triple, down = s %in% c("left", "right"))
    if (identical(triple$style, "double")) {
      paint <- sub(
        "^tabular-double\\((.*?)(, down: true)?\\)$",
        "\\1",
        stroke
      )
      double <- c(double, sprintf("\"%s\", %s", s, paint))
      stroke <- sub("\\)$", ", inside: tabular-inset)", stroke)
    }
    parts <- c(
      parts,
      sprintf("%s: %s", s, if (is.null(stroke)) "none" else stroke)
    )
  }
  if (length(parts) == 0L) {
    return(NULL)
  }
  structure(sprintf("(%s)", paste(parts, collapse = ", ")), double = double)
}

# Wrap one cell's escaped text with typst markup for the text
# properties on a style_node: bold, italic, underline, font_size,
# font_family, color. Application order is fixed so the emitted source
# is stable: bold -> italic -> underline -> one `#text()` wrapper
# carrying size / font / fill. Background rides the CELL fill (see
# `.typst_fill`), not the text. Silent (NA) properties pass through.
.typst_wrap_text_props <- function(text, style, bold_default = FALSE) {
  if (!is.character(text) || length(text) != 1L) {
    return(text)
  }
  bold <- if (is_style_node(style)) style@bold else NA
  do_bold <- if (bold_default) !isTRUE(bold == FALSE) else isTRUE(bold)
  out <- text
  if (do_bold) {
    out <- paste0("#text(weight: \"bold\")[", out, "]")
  }
  if (!is_style_node(style)) {
    return(out)
  }
  if (isTRUE(style@italic)) {
    out <- paste0("#text(style: \"italic\")[", out, "]")
  }
  if (isTRUE(style@underline)) {
    out <- paste0("#underline[", out, "]")
  }
  if (isTRUE(style@strike)) {
    out <- paste0("#strike[", out, "]")
  }
  if (!is.na(style@highlight)) {
    out <- sprintf(
      "#highlight(fill: %s)[%s]",
      .typst_color(style@highlight),
      out
    )
  }
  args <- character()
  fs <- style@font_size
  if (length(fs) == 1L && !is.na(fs) && is.numeric(fs)) {
    args <- c(args, sprintf("size: %spt", .typst_num(fs)))
  }
  ff <- style@font_family
  if (length(ff) == 1L && !is.na(ff) && nzchar(ff)) {
    args <- c(args, sprintf("font: %s", .typst_font_array(ff)))
  }
  col <- style@color
  if (length(col) == 1L && !is.na(col) && nzchar(col)) {
    args <- c(args, sprintf("fill: %s", .typst_color(col)))
  }
  if (length(args) > 0L) {
    out <- sprintf("#text(%s)[%s]", paste(args, collapse = ", "), out)
  }
  out
}

# ---------------------------------------------------------------------
# Columns, alignment array, inset
# ---------------------------------------------------------------------

# Before Typst 0.15 a box rests its bottom edge on the line of text around it,
# so it is lowered by that edge to keep a boxed word level with its neighbours.
# From 0.15 on, a box sits on the line of its own text.
.typst_box_line <- function(edge) {
  sprintf(
    "#set box(baseline: %sem) if sys.version < version(0, 15, 0)",
    .typst_num(edge)
  )
}

# Justified text and a line height of its own, for one cell. The line
# height splits 0.7 above and 0.3 below the baseline, as in the prelude.
.typst_paragraph <- function(text, style, preset) {
  h <- style@line_height * .line_ratio(.effective_font_family(preset))
  set <- c(
    if (style@halign %in% "justify") "#set par(justify: true)",
    if (!is.na(h)) {
      sprintf(
        "#set text(top-edge: %sem, bottom-edge: -%sem)\n%s",
        .typst_num(0.7 * h),
        .typst_num(0.3 * h),
        .typst_box_line(0.3 * h)
      )
    }
  )
  if (length(set) == 0L) {
    return(text)
  }
  sprintf("#[%s\n%s]", paste(set, collapse = "\n"), text)
}

# Text turned on its side, in a box as long as its longest line so that it
# does not wrap at the width of the column.
.typst_turn <- function(markup, text, node, preset, bold = FALSE) {
  if (!.is_turned(node) || !is_preset_spec(preset)) {
    return(markup)
  }
  sprintf(
    "#rotate(%ddeg, reflow: true)[#box(width: %spt)[%s]]",
    if (node@rotate == 90) -90L else 90L,
    .typst_num(ceiling(.turned_length_pt(text, node, preset, bold)) + 1),
    markup
  )
}

# Compose the `columns:` tuple. One entry per visible column: the
# engine-resolved width in inches (the TOTAL column footprint — typst's
# inset pads INSIDE the track width, so no separation correction is
# needed, unlike tabularray's outside-`wd` colsep), or `auto` for the
# rare synthesised column without engine resolution. The trailing comma
# keeps a 1-column tuple valid typst. `hidden_col` prepends the 0pt
# keep-mask track (see `.render_typst_table`).
.typst_columns <- function(col_names_vis, cols, hidden_col = FALSE) {
  toks <- vapply(
    col_names_vis,
    function(nm) {
      cs <- cols[[nm]]
      width <- if (is_col_spec(cs)) cs@width else NA_real_
      if (!is.numeric(width) || length(width) != 1L || is.na(width)) {
        "auto"
      } else {
        # Round up, and allow for real fonts: a Courier New character is
        # 0.6001em wide where the Courier metrics say 0.6. A word that just
        # fits would break.
        sprintf("%sin", .typst_num(ceiling(width * 1.0002 * 1e4) / 1e4))
      }
    },
    character(1L)
  )
  if (isTRUE(hidden_col)) {
    toks <- c("0pt", toks)
  }
  sprintf("(%s,)", paste(toks, collapse = ", "))
}

# Compose the `align:` tuple: per-column halign (from `col_spec@align`;
# decimal centres over the engine's NBSP padding) + the table-level body
# valign baseline. `hidden_col` prepends an entry for the 0pt keep-mask
# track.
.typst_align_array <- function(
  col_names_vis,
  cols,
  preset,
  hidden_col = FALSE
) {
  v <- .typst_valign("top")
  toks <- vapply(
    col_names_vis,
    function(nm) {
      cs <- cols[[nm]]
      align <- if (is_col_spec(cs)) cs@align else NA_character_
      paste(.typst_halign_letterlike(align), "+", v)
    },
    character(1L)
  )
  if (isTRUE(hidden_col)) {
    toks <- c(paste("left", "+", v), toks)
  }
  sprintf("(%s,)", paste(toks, collapse = ", "))
}

# Map an align value to the typst horizontal keyword, with the decimal
# -> center mapping shared with the other backends (the engine's NBSP
# padding makes the block centre under the centred decimal header).
.typst_halign_letterlike <- function(align) {
  if (is.null(align) || length(align) == 0L || is.na(align)) {
    return("left")
  }
  switch(
    align,
    left = "left",
    center = "center",
    right = "right",
    decimal = "center",
    "left"
  )
}

# halign / valign keyword helpers.
.typst_halign <- function(halign) {
  switch(halign, left = "left", center = "center", right = "right", "left")
}
.typst_valign <- function(valign) {
  switch(valign, top = "top", middle = "horizon", bottom = "bottom", "top")
}

# Table-level `inset:` dict from the horizontal cell-padding SSOT
# (`.resolve_cell_padding_lr`, so the rendered per-side margin matches
# the measured column width) and the vertical padding override
# (else that of the preset, as in the other
# formats). Returns character(0) without a preset so
# headless callers keep typst's own default inset.
.typst_table_inset <- function(cells_style = NULL, preset = NULL) {
  if (!is_preset_spec(preset)) {
    return(character())
  }
  lr <- .resolve_cell_padding_lr(cells_style, preset)
  sides <- .row_padding(cells_style, preset)
  sprintf(
    "(left: %spt, right: %spt, top: %spt, bottom: %spt)",
    .typst_num(lr[[1L]]),
    .typst_num(lr[[2L]]),
    .typst_num(sides[["top"]]),
    .typst_num(sides[["bottom"]])
  )
}

# ---------------------------------------------------------------------
# Borders / strokes
# ---------------------------------------------------------------------

# Map one resolved border triple to a typst stroke expression. `none` /
# NULL -> NULL; the caller skips emission. Solid strokes use the short
# `<width>pt + <paint>` form; dashed styles need the dict form. The
# paint is omitted for the default ink (typst's default black), exactly
# like the LaTeX backend omits `fg=` there.
.typst_stroke <- function(triple, down = FALSE) {
  if (is.null(triple) || identical(triple$style, "none")) {
    return(NULL)
  }
  width <- sprintf("%spt", .typst_num(triple$width %||% .tabular_rule_width))
  has_color <- !is.null(triple$color) &&
    !is.na(triple$color) &&
    nzchar(triple$color) &&
    !identical(triple$color, "currentColor") &&
    !.is_default_ink(triple$color)
  paint <- if (has_color) .typst_color(triple$color) else NULL
  if (identical(triple$style, "double")) {
    way <- if (down) ", down: true" else ""
    return(sprintf(
      "tabular-double(%s, %s%s)",
      width,
      paint %||% "black",
      way
    ))
  }
  dash <- switch(
    triple$style %||% "solid",
    dashed = "dashed",
    dotted = "dotted",
    dashdot = "dash-dotted",
    NULL
  )
  if (is.null(dash)) {
    if (is.null(paint)) {
      return(width)
    }
    return(sprintf("%s + %s", width, paint))
  }
  parts <- c(
    sprintf("thickness: %s", width),
    if (!is.null(paint)) sprintf("paint: %s", paint),
    sprintf("dash: \"%s\"", dash)
  )
  sprintf("(%s)", paste(parts, collapse = ", "))
}

# Typst has no double stroke. `tabular-double()` is one line of three times
# the width, painted with a tile that leaves the middle third open. A tile
# starts on the centre of the line, hence the shift by half a width. Typst
# before 0.13 calls it `pattern`. NULL when no rule is double.
#
# `tabular-double-edge()` draws the two lines on one side of a cell, from edge
# to edge. The cell's own line is then unseen, but still there: without it the
# neighbour's line would show between the two.
# ponytail: the frame of a table and its full-width rules are table lines, so
# a double one still runs on by 1.5 times the width of one line.
.typst_double_definition <- function(lines) {
  if (!any(grepl("tabular-double(", lines, fixed = TRUE))) {
    return(NULL)
  }
  c(
    "#let tabular-double(width, paint, down: false, inside: none) = {",
    "  if inside != none { return 0.1pt + rgb(0, 0, 0, 0) }",
    "  let tile = if sys.version < version(0, 13, 0) { pattern } else { tiling }",
    "  let long = 3000pt",
    "  let line = if down { (2 * width, long) } else { (long, 2 * width) }",
    "  let shift = if down { (width / 2, 0pt) } else { (0pt, width / 2) }",
    "  let size = if down { (3 * width, long) } else { (long, 3 * width) }",
    "  3 * width + tile(size: size, place(",
    "    dx: shift.at(0), dy: shift.at(1),",
    "    rect(width: line.at(0), height: line.at(1), fill: paint, stroke: none),",
    "  ))",
    "}",
    "#let tabular-double-edge(side, width, paint, inset, own) = {",
    "  if inset == none { return }",
    "  let pad = inset + own",
    "  let half = 1.5 * width",
    "  let (x, y) = (-pad.left, -pad.top)",
    "  let (wide, high) = (100% + pad.left + pad.right, 100% + pad.top + pad.bottom)",
    "  let line(gap) = if side in (\"left\", \"right\") {",
    "    let dx = if side == \"left\" { x } else { 100% + pad.right }",
    "    place(top + left, dx: dx - half + gap, dy: y, rect(width: width, height: high, fill: paint, stroke: none))",
    "  } else {",
    "    let dy = if side == \"top\" { y } else { 100% + pad.bottom }",
    "    place(top + left, dx: x, dy: dy - half + gap, rect(width: wide, height: width, fill: paint, stroke: none))",
    "  }",
    "  line(0pt) + line(2 * width)",
    "}"
  )
}

# Resolve a chrome border region to a typst stroke. No user override ->
# the canonical thin solid rule at the SSOT width. `style = "none"` ->
# NULL (caller skips the directive entirely).
.typst_chrome_stroke <- function(cs, region) {
  triple <- .chrome_border_at(cs, region)
  if (is.null(triple)) {
    return(sprintf("%spt", .typst_num(.tabular_rule_width)))
  }
  .typst_stroke(triple)
}

# A full-width standalone rule (`#line`) from a border triple, for the
# title-block edges and the footnote-opening rule. NULL / "none" -> no
# rule.
.typst_rule_line <- function(triple) {
  stroke <- .typst_stroke(triple)
  if (is.null(stroke)) {
    return(character())
  }
  c(
    sprintf("#line(length: 100%%, stroke: %s)", stroke),
    # Typst gives a line no height of its own.
    sprintf("#v(%spt)", .typst_num(.rule_pt(triple)))
  )
}

# Outer vertical frame edges from the body-borders manifest:
# `outer_left` (x = 0), `outer_right` (x = n). Table-level vlines are
# needed for the OUTER edges only, so the frame encloses the
# synthesized header-band rows that carry no per-cell stamps; the
# engine also stamps the outer layers on the edge BODY cells, whose
# per-cell strokes overlap these exactly (one visible line — the HTML
# backend's border-collapse hybrid, transplanted). Between-column
# `cols` rules ride the per-cell channel alone. The row range skips
# the in-table title cell (LaTeX parity: titles live outside the
# table there) and the footer block.
.typst_vline_directives <- function(
  body_borders,
  n_cols,
  n_title_rows,
  n_header_rows,
  nrow_body,
  x_offset = 0L
) {
  if (!is.list(body_borders) || length(body_borders) == 0L) {
    return(character())
  }
  start <- n_title_rows
  end <- n_header_rows + nrow_body
  vline <- function(x, triple) {
    stroke <- .typst_stroke(triple, down = TRUE)
    if (is.null(stroke)) {
      return(character())
    }
    sprintf(
      "  table.vline(x: %d, start: %d, end: %d, stroke: %s),",
      x,
      start,
      end,
      stroke
    )
  }
  out <- character()
  if (!is.null(body_borders$outer_left)) {
    out <- c(out, vline(0L + x_offset, body_borders$outer_left))
  }
  if (!is.null(body_borders$outer_right)) {
    out <- c(out, vline(n_cols + x_offset, body_borders$outer_right))
  }
  out
}

# ---------------------------------------------------------------------
# Inline AST renderer
# ---------------------------------------------------------------------

# Render an `inline_ast` to a single typst markup string. Walks every
# run in `ast@runs` recursively. Unknown run types fall through to
# their (escaped) `text` field.
.render_typst_inline <- function(ast, preserve = TRUE) {
  if (!is_inline_ast(ast)) {
    return("")
  }
  .render_typst_children(ast@runs, preserve, lead = TRUE, trail = TRUE)
}

# Render one AST run record to its typst markup. Recurses through
# `children` for wrapping types. `lead` / `trail` flag the run's
# line-edge position (only line-edge whitespace becomes a `~`
# non-breaking space; inter-run spaces stay breakable).
.render_typst_run <- function(
  run,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  type <- run$type
  switch(
    type,
    plain = .typst_escape_text_run(run$text %||% "", preserve, lead, trail),
    bold = paste0(
      "#text(weight: \"bold\")[",
      .render_typst_children(run$children, preserve, lead, trail),
      "]"
    ),
    italic = paste0(
      "#text(style: \"italic\")[",
      .render_typst_children(run$children, preserve, lead, trail),
      "]"
    ),
    sup = paste0(
      "#super[",
      .render_typst_children(run$children, preserve, lead, trail),
      "]"
    ),
    sub = paste0(
      "#sub[",
      .render_typst_children(run$children, preserve, lead, trail),
      "]"
    ),
    # Raw takes a STRING (its own font handling); nested markup inside a
    # code run has no typst equivalent, so the children flatten to text
    # (parity with `\texttt`, which also renders children as-is).
    code = sprintf(
      "#raw(\"%s\")",
      .typst_escape_str(paste(.leaf_text(run$children), collapse = ""))
    ),
    link = .render_typst_link(run, preserve, lead, trail),
    span = .typst_wrap_text_props(
      .inline_off(
        .render_typst_children(run$children, preserve, lead, trail),
        run$node,
        bold = "#text(weight: \"regular\")[%s]",
        italic = "#text(style: \"normal\")[%s]"
      ),
      run$node
    ),
    image = sprintf(
      # As in Word, a picture stands on the line of the text. One that is
      # taller than the letters uses the room below them too, down to the
      # bottom edge of the line, so that it does not make the row taller.
      "#context box(baseline: calc.max(0pt, calc.min(%sem.to-absolute(), %sin - %sem.to-absolute())), image(\"%s\", width: %sin, height: %sin, alt: \"%s\"))",
      .typst_num(round(0.3 * .line_ratio(), 4L)),
      .typst_num(round(run$height, 3L)),
      .typst_num(round(0.7 * .line_ratio(), 4L)),
      run$name,
      .typst_num(round(run$width, 3L)),
      .typst_num(round(run$height, 3L)),
      .typst_escape_str(run$alt)
    ),
    newline = " \\ ",
    .typst_escape_text_run(run$text %||% "", preserve, lead, trail)
  )
}

# Escape a plain-text run and, when preserving, rewrite significant
# whitespace runs into `~` non-breaking spaces (typst's markup NBSP).
.typst_escape_text_run <- function(
  text,
  preserve,
  lead = TRUE,
  trail = TRUE
) {
  out <- .escape_text_run(text, .typst_escape, "~", preserve, lead, trail)
  # Typst's lexer collapses literal U+00A0 runs; `~` always prints.
  gsub(.nbsp, "~", out, fixed = TRUE)
}

# Render the children of a wrapping run.
.render_typst_children <- function(
  children,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  .render_ast_children(children, .render_typst_run, preserve, lead, trail)
}

# Render a link run as `#link("url")[text]`.
.render_typst_link <- function(
  run,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  text <- .render_typst_children(run$children, preserve, lead, trail)
  href <- run$href %||% ""
  sprintf("#link(\"%s\")[%s]", .typst_escape_str(href), text)
}

# ---------------------------------------------------------------------
# Escaping helpers
# ---------------------------------------------------------------------

# Typst-escape a string for safe insertion into MARKUP context. Every
# character with markup meaning is backslash-escaped (typst treats a
# backslash before any symbol as a literal escape): the strong/emph
# markers (`*`, `_`), code/math/label/ref sigils (`` ` ``, `$`, `#`,
# `<`, `>`, `@`), list/term markers (`-`, `+`, `/`), headings (`=`),
# content brackets and code braces (`[`, `]`, `{`, `}`), the NBSP
# shorthand (`~`), and backslash itself. Straight quotes and `...` are
# escaped too, or typst would curl them and print an ellipsis; so is the
# dot of a leading `1. `, which would start a numbered list, and `;`,
# which would vanish after a command such as `#super[2]`.
# NULL / NA / length-0 collapse to the empty string.
.typst_escape <- function(text) {
  if (is.null(text) || length(text) == 0L) {
    return("")
  }
  text <- as.character(text)
  text[is.na(text)] <- ""
  text <- gsub(
    "([\\\\`#\\$\\*_<>@=\\+/\\[\\]~\\{\\}\"';-])",
    "\\\\\\1",
    text,
    perl = TRUE
  )
  text <- gsub("...", "\\.\\.\\.", text, fixed = TRUE)
  # Right after a command such as `#text(style: "italic")[n]`, a bracket or a
  # dot would go on with that command instead of being printed.
  text <- sub("^([(.])", "\\\\\\1", text)
  # A long word may break at a zero-width space. Typst counts the letter
  # before such a space as part of it and lets it stick out of the line, so
  # an empty box stands between the two.
  text <- gsub("\u200b", "#box[];\u200b", text, fixed = TRUE)
  sub("^(\\s*\\d+)\\.(?=\\s|$)", "\\1\\\\.", text, perl = TRUE)
}

# Box every word of escaped markup that holds a hyphen or a slash, where
# typst would otherwise break the line. A word longer than its line still
# breaks inside the box.
.typst_box_words <- function(markup) {
  gsub(
    "((?:\\\\\\S|[^\\\\\\s\\[\\]~#])+?\\\\[-/](?:\\\\\\S|[^\\\\\\s\\[\\]~#])+)",
    "#box[\\1]",
    markup,
    perl = TRUE
  )
}

# Split a leading / trailing run of U+00A0 decimal padding off a cell.
#
# VERSION NOTE (the reason this helper exists). `engine_decimal()` pads
# every `align = "decimal"` cell with U+00A0 to one uniform column
# width, and `align.R` projects "decimal" to `halign = "center"` — a
# no-op only while every cell keeps that same rendered width. Emitting
# the padding as literal NBSP breaks that invariant twice over:
#
# * typst < 0.13 (e.g. Quarto 1.6's bundled 0.11.0, the
#   `.tabular_min_typst_version` floor) trims an EDGE run of U+00A0 at
#   line layout — U+00A0 is Unicode `White_Space` — so every row
#   re-centres on its own trimmed width;
# * every typst (verified on 0.11.0 AND 0.14.2) can lex an INTERIOR
#   literal NBSP run in markup as collapsible source whitespace.
#
# So the emission never relies on literal NBSP at all: edge runs are
# re-expressed as per-cell `inset:` (geometry no renderer can trim) and
# interior ones as the `~` shorthand (markup that never collapses).
# One emission, correct on every supported typst — no version branch,
# because a `.typ` file compiles standalone and the binary that will
# compile it is unknowable at emit time. Verified pixel-identical
# alignment under both 0.11.0 and 0.14.2.
#
# Returns list(lead, body, trail): the run lengths and the stripped
# text. An NA cell carries no padding.
.typst_split_edge_pad <- function(s) {
  if (is.na(s) || !grepl(.nbsp, s, fixed = TRUE)) {
    return(list(lead = 0L, body = s, trail = 0L))
  }
  lead <- attr(
    regexpr(paste0("^", .nbsp, "*"), s, perl = TRUE),
    "match.length"
  )
  body <- substring(s, lead + 1L)
  trail <- attr(
    regexpr(paste0(.nbsp, "*$"), body, perl = TRUE),
    "match.length"
  )
  body <- substring(body, 1L, nchar(body) - trail)
  list(lead = lead, body = body, trail = trail)
}

# Cell-level escape — full typst escape PLUS `\n` (and `\r\n`) -> a
# typst linebreak so multi-line strings emitted by engine_decimal
# render as proper line breaks inside cells. The auto-footnote marker
# sentinel is peeled before escaping and re-attached as `#super[]`.
.typst_escape_cell <- function(text, preserve = TRUE) {
  if (is.null(text) || length(text) == 0L) {
    return("")
  }
  text <- as.character(text)
  text[is.na(text)] <- ""
  peeled <- .fn_peel(text)
  text <- .typst_escape(peeled$base)
  text <- gsub("\r\n", "\n", text, fixed = TRUE)
  # Any remaining U+00A0 (interior decimal gaps; the edge runs were
  # split off at the call site) becomes the `~` shorthand: typst's
  # lexer treats a literal NBSP run in markup as collapsible source
  # whitespace, but `~` always renders one non-breaking space.
  text <- gsub(.nbsp, "~", text, fixed = TRUE)
  # `~` is typst's non-breaking space; inserted post-escape so it is not
  # rewritten to `\~`. Single interior spaces stay breakable. The line
  # break comes after it: a space of its own turned into `~` would read
  # as an escaped tilde and print (#86).
  if (isTRUE(preserve)) {
    text <- .preserve_ws(text, "~")
  } else {
    # "collapse" cannot rely on typst's native markup folding here: the
    # call-site no-wrap hardening rewrites every remaining space to `~`
    # (non-breaking) before typst sees the markup, which would freeze a
    # 2+ run verbatim. Fold runs at this chokepoint so "collapse" means
    # the same thing it does on the RTF / HTML / LaTeX / MD paths.
    text <- gsub(" {2,}", " ", text)
  }
  text <- gsub("\n", " \\ ", text, fixed = TRUE)
  if (any(peeled$has)) {
    text[peeled$has] <- paste0(
      text[peeled$has],
      "#super[",
      .typst_escape(peeled$marker[peeled$has]),
      "]"
    )
  }
  text
}

# Escape a string for a typst STRING literal ("..."): backslash and
# double quote only.
.typst_escape_str <- function(x) {
  if (is.null(x) || length(x) == 0L) {
    return("")
  }
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("\\", "\\\\", x, fixed = TRUE)
  gsub("\"", "\\\"", x, fixed = TRUE)
}

# ---------------------------------------------------------------------
# Prelude — page geometry, chrome bands, fonts
# ---------------------------------------------------------------------

# Self-contained document prelude, driven by the preset_spec carried on
# `grid@metadata$preset`. The standalone `emit(spec, "out.typ")` path
# uses this as-is so the .typ compiles on its own via `typst compile`.
#
# Preset properties consumed:
#
# * `font_size`    -> `#set text(size: Xpt)`
# * `font_family`  -> `#set text(font: (...))` via the shared font-stack
#                     resolver; typst walks the fallback array natively
#                     (its analogue of a CSS font-family stack).
# * `orientation`  -> `#set page(flipped: true)` for landscape.
# * `paper_size`   -> `#set page(paper: "...")`.
# * `margins`      -> `#set page(margin: (...))` (CSS shorthand).
# The `paginate(continuation = )` text on every continued page. A repeated
# table header is the same on each page, so it cannot hold the text itself.
# It holds an invisible spot instead (`<tabular-head>`), and the page draws
# the text there, in the blank line above the table. A page on which a table
# starts (`<tabular-start>`) gets none.
.typst_continuation <- function(text, ratio) {
  text <- as.character(text %||% "")
  if (length(text) == 0L || !nzchar(text[[1L]])) {
    return(character())
  }
  c(
    "  foreground: context {",
    "    let here-only(x) = query(x).filter(m => m.location().page() == here().page())",
    "    if here-only(<tabular-start>).len() == 0 {",
    "      for m in here-only(<tabular-head>) {",
    "        let p = m.location().position()",
    sprintf(
      "        place(top + left, dx: p.x, dy: p.y - %sem, text(style: \"italic\")[%s])",
      .typst_num(ratio),
      .typst_escape(text[[1L]])
    ),
    "      }",
    "    }",
    "  },"
  )
}

.typst_prelude <- function(
  preset = NULL,
  pagehead_ast = NULL,
  pagefoot_ast = NULL,
  cs = NULL,
  continuation = NULL,
  spare = 0
) {
  if (is.null(preset) || !is_preset_spec(preset)) {
    preset <- preset_spec()
  }
  size <- tryCatch(
    as.numeric(.effective_font_size(preset)),
    error = function(e) .latex_default_class_pt
  )
  if (length(size) != 1L || !is.finite(size)) {
    size <- .latex_default_class_pt
  }
  # Anchor the running bands to the BODY edges, not fixed page
  # positions (typst's default `header-ascent` / `footer-descent` is
  # 30% of the margin, which floats the bands away from the body as
  # the margin grows). Both bands hug the margin lines, matching the
  # RTF (`\headery` / `\footery`) and DOCX (`w:header` / `w:footer`)
  # placement and the LaTeX backend's fancyhdr geometry:
  #
  # * Header: the band's BOTTOM edge sits exactly on the top-margin
  #   line (ascent = 0) and rows grow upward into the margin (the
  #   band is bottom-anchored); the one-blank-line gap to the title
  #   is the engine's `above_title` reservation inside the body.
  # * Footer: LaTeX puts the first baseline one line (`\footskip`) under
  #   the bottom-margin line. Typst measures descent to the line-box TOP,
  #   which is 0.7 of a line above its baseline, so descent is the other
  #   0.3. Rows 2+ flow downward into the margin (see the `#align(top)`
  #   in `.typst_page_band_arg`).
  ratio <- .line_ratio(.effective_font_family(preset))
  footer_descent_pt <- round(0.3 * ratio * size - spare, 2L)
  page_args <- c(
    sprintf("  paper: \"%s\",", .typst_paper(preset@paper_size)),
    if (identical(preset@orientation, "landscape")) "  flipped: true,",
    sprintf("  margin: %s,", .typst_margin_dict(preset@margins, spare)),
    if (.page_band_is_populated(pagehead_ast)) {
      "  header-ascent: 0pt,"
    },
    if (.page_band_is_populated(pagefoot_ast)) {
      sprintf("  footer-descent: %spt,", .typst_num(footer_descent_pt))
    },
    .typst_page_band_arg(pagehead_ast, head = TRUE, cs = cs, size = size),
    .typst_page_band_arg(pagefoot_ast, head = FALSE, cs = cs, size = size),
    .typst_continuation(continuation, ratio)
  )
  # Vertical metrics follow TeX's strut model so the line pitch is
  # deterministic and matches the LaTeX backend (and the engine's page
  # budgeting) exactly: every line box is `font_size * .line_ratio()`
  # tall, split 0.7 above / 0.3 below the baseline (TeX's \strutbox
  # proportions), with ZERO leading between lines. Typst's defaults
  # (cap-height top edge, baseline bottom edge, 0.65em leading) make
  # single-line table rows ~40% shorter than LaTeX's, drifting the
  # per-page row counts far from the other paged backends.
  top_edge <- round(0.7 * ratio, 4L)
  bottom_edge <- round(0.3 * ratio, 4L)
  c(
    "// Generated by the R package tabular. Compiles standalone:",
    "//   typst compile <file>.typ   (or: quarto typst compile <file>.typ)",
    "#set page(",
    page_args,
    ")",
    sprintf(
      "#set text(font: %s, size: %spt, top-edge: %sem, bottom-edge: -%sem)",
      .typst_font_array(.effective_font_family(preset)),
      .typst_num(size),
      .typst_num(top_edge),
      .typst_num(bottom_edge)
    ),
    .typst_box_line(bottom_edge),
    "#set par(leading: 0em, spacing: 0em)",
    # Zero inter-block spacing is the `\parskip=0pt` parity line: title /
    # footnote lines and the explicit `#v()` pads stack at the normal
    # line pitch, with every gap carried by an explicit pad.
    "#set block(spacing: 0pt)"
  )
}

# Resolve a font_family input to a typst font tuple via the shared
# stack resolver (typst walks the array natively at compile time).
.typst_font_array <- function(font_family) {
  chain <- .resolve_font_stack(font_family, "typst")
  if (length(chain) == 0L) {
    chain <- "mono"
  }
  quoted <- vapply(
    chain,
    function(f) sprintf("\"%s\"", .typst_escape_str(f)),
    character(1L)
  )
  sprintf("(%s,)", paste(quoted, collapse = ", "))
}

# Map a preset paper_size to typst's paper identifier.
.typst_paper <- function(paper) {
  switch(
    paper,
    letter = "us-letter",
    legal = "us-legal",
    a4 = "a4",
    paper
  )
}

# Expand a CSS-shorthand margin vector to the typst `margin:` dict.
# Each value routes through `.parse_dim` so numeric inches and
# character units (in/cm/mm/pt/pc) format consistently.
.typst_margin_dict <- function(m, spare = 0) {
  parsed <- lapply(seq_along(m), function(i) {
    .parse_dim(m[[i]], allow_percent = FALSE)
  })
  fmt <- function(p) .dim_format(p)
  if (spare > 0) {
    parsed <- parsed[list(c(1, 1, 1, 1), c(1, 2, 1, 2), 0, 1:4)[[length(m)]]]
    return(sprintf(
      "(top: %s, right: %s, bottom: %s + %spt, left: %s)",
      fmt(parsed[[1L]]),
      fmt(parsed[[2L]]),
      fmt(parsed[[3L]]),
      .typst_num(spare),
      fmt(parsed[[4L]])
    ))
  }
  if (length(parsed) == 1L) {
    return(fmt(parsed[[1L]]))
  }
  if (length(parsed) == 2L) {
    return(sprintf(
      "(top: %s, bottom: %s, left: %s, right: %s)",
      fmt(parsed[[1L]]),
      fmt(parsed[[1L]]),
      fmt(parsed[[2L]]),
      fmt(parsed[[2L]])
    ))
  }
  sprintf(
    "(top: %s, right: %s, bottom: %s, left: %s)",
    fmt(parsed[[1L]]),
    fmt(parsed[[2L]]),
    fmt(parsed[[3L]]),
    fmt(parsed[[4L]])
  )
}

# One `header:` / `footer:` page argument from a resolved page band.
# Three slots ride a `1fr/1fr/1fr` grid (left / centre / right); the
# whole content is a `context` block so the `{page}` / `{npages}`
# counter substitutions resolve. The rule under the header band
# (`pagehead_bottom`) / above the footer band (`pagefoot_top`) rides a
# full-width `#line`. Empty band -> no argument (typst's default page
# has no header/footer, the `\pagestyle{empty}` parity).
.typst_page_band_arg <- function(band, head, cs = NULL, size = 11) {
  if (!.page_band_is_populated(band)) {
    return(character())
  }
  surface <- if (head) "pagehead" else "pagefoot"
  slots <- vapply(
    c("left", "center", "right"),
    function(s) {
      txt <- .typst_band_slot_text(band[[s]], head = head)
      node <- .chrome_surface_at_slot(cs, surface, slot = s)
      if (nzchar(txt) && is_style_node(node)) {
        txt <- .typst_wrap_text_props(txt, node)
      }
      fill <- .typst_fill(node)
      if (is.null(fill)) {
        sprintf("[%s]", txt)
      } else {
        sprintf("grid.cell(fill: %s)[%s]", fill, txt)
      }
    },
    character(1L)
  )
  rule_region <- if (head) "pagehead_bottom" else "pagefoot_top"
  rule <- .typst_rule_line(.chrome_border_at(cs, rule_region))
  grid_lines <- c(
    # The page bands typeset at the body size (fancyhdr parity: the
    # chrome must not print larger than an 8pt table).
    sprintf("    #set text(size: %spt)", .typst_num(size)),
    "    #grid(",
    # Three equal parts keep a centre slot in the middle of the page.
    # Without one, a long left slot may use the free room.
    if (identical(slots[["center"]], "[]")) {
      "      columns: (1fr, auto, auto),"
    } else {
      "      columns: (1fr, 1fr, 1fr),"
    },
    "      align: (left, center, right),",
    sprintf("      %s,", paste(slots, collapse = ", ")),
    "    )"
  )
  key <- if (head) "header" else "footer"
  body <- if (head) {
    c(grid_lines, if (length(rule) > 0L) paste0("    ", rule))
  } else {
    c(if (length(rule) > 0L) paste0("    ", rule), grid_lines)
  }
  # Anchor the band content to the BODY edge of the margin box: the
  # header bottom-aligns (extra rows stack upward, away from the body),
  # the footer top-aligns (extra rows stack downward). Pairs with the
  # `header-ascent` / `footer-descent` page arguments in the prelude.
  edge <- if (head) "bottom" else "top"
  c(
    sprintf("  %s: context [", key),
    sprintf("    #align(%s)[", edge),
    body,
    "    ]",
    "  ],"
  )
}

# Collapse N rows of one slot's inline_asts to a single typst fragment.
# Rows join with typst linebreaks; pagehead reverses index order (so
# index 1 ends up at the bottom of the header zone, body edge);
# pagefoot keeps forward order (index 1 at the top, body edge). Token
# substitution (`{page}` / `{npages}` -> page counters) runs per-cell
# after the inline render.
.typst_band_slot_text <- function(slot_asts, head) {
  if (length(slot_asts) == 0L) {
    return("")
  }
  order <- if (head) rev(seq_along(slot_asts)) else seq_along(slot_asts)
  parts <- vapply(
    order,
    function(i) {
      ast <- slot_asts[[i]]
      if (!is_inline_ast(ast) || length(ast@runs) == 0L) {
        return("")
      }
      .typst_resolve_page_tokens(.typst_box_words(.render_typst_inline(ast)))
    },
    character(1L)
  )
  paste(parts, collapse = " \\ ")
}

# Substitute the backend-phase `{page}` and `{npages}` tokens inside a
# flat typst fragment. `.render_typst_inline` escapes braces in plain
# text, so the tokens arrive here as `\{page\}` / `\{npages\}`; we
# match the escaped form and swap in the counter expressions (the
# enclosing page band is a `context` block, so the bare counter calls
# resolve). `final()` is the whole-document page total — typst's
# `\pageref{LastPage}`. Idempotent on text that contains neither token.
.typst_resolve_page_tokens <- function(text) {
  text <- gsub(
    "\\{npages\\}",
    "#counter(page).final().first()",
    text,
    fixed = TRUE
  )
  gsub(
    "\\{page\\}",
    "#counter(page).display()",
    text,
    fixed = TRUE
  )
}

# ---------------------------------------------------------------------
# Numbers + colours
# ---------------------------------------------------------------------

# Trim-formatted number for typst source (never scientific).
.typst_num <- function(x) {
  format(x, trim = TRUE, scientific = FALSE)
}

# Map a colour to a typst paint expression. A CSS hex passes straight
# into `rgb()`; any other value R can resolve (named colours) converts
# through `grDevices::col2rgb()` to hex; an unresolvable value degrades
# to black rather than emitting a typst compile error.
.typst_color <- function(color) {
  col <- as.character(color)[[1L]]
  if (grepl("^#[0-9A-Fa-f]{6}$", col) || grepl("^#[0-9A-Fa-f]{3}$", col)) {
    return(sprintf("rgb(\"%s\")", col))
  }
  hex <- tryCatch(
    {
      v <- grDevices::col2rgb(col)
      sprintf("#%02x%02x%02x", v[1L, 1L], v[2L, 1L], v[3L, 1L])
    },
    error = function(e) NULL
  )
  if (is.null(hex)) {
    return("black")
  }
  sprintf("rgb(\"%s\")", hex)
}

# ---------------------------------------------------------------------
# Register with the backend dispatcher
# ---------------------------------------------------------------------

.register_backend("typst", backend_typst)
