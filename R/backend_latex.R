# backend_latex.R — LaTeX backend using the `tabularray`
# environment. Consumes a resolved `tabular_grid` and writes a
# self-contained UTF-8 `.tex` document that compiles via
# `xelatex` / `lualatex` (the latter two preferred for full
# UTF-8 + system-font support; `pdflatex` works for ASCII-only
# input).
#
# Why tabularray. The `tabularray` package (LaTeX, LPPL) gives
# us what regulatory-grade tables need:
#
# * **Decimal alignment** via `Q[si=...]` column specs (wraps
#   `siunitx`'s `\sisetup`).
# * **Per-cell colspan/rowspan** via `\SetCell[c=N,r=M]{...}` —
#   so header bands route their rules cleanly without manual
#   `\cline` bookkeeping.
# * **Multi-line cells** with `[t]` cell-type + `\\` inside.
# * **Long-table pagination** via the `longtblr` environment
#   (header repeats on continuation pages automatically).
# * **Booktabs-compatible rule weights** without needing
#   booktabs itself; rule placement is declarative.
#
# Output layout — ONE `longtblr` per (subgroup x panel) group, with
# `\clearpage` between groups. tabularray paginates the body natively;
# the title block repeats at the top of every physical page via the
# `firsthead`/`middlehead`/`lasthead` templates and the footnotes via
# `firstfoot`/`middlefoot`/`lastfoot` (a `minipage` at table width).
# Header bands + column-labels row repeat through `longtblr`'s `rowhead`
# mechanism, and the keep-with-next mask drives `\\*` so groups are not
# split across a page break. The program-path band + page numbers ride
# the fancyhdr page header/footer (`.latex_pagestyle_block`).
#
# This replaces the older "one `longtblr` per estimated page, joined by
# `\newpage`, titles/footnotes on page 1 only" manual-pagination model.
# Tradeoff: tabularray buffers and re-measures the whole table body, so
# compile cost grows super-linearly with row count. `.latex_warn_long_table`
# warns past a threshold; very long listings should chunk via
# `subgroup()` / `paginate(panels=)` or render to RTF/DOCX. Recommend
# xelatex/lualatex (dynamic memory; the tinytex default the preamble
# targets) over pdflatex for large tables.
#
# Inline ASTs (cell text, titles, footnotes, col labels) render
# through `.render_latex_inline()` — a recursive walker over
# the `inline_ast@runs` list:
#
#   plain    -> escaped text (`\` `{` `}` `&` `%` `$` `#` `_`
#               `~` `^` swapped for their TeX escapes)
#   bold     -> \textbf{...}
#   italic   -> \textit{...}
#   sup      -> \textsuperscript{...}
#   sub      -> \textsubscript{...}
#   code     -> \texttt{...}
#   link     -> \href{url}{text}    (requires hyperref)
#   span     -> children only       (no LaTeX equivalent for inline styles)
#   newline  -> \\                  (inside cells — needs cell type [t])

# ---------------------------------------------------------------------
# Backend entry — receives the resolved grid + a writable file path
# ---------------------------------------------------------------------

# Render `grid` to a self-contained UTF-8 .tex file. Called by
# `emit()` via the backend registry. Returns the file path
# invisibly.
backend_latex <- function(grid, file) {
  lines <- .render_latex_doc(grid, file)
  writeLines(lines, file, useBytes = FALSE)
  invisible(file)
}

# ---------------------------------------------------------------------
# Document shell + page composition
# ---------------------------------------------------------------------

# Compose the full LaTeX document: preamble + \begin{document} +
# per-page table block + \end{document}. Returns a character
# vector of lines ready for `writeLines()`. A figure writes its images
# next to `file`; a table does no I/O.
#
# Several grids share one preamble. It carries the page setup of the first;
# every other grid starts with commands that change to its own.
.render_latex_doc <- function(grids, file = NULL) {
  grids <- .as_grids(grids)
  .write_cell_images(grids, file, ".tex")
  first <- grids[[1L]]@metadata
  preamble <- .latex_preamble(
    preset = first$preset,
    pagehead_ast = first$pagehead_ast,
    pagefoot_ast = first$pagefoot_ast,
    border_color_defs = unique(unlist(
      lapply(grids, .latex_color_definitions),
      use.names = FALSE
    )),
    cs = first$chrome_style %||% chrome_style(),
    bands = any(vapply(grids, .grid_has_bands, logical(1L)))
  )
  body <- lapply(seq_along(grids), function(i) {
    grid <- grids[[i]]
    c(
      if (i > 1L) .latex_change_setup(grid@metadata),
      if (.is_figure_grid(grid)) {
        .latex_figure_body(grid, file)
      } else {
        .latex_table_body(grid)
      }
    )
  })
  body <- unlist(body, use.names = FALSE)
  c(
    preamble,
    .latex_dash_definitions(body),
    .latex_cell_font_definitions(c(preamble, body)),
    # The body font size is set right after \begin{document} (never in the
    # preamble, where \begin{document}'s implicit \normalsize discards it).
    "\\begin{document}",
    .latex_body_font_size_line(first$preset),
    body,
    "\\end{document}"
  )
}

# The `\definecolor` lines a grid needs: its rules and, in a table, its cells.
.latex_color_definitions <- function(grid) {
  if (.is_figure_grid(grid)) {
    return(.latex_border_color_definitions(grid@metadata))
  }
  c(
    .latex_border_color_definitions(grid@metadata, .latex_cell_nodes(grid)),
    .latex_fill_definitions(grid)
  )
}

.grid_has_bands <- function(grid) {
  .page_band_is_populated(grid@metadata$pagehead_ast) ||
    .page_band_is_populated(grid@metadata$pagefoot_ast)
}

# Start a page with the paper, margins, font and running bands of another
# grid. `\newgeometry` puts the paper of the preamble back before it reads
# its options, so the new paper goes into the command it does that with.
# pdfLaTeX picks its fonts with packages, which only a preamble can load, so
# there the font of the first grid stays.
.latex_change_setup <- function(meta) {
  preset <- meta$preset
  if (is.null(preset) || !is_preset_spec(preset)) {
    preset <- preset_spec()
  }
  paper <- .rtf_paper_twips(preset@paper_size, preset@orientation)
  chrome <- .latex_pagestyle_block(
    meta$pagehead_ast,
    meta$pagefoot_ast,
    preset,
    cs = meta$chrome_style %||% chrome_style()
  )
  chain <- .resolve_font_stack(.effective_font_family(preset), "latex")
  c(
    "\\clearpage",
    "\\makeatletter",
    paste0(
      "\\g@addto@macro\\Gm@restore@org{",
      sprintf("\\setlength{\\paperwidth}{%gin}", paper$width / 1440),
      sprintf("\\setlength{\\paperheight}{%gin}", paper$height / 1440),
      "\\setlength{\\Gm@layoutwidth}{\\paperwidth}",
      "\\setlength{\\Gm@layoutheight}{\\paperheight}}"
    ),
    "\\makeatother",
    sprintf(
      "\\newgeometry{%s}",
      paste(
        c(.latex_margin_opts(preset@margins), chrome$geometry),
        collapse = ", "
      )
    ),
    "\\ifdefined\\pdfpagewidth",
    "  \\pdfpagewidth=\\paperwidth \\pdfpageheight=\\paperheight",
    "\\else",
    "  \\pagewidth=\\paperwidth \\pageheight=\\paperheight",
    "\\fi",
    "\\ifPDFTeX\\else",
    .latex_fontspec_cascade(chain),
    "\\fi",
    chrome$style,
    # fancyhdr keeps the width of the first page it saw.
    "\\ifdefined\\headwidth\\setlength{\\headwidth}{\\textwidth}\\fi",
    .latex_body_font_size_line(preset)
  )
}

# The body of a table grid: one block per panel, each on a page of its own.
.latex_table_body <- function(grid) {
  pages <- grid@pages
  total <- length(pages)
  meta <- grid@metadata
  if (!.grid_has_columns(grid)) {
    return(.render_latex_empty(grid))
  }

  # Warn once when the whole table is long enough that tabularray's
  # whole-table buffering may make the compile slow (see file header).
  .latex_warn_long_table(meta$nrow_data %||% total)

  cs <- meta$chrome_style %||% chrome_style()
  panels <- .group_pages_into_panels(pages)
  body <- list()
  for (k in seq_along(panels)) {
    if (k > 1L) {
      body[[length(body) + 1L]] <- "\\clearpage"
    }
    body[[length(body) + 1L]] <- .render_latex_panel(panels[[k]], meta, cs)
  }
  unlist(body, use.names = FALSE)
}

# tabularray has no dash-dot rule and draws a style it does not know as a
# solid line, so a table that uses one gets the definition.
.latex_dash_definitions <- function(body) {
  if (any(grepl("dashdotted", body, fixed = TRUE))) {
    "\\NewTblrDashStyle{dashdotted}{on 3pt off 2pt on 0.6pt off 2pt}"
  }
}

# `\tabularfont{<name>}` switches to a font of a cell. It is defined for the
# fonts in use: the first of the stack that the computer has. pdfLaTeX cannot
# load a font by name, so there the class of the font decides.
.latex_cell_font_definitions <- function(body) {
  used <- regmatches(
    body,
    gregexpr("(?<=\\\\tabularfont\\{)[^}]+", body, perl = TRUE)
  )
  used <- unique(unlist(used))
  if (length(used) == 0L) {
    return()
  }
  define <- function(name, switch) {
    sprintf(
      "  \\expandafter\\def\\csname tabularfont@%s\\endcsname{%s}",
      name,
      switch
    )
  }
  old <- vapply(
    used,
    \(name) {
      switch(
        .font_generic_class(name),
        mono = "\\ttfamily",
        sans = "\\sffamily",
        serif = "\\rmfamily",
        ""
      )
    },
    ""
  )
  new <- vapply(
    used,
    \(name) {
      chain <- .resolve_font_stack(name, "latex")
      Reduce(
        \(font, rest) {
          sprintf(
            "\\IfFontExistsTF{%s}{%s}{%s}",
            font,
            sprintf("\\fontspec{%s}", font),
            rest
          )
        },
        chain,
        "",
        right = TRUE
      )
    },
    ""
  )
  c(
    "\\ifPDFTeX",
    define(used, old),
    "\\else",
    define(used, new),
    "\\fi",
    "\\newcommand{\\tabularfont}[1]{\\csname tabularfont@#1\\endcsname}"
  )
}

# ---------------------------------------------------------------------
# Figure rendering (metadata$content_type == "figure")
# ---------------------------------------------------------------------

# The body of a figure: one page per plot with the title block, the
# `\includegraphics` of an image SIDECAR written next to the `.tex`, and
# the footnote block. The image rides a fixed-height `minipage` whose inner
# vertical position (t/c/b) carries valign and whose `\centering` family
# carries halign. `\clearpage` separates pages. Writes the sidecars as a
# side effect (PDF compiles them from the same temp dir; a `.tex` emit
# keeps them next to the file).
.latex_figure_body <- function(grid, file) {
  meta <- grid@metadata
  pages <- grid@pages
  cs <- meta$chrome_style %||% chrome_style()

  stem <- tools::file_path_sans_ext(basename(file))
  out_dir <- dirname(file)
  sidecars <- character(0)

  # Inter-section blank-line pads, resolved once from the spacing gaps
  # (`style()` per-surface override wins, else the preset `spacing` gap).
  # `{\strut\par}` is one full-height blank line; an empty paragraph
  # collapses to zero height under `\parskip=0pt`. Footnotes follow the
  # full-height image minipage, so they sit at the page bottom (the figure
  # is not a longtable, so there is no foot template to route through).
  blank_line <- "{\\strut\\par}"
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
      body[[length(body) + 1L]] <- "\\clearpage"
    }
    sidecar_name <- .figure_sidecar_name(stem, i, pg, meta)
    writeBin(pg$image_bytes, file.path(out_dir, sidecar_name))
    sidecars <- c(sidecars, file.path(out_dir, sidecar_name))
    title_block <- .render_latex_title_block(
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
    foot_block <- .render_latex_footnote_block(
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
      .latex_figure_image_block(pg, sidecar_name),
      foot_part
    )
  }

  .figure_inform_sidecars(out_dir, sidecars, ".tex")
  unlist(body, use.names = FALSE)
}

# One figure image placed in the page's body with `\vfill` glue.
#
# valign maps to the glue around the image: top = image then \vfill (image
# rides the top, footnotes pushed to the page bottom); middle = \vfill image
# \vfill (image centred, footnotes at the bottom); bottom = \vfill image
# (image hugs the bottom). halign is the alignment command
# (\raggedright / \centering / \raggedleft). keepaspectratio is a safety net
# (the drawn dims already match the image aspect).
#
# Why \vfill, not a fixed-height `\begin{minipage}[c][<box>in][c]`: the
# row-based box height reconstructs to almost exactly `\textheight`, but it
# cannot match LaTeX's true vertical metrics (minipage glue, the running
# header / footer band heights), so it tips just over the page and spills the
# figure footnotes onto a second page (one KM per arm rendered 2 pages, not
# 1). `\vfill` is shrinkable glue: it absorbs whatever slack remains, so the
# figure can never overflow. Returns a character vector of body lines.
.latex_figure_image_block <- function(pg, sidecar_name) {
  place <- pg$place %||% list(halign = "center", valign = "middle")
  hcmd <- switch(
    place$halign %||% "center",
    left = "\\raggedright ",
    center = "\\centering ",
    right = "\\raggedleft ",
    "\\centering "
  )
  inc <- sprintf(
    "\\includegraphics[width=%.2fin,height=%.2fin,keepaspectratio]{%s}",
    pg$draw_w_in,
    pg$draw_h_in,
    sidecar_name
  )
  img <- sprintf("{\\noindent%s%s\\par}", hcmd, inc)
  switch(
    place$valign %||% "middle",
    top = c(img, "\\vfill"),
    bottom = c("\\vfill", img),
    c("\\vfill", img, "\\vfill")
  )
}

# Render the LaTeX skeleton for a spec whose grid has zero pages
# (empty data + no body content). Titles + footnotes still
# appear; the table block is replaced with an `\emph{(no rows)}`
# marker so the reader sees the table exists but is empty.
.render_latex_empty <- function(grid) {
  meta <- grid@metadata
  cs <- meta$chrome_style %||% chrome_style()
  msg <- if (is.null(meta$empty_text_ast)) {
    .tabular_empty_text_default
  } else {
    .render_latex_inline(meta$empty_text_ast)
  }
  c(
    .render_latex_title_block(meta$titles_ast, preset = meta$preset, cs = cs),
    "",
    paste0("{\\centering ", msg, "}"),
    "",
    .render_latex_footnote_block(
      meta$footnotes_ast,
      preset = meta$preset,
      cs = cs
    )
  )
}

# Concatenate a panel's page slices into one body — delegates to the
# shared `.concat_panel_body()` in as_grid.R (also used by the RTF and
# Typst panel renderers).
.latex_concat_panel_body <- function(panel_pages) {
  .concat_panel_body(panel_pages)
}

# Render one panel as ONE `longtblr`. The title block rides the
# firsthead/middle/lasthead templates and the footnotes ride
# firstfoot/middle/lastfoot (re-declared just before the table so each
# panel carries its own), so both repeat on every physical page while
# tabularray paginates the body. The header band (incl. column labels)
# repeats via `rowhead`; longtblr structurally repeats those rows on
# every page, so the `repeat_headers` flag is always honoured here.
# `\clearpage` between panels is emitted by the caller.
.render_latex_panel <- function(panel_pages, meta, cs) {
  first <- panel_pages[[1L]]

  # Default to "everything repeats" (the regulatory norm) when a grid
  # carries no repeat flags (e.g. a hand-built fixture).
  rep_titles <- meta$repeat_titles %||% TRUE
  rep_footnotes <- meta$repeat_footnotes %||% TRUE

  is_cont_panel <- isTRUE((first$panel_index %||% 1L) > 1L)
  continuation <- first$continuation %||% character()
  body <- .latex_concat_panel_body(panel_pages)
  tbl <- .render_latex_table(first, meta, cs, body = body)

  head_tpl <- .latex_head_template(
    meta$titles_ast,
    continuation = continuation,
    is_cont_panel = is_cont_panel,
    rep_titles = rep_titles,
    preset = meta$preset,
    cs = cs,
    gap_above = .meta_gap(meta, "above_title", 1L),
    gap_below = .meta_gap(meta, "title_to_body", 1L)
  )
  foot_tpl <- .latex_foot_template(
    meta$footnotes_ast,
    rep_footnotes = rep_footnotes,
    col_names_vis = first$col_names,
    cols = meta$cols,
    cells_style = first$cells_style,
    preset = meta$preset,
    cs = cs,
    gap_above = .meta_gap(meta, "body_to_footnote", 0L)
  )
  c(head_tpl, foot_tpl, tbl)
}

# Warn once when a table is long enough that tabularray's whole-table
# buffering (it re-measures the entire body before typesetting) may make
# the LaTeX/PDF compile slow or memory-hungry. Threshold is deliberately
# conservative; the message points at the chunking escape hatches.
.latex_long_table_threshold <- 1000L

# LaTeX standard-class (article / report / book) default body point size.
# These classes only accept 10 / 11 / 12pt as the class option, and 11pt is
# the article default; we use it as the numeric fallback whenever a preset's
# resolved `font_size` is unavailable or non-finite. A single named source so
# the documentclass default is never a bare literal scattered across the file.
.latex_default_class_pt <- 11

# Slack added above the stacked baselines of a multi-row running header so
# fancyhdr's `\headheight` clears the band without its "headheight too small"
# warning. Expressed in points; the per-row height itself derives from the
# preset font size and `.line_ratio()` (see `.latex_pagestyle_block`).
.latex_headheight_pad_pt <- 2

# LaTeX's default `\headheight` (12pt). Floor for the running-header zone so a
# small body font never shrinks the header band below the class default.
.latex_headheight_floor_pt <- 12

.latex_warn_long_table <- function(nrow_total) {
  n <- suppressWarnings(as.integer(nrow_total))
  if (length(n) != 1L || is.na(n) || n < .latex_long_table_threshold) {
    return(invisible())
  }
  cli::cli_warn(
    c(
      "LaTeX table has {n} rows.",
      "i" = "tabularray re-measures the whole table, so the PDF compile may be slow or memory-heavy.",
      "i" = "Chunk with {.fn subgroup} or {.code paginate(panels=)}, or render to RTF/DOCX for very long listings.",
      "i" = "Prefer the xelatex or lualatex engine (dynamic memory) over pdflatex."
    ),
    class = "tabular_warning_layout",
    call = rlang::caller_env()
  )
}

# ---------------------------------------------------------------------
# Title + footnote blocks
# ---------------------------------------------------------------------

# Title block: each title line emits as a bold paragraph whose
# alignment comes from `chrome_style$surfaces$title@halign` (scalar
# broadcasts; vector zips per-line). Cascade default centre.
.render_latex_title_block <- function(titles_ast, preset = NULL, cs = NULL) {
  if (length(titles_ast) == 0L) {
    return(character())
  }
  .latex_chrome_lines(
    titles_ast,
    cs,
    "title",
    default_halign = "center",
    bold = TRUE,
    ws_preserve = .preset_ws_preserve(preset)
  )
}

# Footnote block: each footnote line emits as a paragraph in
# the table's font size, whose alignment comes from `chrome_style$surfaces$footer@halign` (scalar broadcasts;
# vector zips per-line). Cascade default left.
.render_latex_footnote_block <- function(
  footnotes_ast,
  preset = NULL,
  cs = NULL
) {
  if (length(footnotes_ast) == 0L) {
    return(character())
  }
  rendered <- .latex_chrome_lines(
    footnotes_ast,
    cs,
    "footer",
    default_halign = "left",
    bold = FALSE,
    ws_preserve = .preset_ws_preserve(preset)
  )
  c(
    .latex_foot_rule_line(.chrome_border_at(cs, "footer_top")),
    # The strut gives the first line its full height, so it does not
    # climb towards the rule above it.
    paste0("\\noindent", .latex_body_font_size_line(preset), "\\strut"),
    rendered,
    .latex_body_font_size_line(preset),
    .latex_foot_rule_line(.chrome_border_at(cs, "footer_bottom"))
  )
}

# Shared title/footnote per-line renderer. Each line resolves its halign
# from its own style (falling back to
# `default_halign`), optionally wraps in `{\bfseries ...}` unless the
# surface node explicitly sets `bold = FALSE`, threads the surface
# text props, and emits one aligned paragraph group per line.
.latex_chrome_lines <- function(
  ast,
  cs,
  surface,
  default_halign,
  bold,
  ws_preserve
) {
  unlist(lapply(
    seq_along(ast),
    function(i) {
      surface_node <- .chrome_line_node(cs, surface, i)
      halign <- .surface_halign(surface_node, default_halign)
      inner <- .render_latex_inline(ast[[i]], preserve = ws_preserve)
      if (
        bold &&
          !(is_style_node(surface_node) && isTRUE(surface_node@bold == FALSE))
      ) {
        inner <- paste0("{\\bfseries ", inner, "}")
      }
      body <- .latex_wrap_text_props(inner, .without_fill(surface_node))
      pad <- .node_padding(surface_node)
      padded <- !all(is.na(pad))
      pad[is.na(pad)] <- 0
      par <- function(body, box) {
        if (!padded) {
          return(.latex_aligned_paragraph(body, halign))
        }
        if (!box) {
          body <- paste0("\\strut ", body, "\\strut")
        }
        side <- sprintf(
          "\\advance\\leftskip %sbp\\advance\\rightskip %sbp",
          format(pad[["left"]]),
          format(pad[["right"]])
        )
        paste0(
          sprintf("\\vspace*{%sbp}", format(pad[["top"]])),
          .latex_aligned_paragraph(paste0(side, " ", body), halign),
          sprintf("\\vspace*{%sbp}", format(pad[["bottom"]]))
        )
      }
      sides <- .latex_side_rules(.chrome_line_sides(cs, surface, i))
      if (is.na(surface_node@background) && !nzchar(sides)) {
        body <- par(body, box = FALSE)
      } else {
        body <- sprintf(
          "\\parbox{\\linewidth}{%s}",
          par(paste0("\\strut ", body, "\\strut"), box = TRUE)
        )
        if (!is.na(surface_node@background)) {
          # The fill runs behind the whole line, not only its words.
          body <- sprintf(
            "\\colorbox[HTML]{%s}{%s}",
            .latex_hex6(surface_node@background),
            body
          )
        }
        body <- sprintf("\\noindent{\\fboxsep0pt%s%s\\par}", body, sides)
      }
      edges <- .chrome_line_borders(cs, surface, i, length(ast))
      # The rules touch the line they belong to.
      c(
        if (length(edges$top) > 0L) {
          c(.latex_foot_rule_line(edges$top), "\\nointerlineskip")
        },
        body,
        if (length(edges$bottom) > 0L) {
          c("\\nointerlineskip", .latex_foot_rule_line(edges$bottom))
        }
      )
    }
  ))
}

# Wrap an inline-rendered fragment in the LaTeX environment that
# produces the requested horizontal alignment. We use the standard
# `center` / `flushleft` / `flushright` environments rather than
# inline `\centering` so the alignment scope is unambiguous (and
# composes inside the footnote block).
.latex_aligned_paragraph <- function(body, halign) {
  # A glue-free group, NOT a list environment (`center`/`flushleft` add
  # `\topsep`+`\partopsep` between every line). With `\parskip=0pt` in the
  # preamble, consecutive groups stack on the normal baseline with no gap,
  # so multi-line titles/footnotes read tight (galley's model).
  align_cmd <- switch(
    halign,
    left = "\\raggedright",
    center = "\\centering",
    right = "\\raggedleft",
    "\\raggedright"
  )
  paste0("{", align_cmd, " ", body, "\\par}")
}

# ---------------------------------------------------------------------
# longtblr head / foot templates (running titles + footnotes)
# ---------------------------------------------------------------------

# Emit one `\DefTblrTemplate{<name>}{default}{<content>}` block. `name`
# may be a comma list (`"middlehead, lasthead"`) so several template
# slots share one definition. Empty `content` emits the one-line empty
# form `{default}{}` which CLEARS any previously declared template of
# that name (so a panel with no titles does not inherit the previous
# panel's). `default` is the template style longtblr looks up by
# default; a wrong name renders nothing silently, hence the dedicated
# helper + unit tests.
.latex_def_tblr_template <- function(name, content) {
  if (length(content) == 0L) {
    return(sprintf("\\DefTblrTemplate{%s}{default}{}", name))
  }
  c(
    sprintf("\\DefTblrTemplate{%s}{default}{%%", name),
    content,
    "}"
  )
}

# Build the longtblr head templates that carry the table's titles, so
# the title block repeats at the top of every physical page (tabularray
# replays `firsthead` on a panel's first page and `middlehead`/`lasthead`
# on its continuation pages). Re-declared just before each panel's table.
#
# * `firsthead`            -> titles (+ continuation marker when this is a
#                             continuation PANEL, panel_index > 1).
# * `middlehead, lasthead` -> titles (only when `rep_titles`) plus the
#                             continuation marker (every physical
#                             continued page gets it). This is finer than
#                             RTF, which can only mark continuation panels.
#
# `continuation` is the user's `paginate(continuation=)` string (carried
# verbatim on every page by the engine); an empty value suppresses the
# marker. Empty titles + no marker collapse to the empty template form.
.latex_head_template <- function(
  titles_ast,
  continuation = character(),
  is_cont_panel = FALSE,
  rep_titles = TRUE,
  preset = NULL,
  cs = NULL,
  gap_above = 1L,
  gap_below = 1L
) {
  titles <- .render_latex_title_block(titles_ast, preset = preset, cs = cs)
  has_titles <- length(titles) > 0L
  # Title blank-line padding (chrome `style(blank_above/below,
  # part = "title")`, else the legacy single blank line) wraps the
  # title block so the spacing repeats with the titles on every page.
  if (has_titles) {
    pad_top <- .chrome_blank_count(cs, "title", "above", gap_above)
    pad_bottom <- .chrome_blank_count(cs, "title", "below", gap_below)
    # Real blank lines, NOT empty strings: an empty TeX paragraph has
    # zero height under `\parskip=0pt`, so `rep("", n)` produced no
    # visible gap. `{\strut\par}` is one full-height blank line each,
    # matching the RTF/HTML/DOCX blank-`\par` title padding.
    blank_line <- "{\\strut\\par}"
    titles <- c(rep(blank_line, pad_top), titles, rep(blank_line, pad_bottom))
  }
  cont_text <- if (length(continuation) > 0L) {
    as.character(continuation)[[1L]]
  } else {
    ""
  }
  cont_marker <- if (nzchar(cont_text)) {
    paste0("\\noindent\\strut\\textit{", .latex_escape(cont_text), "}\\par")
  } else {
    character()
  }
  # The marker takes the place of the blank line under the titles, so a
  # continued page holds as many rows as the first.
  continued <- function(titles) {
    n <- length(titles)
    if (length(cont_marker) > 0L && n > 0L && pad_bottom > 0L) {
      titles <- titles[-n]
    }
    c(titles, cont_marker)
  }
  first_content <- if (isTRUE(is_cont_panel)) continued(titles) else titles
  rest_content <- continued(if (isTRUE(rep_titles)) titles)
  c(
    .latex_def_tblr_template("firsthead", first_content),
    .latex_def_tblr_template("middlehead, lasthead", rest_content)
  )
}

# Build the longtblr foot templates that carry the user footnotes (with
# the separator rule) inside a `minipage` matching the rendered table
# width, so the rule and text align with the table columns rather than
# spilling to the full page text width.
#
# * `rep_footnotes` TRUE  -> footnotes on every page
#                            (`firstfoot, middlefoot, lastfoot`).
# * `rep_footnotes` FALSE -> footnotes pin to the final page only
#                            (`lastfoot`); the other slots are cleared.
#
# The program-path band + page numbers stay on the fancyhdr page footer
# (`.latex_pagestyle_block`); this template carries ONLY the user
# footnotes, so the two never collide.
.latex_foot_template <- function(
  footnotes_ast,
  rep_footnotes = TRUE,
  col_names_vis = NULL,
  cols = NULL,
  cells_style = NULL,
  preset = NULL,
  cs = NULL,
  gap_above = 0L
) {
  fn <- .render_latex_footnote_block(footnotes_ast, preset = preset, cs = cs)
  if (length(fn) == 0L) {
    return(c(
      .latex_def_tblr_template("firstfoot, middlefoot", character()),
      .latex_def_tblr_template("lastfoot", character())
    ))
  }
  width_in <- .latex_table_width_in(col_names_vis, cols, cells_style, preset)
  # Blank line(s) above the footnotes: the footer surface's
  # `blank_above` (via `style(part = "footnote")`) wins, else the
  # `body_to_footnote` spacing gap. `{\strut\par}` is one full-height
  # blank line each (matching the title padding).
  pad_above <- .chrome_blank_count(cs, "footer", "above", gap_above)
  wrapped <- c(
    rep("{\\strut\\par}", pad_above),
    .latex_minipage_wrap(fn, width_in)
  )
  if (isTRUE(rep_footnotes)) {
    .latex_def_tblr_template("firstfoot, middlefoot, lastfoot", wrapped)
  } else {
    c(
      .latex_def_tblr_template("firstfoot, middlefoot", character()),
      .latex_def_tblr_template("lastfoot", wrapped)
    )
  }
}

# Wrap footnote lines in a fixed-width `minipage`. `width_in` is the
# rendered table width in inches; `NA` falls back to `\linewidth` (the
# page text width) when column widths are unresolved (e.g. proportional
# `X[]` columns). A rule among the lines spans `\linewidth`, here the
# table width and not the page width.
.latex_minipage_wrap <- function(lines, width_in) {
  width_tok <- if (is.na(width_in)) {
    "\\linewidth"
  } else {
    sprintf("%gin", round(width_in, 4L))
  }
  c(
    sprintf("\\begin{minipage}{%s}", width_tok),
    lines,
    "\\end{minipage}"
  )
}

# Build the rule line above or below the footnotes, sized to `\linewidth` (= table
# width). NULL / style "none" -> no rule (the default: `bottomrule`
# closes the body and `footnoterule` is OFF). When ON, honour the
# resolved width + colour from the SSOT (hex colours ride a preamble
# `\definecolor`, the same token machinery as table-cell rules).
.latex_foot_rule_line <- function(triple) {
  if (is.null(triple) || identical(triple$style, "none")) {
    return(character())
  }
  width <- triple$width %||% .tabular_rule_width
  has_color <- !is.null(triple$color) &&
    !is.na(triple$color) &&
    nzchar(triple$color) &&
    !identical(triple$color, "currentColor") &&
    !.is_default_ink(triple$color)
  rule <- if (identical(triple$style, "double")) {
    # The box holds nothing but the lines, so they need a width of their own.
    line <- sprintf("\\hrule width\\linewidth height %gpt", width)
    gap <- sprintf("\\kern %gpt", width)
    sprintf("\\vbox{%s%s%s}", line, gap, line)
  } else {
    sprintf("\\rule{\\linewidth}{%gpt}", width)
  }
  if (has_color) {
    color <- .latex_border_color_token(triple$color)
    rule <- sprintf("{\\color{%s}%s}", color, rule)
  }
  sprintf("\\noindent%s\\par", rule)
}

# The lines beside a box as wide as the text, drawn over its two edges. A
# `\vrule` is as high as the line it stands in, here the height of the box.
.latex_side_rules <- function(sides) {
  sides <- Filter(
    \(s) !is.null(s) && !identical(s$style, "none"),
    sides
  )
  if (length(sides) == 0L) {
    return("")
  }
  rule <- function(side) {
    width <- side$width %||% .tabular_rule_width
    line <- sprintf("\\vrule width%gpt", width)
    double <- identical(side$style, "double")
    if (double) {
      line <- sprintf("%s\\kern%gpt%s", line, width, line)
    }
    color <- .latex_border_color_token(side$color %||% .tabular_ink)
    list(
      width = if (double) 3 * width else width,
      tex = sprintf("{\\color{%s}%s}", color, line)
    )
  }
  left <- if (!is.null(sides$left)) rule(sides$left)
  right <- if (!is.null(sides$right)) rule(sides$right)
  paste0(
    if (!is.null(left)) {
      sprintf(
        "\\kern-\\linewidth%s\\kern\\dimexpr\\linewidth-%gpt\\relax",
        left$tex,
        left$width
      )
    },
    if (!is.null(right)) sprintf("\\kern-%gpt%s", right$width, right$tex)
  )
}

# Rendered table width in inches: the sum of resolved column widths
# (`col_spec@width`, inches) plus the per-column horizontal padding
# (`leftsep + rightsep`, points -> inches at 72pt/in) that tabularray
# adds around each column box. Returns `NA_real_` when any column width
# is unresolved so callers can fall back to `\linewidth`.
.latex_table_width_in <- function(
  col_names_vis,
  cols,
  cells_style = NULL,
  preset = NULL
) {
  if (is.null(cols) || length(col_names_vis) == 0L) {
    return(NA_real_)
  }
  widths <- vapply(
    col_names_vis,
    function(nm) {
      co <- cols[[nm]]
      if (
        is_col_spec(co) &&
          is.numeric(co@width) &&
          length(co@width) == 1L &&
          !is.na(co@width)
      ) {
        co@width
      } else {
        NA_real_
      }
    },
    numeric(1L)
  )
  if (anyNA(widths)) {
    return(NA_real_)
  }
  # The rendered table width is the sum of each column's FOOTPRINT, which
  # must mirror `.latex_col_token`: a column narrower than its padding
  # still takes the padding, or the footnote rule is shorter than the table.
  sep_in <- .latex_colsep_in(cells_style, preset)
  sum(pmax(widths, .latex_min_wd_in + sep_in))
}

# ---------------------------------------------------------------------
# Table assembly: longtblr environment
# ---------------------------------------------------------------------

# Render one page's table as a `\begin{longtblr}` ... `\end{longtblr}`
# block. tabularray's `longtblr` auto-paginates and repeats
# `rowhead` rows on continuation pages.
.render_latex_table <- function(page, meta, cs = NULL, body = NULL) {
  col_names_vis <- page$col_names
  cols <- meta$cols %||% list()

  # Body source: the concatenated panel body when the panel renderer
  # supplies one (native pagination), else the single page's slices
  # (direct / legacy callers). `keep_with_next` drives the per-row
  # `\\*` (no-break) terminator so tabularray does not split a group.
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

  # Discardable group separators: plain blank rows become a white
  # hline band (`hline{i}={<gap>pt, solid, white}`), which tabularray
  # DROPS when its page break lands at that boundary — a real blank
  # row would sit as a stray gap above the repeated bottom rule at
  # every page bottom (RTF/DOCX parity: Word swallows the blank into
  # the margin). Mid-page the band renders at the blank row's exact
  # height. Skipped when rules run through the body interior
  # (`.separator_gap_convertible()`), where the blank row is part of
  # the ruled grid.
  gap_before <- integer(0)
  own_rules <- function(src, first_row = 1L) {
    .latex_cell_rules(
      src$cells_style,
      col_names_vis,
      first_row,
      shared = meta$body_borders
    )
  }
  if (
    !isTRUE(page$is_empty_page) &&
      .separator_gap_convertible(meta$body_borders) &&
      length(own_rules(src)) == 0L
  ) {
    sep <- .drop_blank_separators(src)
    src <- sep$src
    gap_before <- sep$gap_before
  }

  # Column separation is derived from the BODY cells_style (per-cell
  # `style(part = "body", padding = ...)` overrides win, else the
  # preset default), NOT the chrome style `cs`: the engine folds body
  # padding into each resolved column width, so `wd` must subtract the
  # SAME separation the table-width / footnote-rule calc adds back, or the
  # rule mismatches the table. Passing `cs` here read all-NA padding and
  # silently ignored body padding overrides.
  colspec <- .latex_colspec(
    col_names_vis,
    cols,
    sep_in = .latex_colsep_in(src$cells_style, meta$preset)
  )

  table_pad <- if (is_preset_spec(meta$preset)) {
    .resolve_cell_padding_lr(src$cells_style, meta$preset)
  }
  full_wd <- .latex_span_wd(col_names_vis, cols, table_pad)

  # Per-page BigN: one longtblr per subgroup, so read that subgroup's
  # SUFFIXED bands + leaf labels from the page descriptor via the shared
  # resolver. Inert (global metadata) without big_n.
  page_hdr <- .page_header_for_render(meta, page)
  page_headers <- page_hdr$headers
  page_col_labels_ast <- page_hdr$col_labels_ast

  # Subgroup banner row, computed first so the header band can be offset
  # below it (anatomy: subgroup banner, then the column-header band, then
  # data). The banner + a blank row above and below ride the `rowhead`
  # block so they repeat on every continuation page with the band.
  banner_row <- .render_latex_subgroup_banner_row(
    page$subgroup_line_ast,
    n_cols = length(col_names_vis),
    preset = meta$preset,
    cs = .subgroup_cs(cs, page),
    wd = full_wd,
    table_pad = table_pad
  )
  banner_block <- if (length(banner_row) > 0L) {
    # Blank lines, not table rows: they carry no row padding of their own.
    banner_blank <- paste0(
      "\\SetRow{abovesep=0pt,belowsep=0pt} ",
      .latex_blank_row(length(col_names_vis))
    )
    # Blank rows above / below the banner come from the `subgroup` spacing
    # gaps (default 1/1, so output is unchanged; a `spacing` knob tunes it).
    c(
      rep(
        banner_blank,
        .meta_gap(meta, "subgroup_above", 1L)
      ),
      banner_row,
      rep(
        banner_blank,
        .meta_gap(meta, "subgroup_to_body", 1L)
      )
    )
  } else {
    character()
  }
  head_offset <- length(banner_block)
  banner_at <- match(banner_row, banner_block)
  banner_rules <- c(
    .latex_border_spec(.chrome_border_at(cs, "subgroup_top")),
    .latex_border_spec(.chrome_border_at(cs, "subgroup_bottom"))
  )
  banner_rules <- if (length(banner_at) > 0L) {
    sprintf(
      "hline{%d}={1-%d}{%s}",
      (banner_at + 0:1)[nzchar(banner_rules)],
      length(col_names_vis),
      banner_rules[nzchar(banner_rules)]
    )
  }

  bands <- .render_latex_header_bands(
    page_headers,
    col_names_vis,
    cs,
    offset = head_offset,
    table_pad = table_pad,
    cols = cols,
    preset = meta$preset
  )
  band_rows <- bands$rows
  has_header <- !isTRUE(cs$no_header)
  label_row <- if (has_header) {
    .render_latex_col_labels_row(
      page_col_labels_ast,
      col_names_vis,
      cols,
      cs,
      preset = meta$preset,
      table_pad = table_pad
    )
  }
  rowhead <- head_offset + length(band_rows) + length(label_row)

  # Header rules ride tabularray-native outer `hline{i}={1-N}{spec}`
  # directives (spliced into `outer_args` below), exactly like the
  # per-band cmidrules. This is what makes them survive longtblr's
  # `rowhead` replay on continuation pages, where an inline `\hline`
  # in the replayed block would double or drop. A full-width top rule
  # sits on the TOPMOST header row (`hline{1}`) and a full-width bottom
  # rule under the column-labels row (`hline{nbands+2}`); each spanner
  # band keeps its own scoped cmidrule(lr) from `bands$band_hlines`.
  # No separate top rule on the col-labels row, so nothing doubles when
  # bands sit above it. The body-bottom closer is the SSOT `bottomrule`
  # (`outer_bottom` -> `hline{nrow}` directive); the footnote-opening
  # rule (`footnoterule`, opt-in) rides the foot-template `\rule`. Both
  # are handled outside this block, so there is no in-table footer rule.
  header_rule_dirs <- if (has_header) {
    .latex_header_rule_directives(
      nbands = length(band_rows),
      n_cols = length(col_names_vis),
      cs = cs,
      offset = head_offset
    )
  }
  # Banner block (blank, banner, blank) leads the rowhead, then the band.
  header_rules <- c(banner_block, band_rows, label_row)
  body_rows <- if (isTRUE(page$is_empty_page)) {
    # Zero-row page: the body is ONE full-span, horizontally centred message
    # row, so the empty page renders as a normal short table -- the title
    # rides the head template, the message sits where the first data row
    # would, and the footnote trails via the foot template. Being a real body
    # row makes `nrow_body = 1`, so the normal `outer_bottom` directive closes
    # the data region below it. A natural-height single row + trailing footnote
    # cannot overflow, so no phantom page.
    .latex_empty_message_row(meta, length(col_names_vis), full_wd)
  } else {
    .render_latex_body_rows(
      src$cells_text,
      cells_ast = src$cells_ast,
      col_names_vis = col_names_vis,
      cells_style = src$cells_style,
      cells_indent = src$cells_indent,
      is_header_row = src$is_header_row,
      is_blank_row = src$is_blank_row,
      host_col = src$host_col,
      keep_with_next = src$keep_with_next,
      cols = cols,
      preset = meta$preset
    )
  }

  # Table-level row baseline from cells_style[r,c]@valign
  # (cascade default top). Per-cell overrides emit `\SetCell{...}`.
  body_valign <- "top"
  # tabularray border manifest. Reads `meta$body_borders` — the
  # resolved-triples sidecar built by `.body_border_manifest()` from
  # the spec's cells_table layer cascade — and emits one
  # `hline{i}={spec}` / `vline{j}={spec}` per non-null side.
  # Header band occupies rows 1..rowhead; first body row index is
  # `rowhead + 1` (offset by the band row count + label row already
  # in `header_rules`). nrow_body / n_cols_vis bound the loops.
  nrow_body <- length(body_rows)
  border_directives <- .latex_border_directives(
    body_borders = meta$body_borders,
    rowhead = rowhead,
    nrow_body = nrow_body,
    n_cols_vis = length(col_names_vis)
  )
  rows_inner <- c(
    sprintf("valign=%s", .latex_valign_letter(body_valign)),
    .latex_rowsep_inner(src$cells_style, meta$preset)
  )
  # Separator gaps land as white hline bands ABOVE their body row
  # (body row k = table row rowhead + k). See the conversion above.
  gap_dirs <- if (length(gap_before) > 0L) {
    sprintf(
      "hline{%d}={%sbp, solid, white}",
      rowhead + gap_before,
      format(.separator_gap_pt(src$cells_style, meta$preset), trim = TRUE)
    )
  } else {
    character()
  }
  outer_args <- paste(
    .latex_double_rules(c(
      sprintf("colspec={%s}", colspec),
      sprintf("rowhead=%d", rowhead),
      .latex_cellsep_inner(src$cells_style, meta$preset),
      sprintf("rows={%s}", paste(rows_inner, collapse = ", ")),
      header_rule_dirs,
      banner_rules,
      border_directives,
      gap_dirs,
      bands$band_hlines,
      # `leftpos` / `rightpos` undo the trim a spanner rule left behind.
      if (has_header) {
        .latex_cell_rules(
          cs$header,
          col_names_vis,
          head_offset + 1L,
          shared = meta$body_borders["cols"],
          header = TRUE,
          extra = ", leftpos=1, rightpos=1"
        )
      },
      if (!isTRUE(page$is_empty_page)) own_rules(src, rowhead + 1L)
    )),
    collapse = ", "
  )
  # No gap of tabularray's own around the table (`presep`, `postsep`) or
  # between it and its titles and notes (`headsep`, `footsep`): the blank
  # lines in those templates are the only ones.
  c(
    paste0(
      "\\begin{longtblr}[caption={}, label={}, presep=0pt, postsep=0pt, ",
      "headsep=0pt, footsep=0pt]{",
      outer_args,
      "}"
    ),
    header_rules,
    body_rows,
    "\\end{longtblr}"
  )
}

# One full-span, horizontally centred empty-state message row for a zero-row
# page, occupying the body slot of the normal `longtblr`. `\SetCell[c=N]{c}`
# spans every visible column; trailing empty `&`-cells keep tabularray's
# column count consistent (mirrors `.render_latex_subgroup_banner_row`). It is
# a real body row, so the table's `outer_bottom` directive closes the data
# region below it.
.latex_empty_message_row <- function(meta, n_cols, wd = NULL) {
  msg <- if (is.null(meta$empty_text_ast)) {
    .tabular_empty_text_default
  } else {
    .render_latex_inline(meta$empty_text_ast)
  }
  if (n_cols <= 1L) {
    sprintf("\\SetCell{halign=c} %s \\\\", msg)
  } else {
    paste0(
      sprintf(
        "\\SetCell[c=%d]{%s} %s",
        n_cols,
        paste(c("c", wd), collapse = ","),
        .latex_brace_lines(msg)
      ),
      paste(rep(" &", n_cols - 1L), collapse = ""),
      " \\\\"
    )
  }
}

# Translate the resolved body-region triples (one slot per side on
# the `body_borders` sidecar built by `.body_border_manifest()`) to
# tabularray's `hline{i}={spec}` / `vline{j}={spec}` directives.
# Returns a character vector (zero or more entries) ready to splice
# into the outer longtblr arg string.
#
# Region -> tabularray mapping:
#   outer_top    -> hline{rowhead + 1}        (top of body)
#   outer_bottom -> hline{rowhead + nrow + 1} (below last body row)
#   outer_left   -> vline{1}                  (left of col 1)
#   outer_right  -> vline{n_cols + 1}         (right of last col)
#   rows         -> hline{rowhead+2..rowhead+nrow} (between body rows)
#   cols         -> vline{2..n_cols}          (between body cols)
#
# Rows 1..rowhead are the header band; tabularray's hline{N}
# numbering counts from the table's top row, so the body's first
# row is at index `rowhead + 1`.
#
# A single cell's own borders come from `.latex_cell_rules()`.
.latex_border_directives <- function(
  body_borders,
  rowhead,
  nrow_body,
  n_cols_vis
) {
  if (!is.list(body_borders) || length(body_borders) == 0L) {
    return(character())
  }
  out <- character()
  body_first <- rowhead + 1L
  body_last <- rowhead + nrow_body
  if (!is.null(body_borders$outer_top)) {
    spec <- .latex_border_spec(body_borders$outer_top)
    if (nzchar(spec)) {
      # The outer frame top rides the table top (`hline{1}` = top of the
      # first header row), NOT the body top (`rowhead + 1`), so the thick
      # frame edge sits above the column-header band rather than under it.
      out <- c(out, sprintf("hline{1}={%s}", spec))
    }
  }
  if (!is.null(body_borders$outer_bottom) && nrow_body > 0L) {
    spec <- .latex_border_spec(body_borders$outer_bottom)
    if (nzchar(spec)) {
      out <- c(out, sprintf("hline{%d}={%s}", body_last + 1L, spec))
    }
  }
  if (!is.null(body_borders$outer_left)) {
    spec <- .latex_border_spec(body_borders$outer_left)
    if (nzchar(spec)) {
      out <- c(out, sprintf("vline{1}={%s}", spec))
    }
  }
  if (!is.null(body_borders$outer_right)) {
    spec <- .latex_border_spec(body_borders$outer_right)
    if (nzchar(spec)) {
      out <- c(out, sprintf("vline{%d}={%s}", n_cols_vis + 1L, spec))
    }
  }
  if (!is.null(body_borders$rows) && nrow_body > 1L) {
    spec <- .latex_border_spec(body_borders$rows)
    if (nzchar(spec)) {
      for (i in seq(body_first + 1L, body_last)) {
        out <- c(out, sprintf("hline{%d}={%s}", i, spec))
      }
    }
  }
  if (!is.null(body_borders$cols) && n_cols_vis > 1L) {
    spec <- .latex_border_spec(body_borders$cols)
    if (nzchar(spec)) {
      for (j in seq(2L, n_cols_vis)) {
        out <- c(out, sprintf("vline{%d}={%s}", j, spec))
      }
    }
  }
  out
}

# Rules that single cells draw for themselves, as `hline{i}={cols}{spec}`
# and `vline{j}={rows}{spec}`. tabularray keeps the last rule given for a
# segment, so these replace the table's own rule there and must follow it.
# `shared` holds the specs the engine stamps on every cell of a side
# (`rows` on top, `outer_bottom` on the bottom, `cols` on the left); a cell
# showing one of those has no rule of its own. `first_row` is the table row
# of the grid's first row; `extra` adds keys to the horizontal rules.
.latex_cell_rules <- function(
  cells_style,
  cols,
  first_row,
  shared = NULL,
  header = FALSE,
  extra = NULL
) {
  if (!.is_style_grid(cells_style) || nrow(cells_style) == 0L) {
    return(character())
  }
  table <- c(
    top = .latex_border_spec(shared$rows),
    bottom = .latex_border_spec(shared$outer_bottom),
    left = .latex_border_spec(shared$cols),
    right = ""
  )
  nodes <- attr(cells_style, "nodes")
  ids <- unclass(cells_style)[, cols, drop = FALSE]
  used <- unique(as.vector(ids))
  out <- character()
  for (side in names(table)) {
    spec <- rep("", length(nodes))
    spec[used] <- vapply(
      nodes[used],
      function(node) {
        own <- .effective_border(side, node)
        if (is.null(own)) {
          return("")
        }
        text <- .latex_border_spec(own)
        # Clearing a side takes a rule of no width, where there is a rule.
        # The header has rules that `shared` does not list.
        clears <- header || is.null(shared) || nzchar(table[[side]])
        if (!nzchar(text) && clears) "0pt" else text
      },
      character(1L)
    )
    spec[spec == table[[side]]] <- ""
    hits <- which(matrix(spec[ids], nrow(ids)) != "", arr.ind = TRUE)
    if (nrow(hits) == 0L) {
      next
    }
    row <- hits[, 1L] + first_row - 1L
    col <- hits[, 2L]
    across <- side %in% c("top", "bottom")
    line <- if (across) row + (side == "bottom") else col + (side == "right")
    along <- if (across) col else row
    key <- paste0(
      if (across) "hline{" else "vline{",
      line,
      "}={%s}{",
      spec[ids[hits]],
      if (across) extra,
      "}"
    )
    out <- c(
      out,
      vapply(
        split(along, factor(key, unique(key))),
        \(at) paste(at, collapse = ","),
        character(1L)
      ) |>
        (\(at) mapply(sprintf, names(at), at, USE.NAMES = FALSE))()
    )
  }
  # Cleared sides first: a neighbour's rule on the same line stays.
  out[order(!grepl("{0pt", out, fixed = TRUE))]
}

# tabularray draws a double rule as a first and a second line, `rulesep`
# apart: one distance for the whole table. A second vertical line would
# open a gap in the fill of every row, so those stay single.
.latex_double_rules <- function(directives) {
  double <- grepl("pt, double", directives, fixed = TRUE)
  if (!any(double)) {
    return(directives)
  }
  part <- "^(hline\\{[^}]*\\})=(\\{[^{}]*\\})?(\\{([0-9.]+)pt, double(.*\\}))$"
  out <- as.list(sub("pt, double", "pt, solid", directives, fixed = TRUE))
  widths <- numeric()
  for (k in which(double & grepl(part, directives))) {
    at <- regmatches(directives[[k]], regexec(part, directives[[k]]))[[1L]]
    cols <- if (nzchar(at[[3L]])) at[[3L]] else "{-}"
    out[[k]] <- sprintf(
      "%s={%d}%s{%spt%s",
      at[[2L]],
      1:2,
      cols,
      at[[5L]],
      at[[6L]]
    )
    widths <- c(widths, as.numeric(at[[5L]]))
  }
  c(if (length(widths)) sprintf("rulesep=%gpt", max(widths)), unlist(out))
}

# Map one resolved border triple to a tabularray border-spec
# braced fragment. `none` -> ""; the caller skips emission.
# Style enum maps to tabularray's line-style keywords; width emits
# as `<pt>pt`; colour is passed verbatim when set (the engine
# leaves `currentColor` as-is; tabularray's default colour wins).
.latex_border_spec <- function(triple) {
  if (is.null(triple) || identical(triple$style, "none")) {
    return("")
  }
  style_kw <- switch(
    triple$style,
    solid = "solid",
    dashed = "dashed",
    dotted = "dotted",
    double = "double",
    dashdot = "dashdotted",
    "solid"
  )
  parts <- c(
    sprintf("%gpt", triple$width),
    style_kw
  )
  if (
    !is.null(triple$color) &&
      !is.na(triple$color) &&
      nzchar(triple$color) &&
      !identical(triple$color, "currentColor") &&
      !.is_default_ink(triple$color)
  ) {
    parts <- c(parts, paste0("fg=", .latex_border_color_token(triple$color)))
  }
  paste(parts, collapse = ", ")
}

# Map a border colour to a tabularray `fg=` token. A hex (`#RRGGBB`)
# becomes a deterministic `\definecolor` name (`tabularruleRRGGBB`)
# that `.latex_border_color_definitions()` declares in the preamble;
# tabularray rejects an inline `[HTML]{...}` model in a border spec, so
# a named colour is required. A CSS / xcolor colour name passes through
# unchanged.
.latex_border_color_token <- function(color) {
  hex <- .latex_hex6(color)
  if (!is.null(hex)) {
    return(paste0("tabularrule", hex))
  }
  color
}

# Normalise a `#RRGGBB` / `RRGGBB` colour to upper-case `RRGGBB`, or
# NULL when the input is not a 6-digit hex.
.latex_hex6 <- function(color) {
  s <- toupper(sub("^#", "", as.character(color)))
  if (grepl("^[0-9A-F]{6}$", s)) s else NULL
}

# Collect every distinct hex border colour used in a grid's resolved
# stores (chrome rules + body-edge manifest), so the preamble can
# `\definecolor` each. The booktabs baseline always contributes the
# ink + muted palette, so both are included unconditionally.
.latex_collect_border_colors <- function(meta, nodes = list()) {
  hexes <- c(
    .latex_hex6(.tabular_ink),
    .latex_hex6(.tabular_muted)
  )
  lines <- unlist(unname(meta$chrome_style$lines), recursive = FALSE)
  nodes <- c(nodes, lapply(lines, \(l) l@style))
  triples <- c(
    if (is.list(meta$chrome_style)) meta$chrome_style$borders else NULL,
    if (is.list(meta$body_borders)) meta$body_borders else NULL,
    unlist(
      lapply(nodes, \(node) {
        lapply(c("top", "right", "bottom", "left"), .effective_border, node)
      }),
      recursive = FALSE
    )
  )
  for (tr in triples) {
    if (is.list(tr) && !is.null(tr$color)) {
      h <- .latex_hex6(tr$color)
      if (!is.null(h)) {
        hexes <- c(hexes, h)
      }
    }
  }
  unique(hexes)
}

# Preamble `\definecolor` lines for the collected border colours.
.latex_border_color_definitions <- function(meta, nodes = list()) {
  hexes <- .latex_collect_border_colors(meta, nodes)
  vapply(
    hexes,
    function(h) sprintf("\\definecolor{tabularrule%s}{HTML}{%s}", h, h),
    character(1L)
  )
}

# Render the subgroup banner row inside a longtblr environment.
# `\SetCell[c=N]{c}` spans every visible column; trailing empty
# cells (`&`-separated) keep tabularray's column count consistent.
# Returns character(0) when the page has no subgroup runtime.
.render_latex_subgroup_banner_row <- function(
  subgroup_line_ast,
  n_cols,
  preset = NULL,
  cs = NULL,
  wd = NULL,
  table_pad = NULL
) {
  if (
    is.null(subgroup_line_ast) ||
      !is_inline_ast(subgroup_line_ast) ||
      length(subgroup_line_ast@runs) == 0L ||
      n_cols < 1L
  ) {
    return(character())
  }
  inner <- .render_latex_inline(subgroup_line_ast)
  surface_node <- .chrome_surface_at(cs, "subgroup")
  halign <- .surface_halign(surface_node, "left")
  letter <- .latex_halign_letter(halign)
  bold_open <- if (
    is_style_node(surface_node) && isTRUE(surface_node@bold == FALSE)
  ) {
    ""
  } else {
    "\\textbf{"
  }
  bold_close <- if (identical(bold_open, "")) "" else "}"
  body <- .latex_wrap_text_props(
    paste0(bold_open, inner, bold_close),
    surface_node
  )
  padding <- .node_padding(surface_node)
  body <- .latex_margin_wrap(
    body,
    padding[c("left", "right")] - (table_pad %||% .cell_padding_lr(preset))
  )
  row <- if (n_cols == 1L) {
    sprintf("\\SetCell{halign=%s} %s \\\\", letter, body)
  } else {
    paste0(
      sprintf(
        "\\SetCell[c=%d]{%s} %s",
        n_cols,
        paste(c(letter, wd), collapse = ","),
        .latex_brace_lines(body)
      ),
      paste(rep(" &", n_cols - 1L), collapse = ""),
      " \\\\"
    )
  }
  # The banner is a line between blank lines, so it has no padding by default.
  vertical <- padding[c("top", "bottom")]
  padding[names(vertical)] <- ifelse(is.na(vertical), 0, vertical)
  paste0(.latex_row_padding(list(padding)), row)
}

# Resolve a chrome border region into a tabularray border-spec
# fragment (e.g. `"0.5pt, solid"`) for use inside an outer
# `hline{i}={range}{spec}` directive. No user override -> the
# canonical thin solid rule at the SSOT width. `style = "none"` -> ""
# (caller skips the directive entirely).
.latex_chrome_hline_spec <- function(cs, region) {
  triple <- .chrome_border_at(cs, region)
  if (is.null(triple)) {
    return(sprintf("%gpt, solid", .tabular_rule_width))
  }
  .latex_border_spec(triple)
}

# Build the full-width header-band rule directives for the outer
# longtblr arg list. The header band occupies rows 1..(nbands+1):
# `nbands` spanner rows followed by the single column-labels row, so
# `rowhead = nbands + 1`. Two full-width rules bound the band:
#
#   hline{1}          -> top rule on the topmost header row
#   hline{nbands + 2} -> bottom rule under the column-labels row
#
# Both span every column (`{1-N}`). Per-band cmidrules (`hline{k+1}`,
# scoped + inset) are emitted separately by `.render_latex_header_bands`
# and do not collide with these. The bottom rule shares its row index
# (`nbands + 2` == `rowhead + 1`) with a body `outer_top` border; the
# caller emits these directives BEFORE the body border directives so an
# explicit user body border wins (last write in tabularray's arg list).
# A region whose spec resolves to "" (style = "none") is skipped.
# `offset` = number of rows ABOVE the header band (the subgroup banner
# plus its blank rows), so the band's top rule rides `hline{1 + offset}`
# and the bottom rule `hline{nbands + 2 + offset}`. The banner rows above
# carry no rule.
.latex_header_rule_directives <- function(
  nbands,
  n_cols,
  cs = NULL,
  offset = 0L
) {
  out <- character()
  top <- .latex_chrome_hline_spec(cs, "header_top")
  if (nzchar(top)) {
    out <- c(out, sprintf("hline{%d}={1-%d}{%s}", 1L + offset, n_cols, top))
  }
  bottom <- .latex_chrome_hline_spec(cs, "header_bottom")
  if (nzchar(bottom)) {
    out <- c(
      out,
      sprintf("hline{%d}={1-%d}{%s}", nbands + 2L + offset, n_cols, bottom)
    )
  }
  out
}

# Empty full-width row for the blank line above / below the subgroup
# banner: (n-1) trailing `&` placeholders keep tabularray's column count.
.latex_blank_row <- function(n_cols) {
  paste0(
    if (n_cols == 1L) " " else paste(rep(" &", n_cols - 1L), collapse = ""),
    " \\\\"
  )
}

# Compose the `colspec={...}` portion of the longtblr arg list.
# One entry per visible column. Each column's token reads
# alignment + width off its `col_spec`:
#
# * No width      -> `Q[<align>]`             (auto-fit)
# * Fixed dim     -> `Q[<align>,wd=<value>]`  (tabularray sized)
# * Percent       -> `X[<weight>,<align>]`    (tabularray
#                    proportional; weights sum to 1 across
#                    the table's X columns)
#
# Fixed and proportional columns coexist cleanly — tabularray
# resolves proportional widths against the leftover space after
# fixed columns are claimed.
.latex_colspec <- function(col_names_vis, cols, sep_in = 0) {
  toks <- vapply(
    col_names_vis,
    function(nm) {
      cs <- cols[[nm]]
      align <- if (is_col_spec(cs)) cs@align else NA_character_
      width <- if (is_col_spec(cs)) cs@width else NA_real_
      .latex_col_token(align, width, sep_in)
    },
    character(1L)
  )
  paste(toks, collapse = " ")
}

# Per-column horizontal separation in inches: tabularray adds
# `leftsep + rightsep` OUTSIDE each column's `wd`, so the rendered column
# is `wd + sep`. The engine resolves every width as the TOTAL column width
# (auto-measure includes padding; DOCX/RTF set the cell width to it), so the
# LaTeX `wd` must be the resolved width MINUS this separation or the table
# renders `n_cols * sep` wider than the printable area and bleeds into the
# right margin. Zero without a preset (headless callers stay byte-stable).
.latex_colsep_in <- function(cells_style, preset) {
  if (!is_preset_spec(preset)) {
    return(0)
  }
  lr <- .resolve_cell_padding_lr(cells_style, preset)
  (lr[[1L]] + lr[[2L]]) / 72
}

.latex_min_wd_in <- 0.01

# Compose one tabularray column token from an align value and a
# width value. Routes percent widths to the proportional `X[...]`
# column type and fixed dimensions to `Q[<align>,wd=<dim>]`.
.latex_col_token <- function(align, width, sep_in = 0) {
  align_letter <- .latex_align_letter(align)
  # Engine resolves every width to numeric inches (auto / pct /
  # dim string -> inches). Defensive fallback for the rare case
  # of a synthesised column without engine resolution: drop to
  # tabularray's natural-fit Q-column.
  if (!is.numeric(width) || length(width) != 1L || is.na(width)) {
    return(sprintf("Q[%s]", align_letter))
  }
  # Resolved width is the total column width; tabularray adds the
  # separation outside `wd`, so subtract it to keep the rendered column at
  # the resolved width. A width must stay above zero.
  wd <- max(width - sep_in, .latex_min_wd_in)
  sprintf("Q[%s,wd=%fin]", align_letter, wd)
}

# Map an align value to the single-letter tabularray code.
.latex_align_letter <- function(align) {
  if (is.null(align) || length(align) == 0L || is.na(align)) {
    return("l")
  }
  switch(
    align,
    left = "l",
    center = "c",
    right = "r",
    # decimal: the engine_decimal phase pads every cell to a uniform
    # column width with NBSP, so the block centres under the (centred)
    # decimal header rather than hugging the right edge (HTML parity).
    decimal = "c",
    "l"
  )
}

# Render multi-level header bands using real `\SetCell` colspan, plus
# the tabularray-native `hline` directives that underline each band.
# For each band-row depth (top first) we walk visible columns left to
# right, group contiguous runs sharing the same band label (or none),
# and emit one `\SetCell[c=N]{c}` cell per run. The band at 1-based
# position `k` is content row `k`; its underline sits at `hline{k+1}`,
# scoped to the run's column range(s) via `{m-n,...}` (one band can own
# several disjoint runs when a non-member column splits it) and trimmed
# to the booktabs `\cmidrule(lr)` look.
#
# Returns `list(rows = <chr, one per depth>, band_hlines = <chr, the
# outer hline directives>)`; both empty when no bands exist. The outer
# directive survives longtblr's rowhead replay across pages, where an
# inline `\cmidrule` in the band row would not (see
# `.runs_to_band_row`).
.render_latex_header_bands <- function(
  headers,
  col_names_visible,
  cs = NULL,
  offset = 0L,
  table_pad = NULL,
  cols = NULL,
  preset = NULL
) {
  if (!is.data.frame(headers) || nrow(headers) == 0L) {
    return(list(rows = character(), band_hlines = character()))
  }
  depths <- sort(unique(headers$depth))
  rows <- character(length(depths))
  band_hlines <- character()
  # The spanner underline is the SSOT `spanrule` (chrome region
  # `header_between`, muted by default) so LaTeX matches HTML's muted
  # band rule. `.latex_chrome_hline_spec()` resolves the triple to a
  # tabularray border spec; "" means the rule is off (`spanrule =
  # "none"`), so the band hline directive is skipped entirely.
  band_spec <- .latex_chrome_hline_spec(cs, "header_between")
  for (k in seq_along(depths)) {
    if (isTRUE(cs$own_cells)) {
      rows[[k]] <- .render_latex_col_labels_row(
        NULL,
        col_names_visible,
        cols,
        cs,
        preset,
        table_pad,
        runs = .header_runs(headers, k, col_names_visible, cs)
      )
      next
    }
    band <- .runs_to_band_row(
      .header_runs(headers, k, col_names_visible, cs),
      table_pad,
      \(from, to) .latex_span_wd(col_names_visible[from:to], cols, table_pad)
    )
    rows[[k]] <- band$row
    if (length(band$ranges) > 0L && nzchar(band_spec)) {
      # One hline directive PER spanner range (not comma-joined). The
      # trim keys `leftpos`/`rightpos = -1` trim by colsep; `endpos`
      # restricts the trim to the range's OUTERMOST columns only, so the
      # rule runs continuously under all of a spanner's columns and is
      # trimmed only at that spanner's ends -- tabularray's equivalent of
      # booktabs `\cmidrule(lr)`. It must be one directive per range, not
      # a comma-joined `{2-7,8-13}`: without `endpos` the trim hits every
      # interior vline; with a comma-joined range `endpos` trims only the
      # overall ends, merging adjacent spanners into one line.
      #
      # Edge rule: trim only at INTERIOR boundaries (between spanners),
      # never at the table's outer edge. A range touching column 1 keeps
      # its left flush; a range touching the last column keeps its right
      # flush (the rule runs to the page-width edge over the last cell).
      # `<pos> = 1` means "touch all vlines" (flush); `-1` trims.
      n_cols <- length(col_names_visible)
      band_hlines <- c(
        band_hlines,
        vapply(
          band$ranges,
          function(r) {
            left_pos <- if (r[[1L]] == 1L) 1L else -1L
            right_pos <- if (r[[2L]] == n_cols) 1L else -1L
            sprintf(
              "hline{%d}={%d-%d}{%s, leftpos=%d, rightpos=%d, endpos}",
              k + 1L + offset,
              r[[1L]],
              r[[2L]],
              band_spec,
              left_pos,
              right_pos
            )
          },
          character(1L)
        )
      )
    }
  }
  list(rows = rows, band_hlines = band_hlines)
}

# Turn a list of `{value, length}` runs into one tblr band row plus
# the column ranges that should be underlined. Each named run becomes
# a `\SetCell[c=N]{c} <label>` (or a bare label when the span is 1);
# NA runs become bare empty cells. Cells are `&`-joined and the row
# terminates with `\\`.
#
# Returns `list(row = <one-line string>, ranges = list(c(start, end),
# ...))` — one range per NAMED run (NA runs contribute none). The
# caller turns the ranges into a tabularray-native outer
# `hline{i}={m-n}{spec}` directive. We deliberately do NOT emit a
# booktabs `\cmidrule` here: that macro would live in the band row,
# which sits in the `rowhead` block tabularray replays on continuation
# pages, where `\cmidrule` is no longer a live control sequence (->
# `! Undefined control sequence` at `\end{longtblr}`). The outer hline
# directive is pagination-aware and survives the replay.
.runs_to_band_row <- function(
  runs,
  table_pad = NULL,
  span_wd = \(from, to) NULL
) {
  cells <- character()
  ranges <- list()
  cursor <- 1L
  for (run in runs) {
    span <- run$length
    start <- cursor
    end <- cursor + span - 1L
    fill <- .latex_fill_key(run$node)
    if (is.na(run$value)) {
      cells <- c(cells, rep(.latex_setcell(fill), span))
    } else {
      halign <- .surface_halign(run$node, "center")

      lbl <- .latex_wrap_text_props(
        .latex_escape_cell(run$value, preserve = FALSE),
        .without_fill(run$node),
        bold_default = TRUE
      )
      lbl <- .latex_brace_lines(lbl)
      lbl <- .latex_margin_wrap(
        lbl,
        .node_padding(run$node)[c("left", "right")] - table_pad
      )
      letter <- .latex_halign_letter(halign)
      valign <- .latex_valign_letter(.surface_valign(run$node, "bottom"))
      valign <- paste0("valign=", valign)
      if (span == 1L) {
        keys <- c(paste0("halign=", letter), valign, fill)
        cells <- c(cells, paste0(.latex_setcell(keys), lbl))
      } else {
        keys <- c(letter, valign, span_wd(start, end), fill)
        keys <- paste(keys, collapse = ",")
        cells <- c(
          cells,
          sprintf("\\SetCell[c=%d]{%s} %s", span, keys, lbl),
          rep("", span - 1L)
        )
      }
      ranges <- c(ranges, list(c(start, end)))
    }
    cursor <- end + 1L
  }
  row <- paste0(
    .latex_row_padding(lapply(runs, \(r) .node_padding(r$node))),
    paste(cells, collapse = " & "),
    " \\\\"
  )
  list(row = row, ranges = ranges)
}

# Render the column-labels row: one cell per visible column,
# pulled from `col_labels_ast`. Falls back to the column name
# when the spec did not set a label for that column.
.render_latex_col_labels_row <- function(
  col_labels_ast,
  col_names_visible,
  cols,
  cs = NULL,
  preset = NULL,
  table_pad = NULL,
  runs = .label_runs(col_labels_ast, col_names_visible, cs)
) {
  ws_preserve <- .preset_ws_preserve(preset)
  cells <- vapply(
    runs,
    function(run) {
      nm <- run$col
      # The columns a merged cell covers still need their separators.
      rest <- strrep(" & ", run$length - 1L)
      if (run$down == 0L) {
        return(rest)
      }
      ast <- .break_label(run, cols, preset)
      raw <- if (is.null(ast)) {
        .latex_escape(nm)
      } else {
        .render_latex_inline(ast, preserve = ws_preserve)
      }
      node <- run$node
      body <- .latex_wrap_text_props(
        raw,
        .without_fill(node),
        bold_default = TRUE
      )
      col <- cols[[nm]]
      halign <- .header_label_align(
        cs,
        nm,
        col,
        "halign",
        NA_character_,
        node
      )
      valign <- .header_label_align(cs, nm, col, "valign", "bottom", node)
      parts <- sprintf("valign=%s", .latex_valign_letter(valign))
      body <- .latex_turn(
        .latex_brace_lines(body),
        if (is.null(ast)) nm else .ast_flatten_text(ast),
        node,
        preset,
        bold = TRUE
      )
      if (
        !is.na(halign) && !(is_col_spec(col) && identical(col@align, halign))
      ) {
        # A label aligned like its column inherits that from the colspec.
        parts <- c(paste0("halign=", .latex_halign_letter(halign)), parts)
      }
      parts <- c(parts, .latex_fill_key(node))
      if (run$length > 1L) {
        at <- match(nm, col_names_visible) + seq_len(run$length) - 1L
        wide <- .latex_span_wd(col_names_visible[at], cols, table_pad)
        parts <- c(parts, wide)
      }
      body <- .latex_margin_wrap(
        body,
        .node_padding(node)[c("left", "right")] - table_pad
      )
      paste0(.latex_setcell(parts, run$length, run$down), body, rest)
    },
    character(1L)
  )
  paste0(
    .latex_row_padding(lapply(runs, \(run) .node_padding(run$node))),
    paste(cells, collapse = " & "),
    " \\\\"
  )
}

# Render one body row per data row. Cell text is the post-
# engine_decimal `cells_text` slice; embedded `\n` becomes `\\`
# inside the cell. `&` and other LaTeX specials are escaped.
# Per-cell predicate overrides from `cells_style@halign / @valign`
# emit `\SetCell{halign=l/c/r,valign=h/m/f}` ahead of the cell
# content; column-level alignment from `col_spec@align` is carried
# by the colspec at the longtblr level. The table-level row
# baseline carries the preset's body_valign (`rows={valign=...}`)
# so non-style cells inherit the cascade default for vertical
# alignment without per-cell emission.
# Braces round a cell's lines. Without them a `\\` would end the table row,
# not the line. TeX drops the spaces at either side of a break, decimal
# padding included, unless an empty box stands between them.
.latex_brace_lines <- function(content) {
  if (grepl("\\\\", content, fixed = TRUE)) {
    if (grepl("~", content, fixed = TRUE)) {
      content <- gsub(
        " \\\\{} ",
        "\\mbox{}\\\\{}\\mbox{}",
        content,
        fixed = TRUE
      )
      content <- paste0("\\mbox{}", content, "\\mbox{}")
    }
    paste0("{", content, "}")
  } else {
    content
  }
}

# Text turned on its side. Text turned downwards hangs under its line, so
# lift it: tabularray then places both directions alike.
.latex_turn <- function(content, text, node, preset, bold = FALSE) {
  if (!.is_turned(node) || !is_preset_spec(preset)) {
    return(content)
  }
  content <- sprintf(
    "\\parbox[b]{%gbp}{\\raggedright\\strut %s\\strut}",
    ceiling(.turned_length_pt(text, node, preset, bold)) + 1,
    content
  )
  angle <- if (node@rotate == 90) "90" else "270"
  # tabularray lines up a row by the height of each cell's first line and
  # the depth of its last. A turned box is one tall line, which would push
  # the upright cells away from the edge. So a rule stands in for a normal
  # first line, and the box reports only what is left of its length.
  paste0(
    "{\\vadjust pre{\\hrule height \\ht\\strutbox width 0pt}",
    "\\raisebox{\\dimexpr\\depth-\\dp\\strutbox}",
    "[\\dimexpr\\totalheight-\\ht\\strutbox-\\dp\\strutbox][\\dp\\strutbox]",
    sprintf("{\\rotatebox{%s}{%s}}}", angle, content)
  )
}

# Keep each line of a cell whole.
.latex_no_wrap <- function(content) {
  lines <- strsplit(content, " \\\\{} ", fixed = TRUE)[[1L]]
  if (length(lines) > 1L) {
    # ponytail: styled text can open on one line and close on another, so
    # only the spaces are tied; a hyphen may still break.
    return(paste(gsub(" ", "~", lines, fixed = TRUE), collapse = " \\\\{} "))
  }
  paste0("\\mbox{", content, "}")
}

# Set the height of a line, and of the strut that opens the cell, to a
# multiple of the normal one. It stands in front of the cell's own groups
# because TeX reads it where the paragraph ends.
.latex_line_height <- function(style) {
  if (is.na(style@line_height)) {
    return("")
  }
  size <- style@font_size
  sprintf(
    "%s\\selectfont\\strut ",
    if (is.na(size)) {
      sprintf("\\linespread{%g}", style@line_height)
    } else {
      sprintf(
        "\\fontsize{%gbp}{%g\\tabularline}",
        size,
        size * style@line_height
      )
    }
  )
}

# Width key of a cell over several columns. Without it tabularray sizes the
# cell by its text and leaves out the indent, so a short heading wraps and a
# long one widens the columns. NULL while a column has no resolved width.
.latex_span_wd <- function(col_names, cols, table_pad) {
  width <- .latex_table_width_in(col_names, cols)
  if (!is.na(width) && !is.null(table_pad)) {
    sprintf("wd=%fin", width - sum(table_pad) / 72)
  }
}

# Wrap cell content in a `\leftskip` group for indent depth. `\advance`
# keeps the stretch that centres or right-aligns the text. `pt <= 0`
# returns the content unchanged. `\leftskip` is paragraph-level, so a
# wrapped cell's continuation lines align with the indented first line
# (SAS PADDINGLEFT). Used for grouped body rows + section-header rows;
# unlike the column-level `leftsep`, it is a valid construct inside a
# tabularray cell.
.latex_indent_wrap <- function(content, pt) {
  if (!is.numeric(pt) || length(pt) != 1L || is.na(pt) || pt <= 0) {
    return(content)
  }
  sprintf("{\\advance\\leftskip by %gbp\\relax %s}", pt, content)
}

.render_latex_body_rows <- function(
  cells_text,
  cells_ast = NULL,
  col_names_vis = NULL,
  cells_style = NULL,
  cells_indent = NULL,
  is_header_row = NULL,
  is_blank_row = NULL,
  host_col = NA_character_,
  keep_with_next = NULL,
  cols = NULL,
  preset = NULL
) {
  nrow_data <- nrow(cells_text)
  if (nrow_data == 0L) {
    return(character())
  }
  ncol_data <- ncol(cells_text)
  col_names_vis <- col_names_vis %||% rep(NA_character_, ncol_data)
  # `\\*` glues the row to the next one; after `\\` tabularray may break
  # the page.
  row_term <- function(i) if (body$rows[[i]]$keep) " \\\\*" else " \\\\"
  # Per-level native padding in `pt` (LaTeX's tabularray takes pt for
  # `leftsep+=`).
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
  .latex_warn_tall(cells_text, cols, col_names_vis, preset)
  own_padding <- .own_padding(cells_style, preset)
  row_gap <- .row_padding(cells_style, preset)
  table_pad <- if (is_preset_spec(preset)) {
    .resolve_cell_padding_lr(cells_style, preset)
  }
  markup <- .cell_markup(
    body,
    \(x) .latex_escape_cell(x, preserve = ws_preserve),
    \(ast) .render_latex_inline(ast, preserve = ws_preserve)
  )
  vapply(
    seq_len(nrow_data),
    function(i) {
      # Synthesised section-header / blank-gap rows render as a single
      # spanning cell mirroring the subgroup-banner shape — tabularray
      # requires (N-1) trailing `&` placeholders so the column count
      # stays consistent with the rest of the body.
      row <- body$rows[[i]]
      first <- row$cells[[1L]]
      if (row$kind == "blank") {
        # The blank separator carries the stripe fill on its style.
        fill <- .latex_fill_key(first$node)
        return(paste0(
          if (!is.null(fill)) {
            paste(rep(.latex_setcell(fill), ncol_data), collapse = " & ")
          } else if (ncol_data == 1L) {
            " "
          } else {
            paste(rep(" &", ncol_data - 1L), collapse = "")
          },
          row_term(i)
        ))
      }
      if (row$kind == "group") {
        host_idx <- first$col
        # Band-depth indent on the spanning cell via a `\leftskip`
        # group around the label (NOT `leftsep`, which is a column key
        # tabularray rejects inside `\SetCell` -> "Undefined color").
        # `\leftskip` indents wrapped continuation lines too (SAS
        # PADDINGLEFT contract). Band-1 (depth 0) gets the bare label.
        # Group-header weight + text props come from the host cell's
        # resolved style_node (stamped by `.stamp_group_headers()`):
        # NA bold == bold (default), `isFALSE` == off. Same idiom as the
        # subgroup banner above.
        host_node <- first$node
        bold_open <- if (isFALSE(host_node@bold)) "" else "\\textbf{"
        bold_close <- if (identical(bold_open, "")) "" else "}"
        label <- .latex_wrap_text_props(
          paste0(
            bold_open,
            if (!is.na(host_idx)) markup[[i, host_idx]],
            bold_close
          ),
          .without_fill(host_node)
        )
        label <- .latex_brace_lines(label)
        label <- .latex_indent_wrap(label, indent_pt_per_level * first$depth)
        padding <- if (is.na(host_idx)) {
          .node_padding(style_node())
        } else {
          own_padding(i, col_names_vis[[host_idx]])
        }
        label <- .latex_margin_wrap(
          label,
          padding[c("left", "right")] - table_pad
        )
        row_pad <- .latex_row_padding(list(padding), row_gap)
        fill <- .latex_fill_key(host_node)
        letter <- .latex_halign_letter(.surface_halign(host_node, "left"))
        terminator <- row_term(i)
        if (ncol_data == 1L) {
          return(paste0(
            row_pad,
            .latex_setcell(c(paste0("halign=", letter), fill)),
            label,
            terminator
          ))
        }
        return(paste0(
          row_pad,
          sprintf(
            "\\SetCell[c=%d]{%s} ",
            ncol_data,
            paste(
              c(letter, .latex_span_wd(col_names_vis, cols, table_pad), fill),
              collapse = ","
            )
          ),
          label,
          paste(rep(" &", ncol_data - 1L), collapse = ""),
          terminator
        ))
      }
      cells <- vapply(
        row$cells,
        function(cell) {
          if (cell$down == 0L) {
            return(strrep(" & ", cell$span - 1L))
          }
          # The indent rides a `\leftskip` group around the cell content, so
          # wrapped continuation lines are indented too (SAS PADDINGLEFT
          # contract); `\SetCell{leftsep+=}` is invalid tabularray and
          # breaks the PDF compile.
          sn <- cell$node
          wrapped <- .latex_wrap_text_props(
            markup[[i, cell$col]],
            .without_fill(sn)
          )
          if (isFALSE(sn@wrap)) {
            wrapped <- .latex_no_wrap(wrapped)
          }
          paste0(
            .latex_setcell(
              c(
                .latex_align_keys(sn),
                if (cell$span > 1L) {
                  .latex_span_wd(
                    col_names_vis[seq(cell$col, length.out = cell$span)],
                    cols,
                    table_pad
                  )
                },
                .latex_fill_key(sn)
              ),
              cell$span,
              cell$down
            ),
            .latex_line_height(sn),
            .latex_margin_wrap(
              .latex_indent_wrap(
                .latex_turn(
                  .latex_brace_lines(wrapped),
                  body$text[i, cell$col],
                  sn,
                  preset
                ),
                indent_pt_per_level * cell$depth
              ),
              own_padding(i, col_names_vis[[cell$col]])[c("left", "right")] -
                table_pad
            ),
            strrep(" & ", cell$span - 1L)
          )
        },
        character(1L)
      )
      row_pad <- .latex_row_padding(
        lapply(col_names_vis, \(nm) own_padding(i, nm)),
        row_gap,
        row$height
      )
      # `\\*` (no page break after) vs `\\` is decided per row by the
      # keep-with-next mask: tabularray paginates the body natively and
      # only the glued rows (group runs, section headers) stay together.
      paste0(row_pad, paste(cells, collapse = " & "), row_term(i))
    },
    character(1L)
  )
}

# A LaTeX table row cannot run over a page break: what does not fit on one
# page falls off its end. Say so, as nothing else does.
.latex_warn_tall <- function(cells_text, cols, col_names, preset) {
  if (!is_preset_spec(preset)) {
    return(invisible())
  }
  margins <- .margin_top_bottom_twips(preset@margins)
  paper <- .paper_dims_twips(preset@paper_size, preset@orientation)
  room <- (paper[["height"]] - sum(unlist(margins))) %/%
    .preset_row_twips(preset)
  # A line holds more than one letter, so shorter texts always fit.
  long <- which(nchar(cells_text) > room & !is.na(cells_text))
  width <- vapply(col_names, \(nm) .text_track_pt(cols[[nm]]), 0)
  width <- (width - sum(.cell_padding_lr(preset))) / 72
  column <- (long - 1L) %/% nrow(cells_text) + 1L
  tall <- vapply(
    seq_along(long),
    function(k) {
      wide <- width[[column[[k]]]]
      text <- .fn_width_text(cells_text[[long[[k]]]])
      is.finite(wide) && .wrapped_line_count(text, preset, wide) > room
    },
    NA
  )
  if (any(tall)) {
    cli::cli_warn(
      c(
        "A row is taller than the page, and LaTeX cuts off its end.",
        "x" = "Column {.val {unique(col_names[column[tall]])}} needs more than {room} lines.",
        "i" = "Use {.code format = \"typst\"}, RTF or DOCX, which carry such a row on to the next page, or make the column wider."
      ),
      class = "tabular_warning_layout"
    )
  }
  invisible()
}

# Wrap one cell's escaped text with LaTeX macros for the seven text
# properties on a style_node: font_family, font_size, bold, italic,
# underline, color, background. Application order is fixed so the
# emitted source is stable: background -> color -> font_family ->
# font_size -> underline -> italic -> bold. Each macro is only
# applied when the property is explicitly set on the style_node;
# silent (NA) properties pass through.
#
# Macros used:
#   bold        \textbf{...}
#   italic      \textit{...}
#   underline   \underline{...}
#   color       \textcolor[HTML]{RRGGBB}{...}
#   background  \colorbox[HTML]{RRGGBB}{...}            (xcolor)
#   font_family {\tabularfont{ff}...}                   (group-scoped)
#   font_size   {\fontsize{pt}{pt\tabularline}\selectfont ...}   (group-scoped)
.latex_wrap_text_props <- function(text, style, bold_default = FALSE) {
  if (!is.character(text) || length(text) != 1L) {
    return(text)
  }
  # Bold is resolved BEFORE the style-node guard so a `bold_default = TRUE`
  # surface (column headers, header bands) bolds even when no chrome style
  # node is present, mirroring the title block's `{\bfseries ...}` default.
  # With the default `bold_default = FALSE` the resolution collapses to the
  # original `isTRUE(style@bold)`, so body cells stay byte-identical.
  bold <- if (is_style_node(style)) style@bold else NA
  do_bold <- if (bold_default) !isTRUE(bold == FALSE) else isTRUE(bold)
  out <- text
  if (do_bold) {
    out <- paste0("\\textbf{", out, "}")
  }
  if (!is_style_node(style)) {
    return(out)
  }
  if (isTRUE(style@italic)) {
    out <- paste0("\\textit{", out, "}")
  }
  if (isTRUE(style@underline)) {
    out <- paste0("\\underline{", out, "}")
  }
  if (isTRUE(style@strike)) {
    # ponytail: like `\\underline`, the struck text cannot wrap; a package
    # such as ulem can, at the cost of one more LaTeX dependency.
    out <- sprintf(
      "{\\sbox0{%s}\\rlap{\\rule[.5ex]{\\wd0}{.4pt}}\\usebox0}",
      out
    )
  }
  hl <- style@highlight
  if (!is.na(hl)) {
    out <- sprintf(
      "{\\fboxsep0pt\\colorbox[HTML]{%s}{%s}}",
      .latex_normalize_hex_color(hl),
      out
    )
  }
  fs <- style@font_size
  if (length(fs) == 1L && !is.na(fs) && is.numeric(fs)) {
    out <- sprintf(
      # The struts give the lines the height that belongs to this size.
      "{\\fontsize{%sbp}{%s\\tabularline}\\selectfont\\strut %s\\strut}",
      format(fs, trim = TRUE),
      format(fs, trim = TRUE),
      out
    )
  }
  ff <- style@font_family
  if (length(ff) == 1L && !is.na(ff) && nzchar(ff)) {
    out <- sprintf("{\\tabularfont{%s}%s}", ff, out)
  }
  col <- style@color
  if (length(col) == 1L && !is.na(col) && nzchar(col)) {
    out <- sprintf(
      "\\textcolor[HTML]{%s}{%s}",
      .latex_normalize_hex_color(col),
      out
    )
  }
  bg <- style@background
  if (length(bg) == 1L && !is.na(bg) && nzchar(bg)) {
    out <- sprintf(
      "\\colorbox[HTML]{%s}{%s}",
      .latex_normalize_hex_color(bg),
      out
    )
  }
  out
}

# Strip the leading '#' from a hex colour for LaTeX's
# `\textcolor[HTML]{...}` / `\colorbox[HTML]{...}` syntax, which
# expects six hex digits without the '#'. Returns the input
# unchanged when it doesn't look like a CSS hex colour.
.latex_normalize_hex_color <- function(col) {
  if (!is.character(col) || length(col) != 1L || is.na(col)) {
    return(col)
  }
  if (startsWith(col, "#") && nchar(col) %in% c(7L, 4L)) {
    return(toupper(substring(col, 2L)))
  }
  col
}

# Emit tabularray `rowsep=Xpt` for the table-level `rows={...}` arg.
# The value is the padding of the body as a whole (`.grid_default()`); a
# single cell's own padding goes through `.latex_row_padding()` and
# `.latex_margin_wrap()`.
#
# Without padding of its own the table gets that of the preset, not
# tabularray's 2pt, which would make rows higher than in RTF and DOCX.
.latex_rowsep_inner <- function(cells_style, preset = NULL) {
  sides <- .row_padding(cells_style, preset)
  pt <- vapply(sides, format, "", trim = TRUE, scientific = FALSE)
  if (pt[["top"]] == pt[["bottom"]]) {
    return(sprintf("rowsep=%sbp", pt[["top"]]))
  }
  sprintf(c("abovesep=%sbp", "belowsep=%sbp"), pt)
}

# `\SetRow{abovesep=,belowsep=}` prefix for a row in which some cell sets
# its own vertical padding, or "" when none does. `cells` holds one
# `.node_padding()` vector per cell, `gap` what the other cells have.
# ponytail: tabularray spaces whole rows, so the tallest cell sets the
# distance and its neighbours move with it.
.latex_row_padding <- function(
  cells,
  gap = c(top = 0, bottom = 0),
  height = NA_real_
) {
  sides <- do.call(rbind, cells)
  keys <- character()
  for (side in c("top", "bottom")) {
    own <- sides[!is.na(sides[, side]), side]
    if (length(own) == 0L) {
      next
    }
    if (length(own) < nrow(sides)) {
      own <- c(own, gap[[side]])
    }
    gap[[side]] <- max(own)
    keys <- c(
      keys,
      sprintf(
        "%s=%sbp",
        c(top = "abovesep", bottom = "belowsep")[[side]],
        format(max(own), trim = TRUE, scientific = FALSE)
      )
    )
  }
  if (!is.na(height)) {
    # tabularray's height leaves out the space above and below the text.
    keys <- c(keys, sprintf("ht=%gbp", max(0, height - sum(gap))))
  }
  if (length(keys) == 0L) {
    return("")
  }
  sprintf("\\SetRow{%s} ", paste(keys, collapse = ","))
}

# Extra left / right margin of one cell, on top of the table's. `extra` is
# c(left, right) in pt. `\advance` keeps the stretch that centres text.
.latex_margin_wrap <- function(content, extra) {
  skips <- c("leftskip", "rightskip")
  moved <- !is.na(extra) & extra != 0
  if (!any(moved)) {
    return(content)
  }
  sprintf(
    "{%s %s}",
    paste0(
      sprintf("\\advance\\%s by %gbp\\relax", skips[moved], extra[moved]),
      collapse = ""
    ),
    content
  )
}

# Emit tabularray table-level `leftsep=Lpt, rightsep=Rpt` from the
# horizontal cell-padding SSOT so the rendered per-side margin matches
# the measured column width (`.compute_col_width` adds left + right).
# These are outer-spec keys (the per-side analogue of the symmetric
# `colsep`); per-cell indent rides a `\leftskip` group on top
# (see `.latex_indent_wrap`).
# A scalar body `@padding` override (from `cells_style`) wins on both
# sides; else the configured `cell_padding_h` pair. Returns
# character(0) when no preset is available so headless callers stay
# byte-stable.
.latex_cellsep_inner <- function(cells_style = NULL, preset = NULL) {
  if (!is_preset_spec(preset)) {
    return(character())
  }
  lr <- .resolve_cell_padding_lr(cells_style, preset)
  sprintf(
    "leftsep=%sbp, rightsep=%sbp",
    format(lr[[1L]], trim = TRUE, scientific = FALSE),
    format(lr[[2L]], trim = TRUE, scientific = FALSE)
  )
}


# `\SetCell{...}` prefix from tabularray keys, "" without any.
.latex_setcell <- function(keys, span = 1L, down = 1L) {
  size <- c(
    if (down > 1L) sprintf("r=%d", down),
    if (span > 1L) sprintf("c=%d", span)
  )
  if (length(keys) + length(size) == 0L) {
    return("")
  }
  paste0(
    "\\SetCell",
    if (length(size) > 0L) sprintf("[%s]", paste(size, collapse = ",")),
    "{",
    paste(keys, collapse = ","),
    "} "
  )
}

# Alignment keys a cell sets for itself; its column's come from the colspec.
.latex_align_keys <- function(style) {
  c(
    if (!is.na(style@halign)) {
      paste0("halign=", .latex_halign_letter(style@halign))
    },
    if (!is.na(style@valign)) {
      paste0("valign=", .latex_valign_letter(style@valign))
    }
  )
}

# Cell fill as a tabularray key. `bg=` takes a colour name only, so
# `.latex_fill_definitions()` declares one name for each fill.
.latex_fill_key <- function(style) {
  if (is_style_node(style) && !is.na(style@background)) {
    paste0("bg=tabularfill", .latex_hex6(style@background))
  }
}

# In a table cell the fill belongs to the cell, not to its text.
.without_fill <- function(style) {
  if (!is_style_node(style) || is.na(style@background)) {
    return(style)
  }
  S7::set_props(style, background = NA_character_)
}

# Every distinct style of a body or header cell in the grid.
.latex_cell_nodes <- function(grid) {
  grids <- c(
    lapply(grid@pages, `[[`, "cells_style"),
    list(grid@metadata$chrome_style$header)
  )
  nodes <- lapply(grids, \(g) {
    if (.is_style_grid(g)) attr(g, "nodes") else as.list(g)
  })
  unique(Filter(is_style_node, unlist(nodes, recursive = FALSE)))
}

# Preamble `\definecolor` lines for every cell fill in the grid.
.latex_fill_definitions <- function(grid) {
  fills <- vapply(
    .latex_cell_nodes(grid),
    \(node) node@background,
    character(1L)
  )
  hexes <- sort(unique(toupper(sub("^#", "", fills[!is.na(fills)]))))
  sprintf("\\definecolor{tabularfill%s}{HTML}{%s}", hexes, hexes)
}

# halign / valign letter helpers for tabularray's `\SetCell{...}`
# argument keys. tabularray uses single letters for both axes:
# l/c/r for halign; h/m/f for valign. Its t and b line cells up by the
# first or last line of text, so in a row that has both, a one-line cell
# set to the top lands beside the last line of its neighbours.
.latex_halign_letter <- function(halign) {
  switch(halign, left = "l", center = "c", right = "r", justify = "j", "l")
}
.latex_valign_letter <- function(valign) {
  switch(valign, top = "h", middle = "m", bottom = "f", "h")
}

# ---------------------------------------------------------------------
# Inline AST renderer
# ---------------------------------------------------------------------

# Render an `inline_ast` to a single LaTeX string. Walks every
# run in `ast@runs` recursively. Unknown run types fall through
# to their (escaped) `text` field.
.render_latex_inline <- function(ast, preserve = TRUE) {
  if (!is_inline_ast(ast)) {
    return("")
  }
  .render_latex_children(ast@runs, preserve, lead = TRUE, trail = TRUE)
}

# Render one AST run record to its LaTeX markup. Recurses
# through `children` for wrapping types. `lead` / `trail` flag the
# run's line-edge position (only line-edge whitespace becomes a `~`
# tie; inter-run spaces stay breakable).
.render_latex_run <- function(
  run,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  type <- run$type
  switch(
    type,
    plain = .latex_escape_text_run(run$text %||% "", preserve, lead, trail),
    bold = paste0(
      "\\textbf{",
      .render_latex_children(run$children, preserve, lead, trail),
      "}"
    ),
    italic = paste0(
      "\\textit{",
      .render_latex_children(run$children, preserve, lead, trail),
      "}"
    ),
    sup = paste0(
      "\\textsuperscript{",
      .render_latex_children(run$children, preserve, lead, trail),
      "}"
    ),
    sub = paste0(
      "\\textsubscript{",
      .render_latex_children(run$children, preserve, lead, trail),
      "}"
    ),
    code = paste0(
      "\\texttt{",
      .render_latex_children(run$children, preserve, lead, trail),
      "}"
    ),
    link = .render_latex_link(run, preserve, lead, trail),
    span = .latex_wrap_text_props(
      .inline_off(
        .render_latex_children(run$children, preserve, lead, trail),
        run$node,
        bold = "\\textmd{%s}",
        italic = "\\textup{%s}"
      ),
      run$node
    ),
    # `\\{}` not bare `\\`: the trailing empty group stops LaTeX's `\\`
    # from swallowing a following `[...]` (e.g. a footnote marker like
    # `[1]` on the next line) as its optional `\\[<dimen>]` argument,
    # which would otherwise raise "Illegal unit of measure".
    image = sprintf(
      "\\includegraphics[width=%.3fin,height=%.3fin]{%s}",
      run$width,
      run$height,
      run$name
    ),
    newline = " \\\\{} ",
    .latex_escape_text_run(run$text %||% "", preserve, lead, trail)
  )
}

# Escape a plain-text run and, when preserving, rewrite significant
# whitespace runs into `~` active ties (the single chokepoint for
# inline plain text, mirroring the body-cell path).
.latex_escape_text_run <- function(
  text,
  preserve,
  lead = TRUE,
  trail = TRUE
) {
  .escape_text_run(text, .latex_escape, "~", preserve, lead, trail)
}

# Render the children of a wrapping run. Each child's line-edge flags
# come from its position (first / after-newline -> line-leading, etc.).
.render_latex_children <- function(
  children,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  .render_ast_children(children, .render_latex_run, preserve, lead, trail)
}

# Render a link run as `\href{url}{text}` (requires the
# `hyperref` package, already in the preamble). Title attribute
# from the inline_ast is dropped (no equivalent in `\href`).
.render_latex_link <- function(
  run,
  preserve = TRUE,
  lead = TRUE,
  trail = TRUE
) {
  text <- .render_latex_children(run$children, preserve, lead, trail)
  href <- run$href %||% ""
  sprintf("\\href{%s}{%s}", .latex_escape_url(href), text)
}

# ---------------------------------------------------------------------
# Escaping helpers
# ---------------------------------------------------------------------

# LaTeX-escape a string for safe insertion into the document
# body. The ten characters with special meaning in standard
# LaTeX are escaped to their printable equivalents. NULL / NA /
# length-0 collapse to the empty string.
.latex_escape <- function(text) {
  if (is.null(text) || length(text) == 0L) {
    return("")
  }
  text <- as.character(text)
  text[is.na(text)] <- ""
  # Pass 1: rewrite the three "expand to brace-containing macros"
  # chars to sentinels so the second-pass `{` / `}` escape doesn't
  # touch the macros' own braces. The sentinels use control chars
  # that cannot appear in legitimate user text.
  text <- gsub("\\", "\1BSL\1", text, fixed = TRUE)
  text <- gsub("~", "\1TILDE\1", text, fixed = TRUE)
  text <- gsub("^", "\1CARET\1", text, fixed = TRUE)
  # Pass 2: simple single-char escapes.
  text <- gsub("{", "\\{", text, fixed = TRUE)
  text <- gsub("}", "\\}", text, fixed = TRUE)
  text <- gsub("&", "\\&", text, fixed = TRUE)
  text <- gsub("%", "\\%", text, fixed = TRUE)
  text <- gsub("$", "\\$", text, fixed = TRUE)
  text <- gsub("#", "\\#", text, fixed = TRUE)
  text <- gsub("_", "\\_", text, fixed = TRUE)
  # Pass 3: finalize the sentinels to their `{}`-bearing macros
  # AFTER the brace pass so the macros' own braces stay literal.
  text <- gsub("\1BSL\1", "\\textbackslash{}", text, fixed = TRUE)
  text <- gsub("\1TILDE\1", "\\textasciitilde{}", text, fixed = TRUE)
  text <- gsub("\1CARET\1", "\\textasciicircum{}", text, fixed = TRUE)
  # Pass 4: TeX fonts curl straight quotes and join `--`, `<<`, `>>` and
  # `,,` into other characters. Print what was typed. The box also keeps
  # the line from breaking inside the pair.
  text <- gsub("\"", "\\textquotedbl{}", text, fixed = TRUE)
  text <- gsub("'", "\\textquotesingle{}", text, fixed = TRUE)
  # A zero-width space, where a long word may break.
  text <- gsub("\u200b", "\\hspace{0pt}", text, fixed = TRUE)
  text <- gsub("`", "\\textasciigrave{}", text, fixed = TRUE)
  gsub("(?<=([-<>,]))\\1", "\\\\mbox{\\1}", text, perl = TRUE)
}

# Cell-level escape — full LaTeX escape PLUS `\n` (and `\r\n`)
# -> `\\` so multi-line strings emitted by engine_decimal
# render as proper line breaks inside tblr cells.
.latex_escape_cell <- function(text, preserve = TRUE) {
  if (is.null(text) || length(text) == 0L) {
    return("")
  }
  text <- as.character(text)
  text[is.na(text)] <- ""
  # Peel any auto-footnote marker sentinel off the cell end before
  # escaping; re-attach it as `\textsuperscript{}` afterwards.
  peeled <- .fn_peel(text)
  text <- .latex_escape(peeled$base)
  # LaTeX in-cell line break is `\\`; the trailing `{}` stops a
  # following `[...]` (e.g. a footnote marker like `[1]`) from being read
  # as the optional `\\[<dimen>]` argument, which would raise "Illegal
  # unit of measure". Mirrors the newline run in `.render_latex_run`.
  # The `~` active tie is non-breaking; inserted post-escape so it is not
  # rewritten to `\textasciitilde{}`. Single interior spaces stay breakable.
  text <- gsub("\r\n", "\n", text, fixed = TRUE)
  if (isTRUE(preserve)) {
    text <- .preserve_ws(text, "~")
  }
  # TeX stops at two breaks with nothing between them.
  text <- gsub("\n(?=\n)", "\n\\\\mbox{}", text, perl = TRUE)
  text <- gsub("\n", " \\\\{} ", text, fixed = TRUE)
  # TeX drops a space that ends a paragraph, which would shift a number
  # that was padded by hand; an empty box ends it instead.
  text <- sub("~$", "~\\\\mbox{}", text)
  if (any(peeled$has)) {
    text[peeled$has] <- paste0(
      text[peeled$has],
      "\\textsuperscript{",
      .latex_escape(peeled$marker[peeled$has]),
      "}"
    )
  }
  text
}

# Lightly escape a URL for `\href{...}{...}`. Only `%`, `#`, braces and
# `\` need escaping in the URL slot; other URL-legal chars
# (`?`, `=`, `&`) pass through verbatim because hyperref reads
# the first arg in verbatim-ish mode.
.latex_escape_url <- function(href) {
  if (is.null(href) || length(href) == 0L) {
    return("")
  }
  href <- as.character(href)
  href[is.na(href)] <- ""
  # Braces and backslashes would end the argument early or start a macro;
  # percent-encoded they stay part of the address.
  href <- gsub("\\", "%5C", href, fixed = TRUE)
  href <- gsub("{", "%7B", href, fixed = TRUE)
  href <- gsub("}", "%7D", href, fixed = TRUE)
  href <- gsub("%", "\\%", href, fixed = TRUE)
  href <- gsub("#", "\\#", href, fixed = TRUE)
  href
}

# ---------------------------------------------------------------------
# Preamble — minimum tabularray + hyperref + geometry + utf8
# ---------------------------------------------------------------------

# Self-contained article-class preamble, driven by the
# preset_spec carried on `grid@metadata$preset`. backend_pdf
# may override by stripping this and prepending its own; the
# standalone `emit(spec, "out.tex")` path uses this as-is so
# the .tex compiles on its own via `xelatex out.tex`.
#
# Preset properties consumed:
#
# * `font_size`    -> `\documentclass[Xpt]{...}` (LaTeX standard
#                     classes accept 10pt / 11pt / 12pt only;
#                     larger sizes get `\fontsize` after
#                     `\begin{document}`).
# * `font_family`  -> `\setmainfont{...}` via `fontspec` when
#                     `xelatex` / `lualatex` is the engine
#                     (which is what tinytex defaults to). For
#                     `pdflatex` we map a small set of
#                     well-known families to their TeX bundles.
# * `orientation`  -> `geometry`'s `landscape` option.
# * `paper_size`   -> `geometry`'s paper-size option
#                     (`letterpaper` / `a4paper` / etc.).
.latex_preamble <- function(
  preset = NULL,
  pagehead_ast = NULL,
  pagefoot_ast = NULL,
  border_color_defs = character(),
  cs = NULL,
  bands = FALSE
) {
  if (is.null(preset) || !is_preset_spec(preset)) {
    preset <- preset_spec()
  }
  body_font_size <- .effective_font_size(preset)
  body_font_family <- .effective_font_family(preset)
  class_opt <- .latex_class_size(body_font_size)
  font_lines <- .latex_font_lines(body_font_family, body_font_size)
  chrome <- .latex_pagestyle_block(
    pagehead_ast,
    pagefoot_ast,
    preset,
    cs = cs
  )
  # The head lengths ride the geometry option list (chrome$geometry) so
  # geometry places the header AND the body together; a post-load
  # `\setlength` cannot move the header (see .latex_pagestyle_block).
  geo <- paste(
    c(.latex_geometry_opts(preset), chrome$geometry),
    collapse = ", "
  )

  # Body-cell text colour is per-cell now via cells_style[r,c]@color
  # (set by `style(part = "body", color = ...)` or by the lowered
  # `preset(colors = list(text = ...))` knob). The table-wide
  # `\definecolor{tabular_text}{HTML}{...} + \AtBeginDocument{\color{...}}`
  # preamble band was dropped in the Task 4/5 slot cut; the per-cell
  # stamps carry the visual equivalent.
  c(
    sprintf("\\documentclass[%s]{article}", class_opt),
    sprintf("\\usepackage[%s]{geometry}", geo),
    # Legacy text encoding gated behind pdftex. xelatex / lualatex
    # are natively UTF-8 and warn ("inputenc package ignored with
    # utf8 based engines") if these packages load unconditionally.
    "\\usepackage{iftex}",
    "\\ifPDFTeX",
    "  \\usepackage[T1]{fontenc}",
    "  \\usepackage[utf8]{inputenc}",
    "\\fi",
    "\\usepackage{tabularray}",
    "\\usepackage{xcolor}",
    "\\usepackage{graphicx}",
    "\\usepackage[hidelinks]{hyperref}",
    "\\newlength{\\tabularline}",
    "\\UseTblrLibrary{siunitx}",
    if (bands) .latex_band_packages,
    # Named colours for tabularray border `fg=` tokens (rules cannot
    # carry an inline xcolor model, so each hex is pre-defined).
    border_color_defs,
    font_lines,
    "\\setlength{\\parindent}{0pt}",
    "\\setlength{\\parskip}{0pt}",
    # No extra point above a table that opens a page.
    "\\setlength{\\lineskip}{0pt}",
    "\\setlength{\\normallineskip}{0pt}",
    # No wider gap after a full stop or a colon than between words.
    "\\frenchspacing",
    chrome$style
  )
}

# Compose the fancyhdr + lastpage scaffolding from resolved page
# bands. Returns `list(style, geometry)`; the packages they need are
# `.latex_band_packages`:
#   - `style` is the `\pagestyle{fancy}` + `\fancyhf{}` +
#     `\fancyhead[L/C/R]{}` / `\fancyfoot[L/C/R]{}` block (only
#     when populated). Multi-row bands collapse to multi-line via
#     `\\` line joins; pagehead reverses index order (so index 1
#     ends up at the bottom of the header zone, body edge);
#     pagefoot keeps forward order (index 1 at the top, body edge).
#   - `geometry` is the extra `headheight=` / `headsep=` option
#     strings for the `\usepackage[...]{geometry}` line (only when
#     the pagehead is populated) — geometry must know the head
#     lengths at load time to place header and body together.
#   - When both bands are empty, all fields are empty character
#     vectors — the document keeps the LaTeX-default `plain` page
#     style.
.latex_band_packages <- c("\\usepackage{fancyhdr}", "\\usepackage{lastpage}")

.latex_pagestyle_block <- function(
  pagehead_ast,
  pagefoot_ast,
  preset,
  cs = NULL
) {
  ph_pop <- .page_band_is_populated(pagehead_ast)
  pf_pop <- .page_band_is_populated(pagefoot_ast)
  if (!ph_pop && !pf_pop) {
    # No running header/footer band: suppress LaTeX's default `plain`
    # pagestyle so no stray page number prints. Page numbers appear ONLY
    # when the user puts {page}/{npages} in a pagehead/pagefoot.
    return(list(
      style = "\\pagestyle{empty}",
      geometry = character()
    ))
  }
  body <- "\\pagestyle{fancy}"
  body <- c(body, "\\fancyhf{}")
  geometry <- character()
  # Head geometry rides the `geometry` package OPTIONS, never a later
  # `\setlength`: geometry freezes `\topmargin` (and with it the header
  # position) at load time, so a post-load `\setlength{\headsep}` moves
  # the BODY off the 1in margin line while the header stays put.
  if (ph_pop) {
    nrow_h <- .page_band_nrow(pagehead_ast)
    # Header zone height: the stacked single-line baselines of the band
    # (font_size * line ratio per row) plus a small slack, floored at
    # LaTeX's default headheight so a small font never undershoots it.
    headheight_pt <- max(
      .latex_headheight_floor_pt,
      nrow_h *
        preset@font_size *
        .line_ratio(preset@font_family) +
        .latex_headheight_pad_pt
    )
    # Pin the header band's BOTTOM edge on the top-margin line, matching
    # the RTF (`\headery`) / DOCX (`w:header`) placement: the band ends
    # exactly at the top margin and grows upward into it. fancyhdr
    # bottom-aligns the band content (including its depth) at
    # body_top - headsep, and every band row carries a \strut (see
    # .latex_band_slot_text) so that depth is a deterministic 0.3 line
    # pitch — headsep = 0 therefore puts the last row's line-box bottom
    # exactly on the margin line (baseline at body_top - 0.3 * line,
    # identical to the typst backend's header-ascent: 0pt). The gap to
    # the title is the engine's above_title reservation inside the
    # body, not \headsep.
    geometry <- c(
      sprintf("headheight=%gbp", headheight_pt),
      "headsep=0pt"
    )
  }
  if (pf_pop) {
    # Symmetric tightening for the running footer band: one blank line
    # between the body and the footer (derived, not a class default).
    # fancyhdr warns when a line has less room than its strut, whose depth is
    # that of 10pt text for a small font too.
    footskip_pt <- max(1.17 * preset@font_size, 0.8 * preset@font_size + 3.7)
    body <- c(
      body,
      sprintf("\\setlength{\\footskip}{%gbp}", footskip_pt)
    )
  }
  if (ph_pop) {
    body <- c(
      body,
      .latex_band_directives(
        pagehead_ast,
        head = TRUE,
        cs = cs,
        preset = preset
      )
    )
  }
  if (pf_pop) {
    body <- c(
      body,
      .latex_band_directives(
        pagefoot_ast,
        head = FALSE,
        cs = cs,
        preset = preset
      )
    )
  }
  # Head- / footrule width: 0pt by default (the page bands are unruled,
  # galley parity). `style(border_bottom = brdr(), part = "pagehead")`
  # opts a header band into a rule by setting the `pagehead_bottom`
  # chrome region (`pagefoot_top` for the footer band) -> the rule width
  # drives `\headrulewidth` / `\footrulewidth` (Thread G).
  body <- c(
    body,
    sprintf(
      "\\renewcommand{\\headrulewidth}{%s}",
      .latex_band_rule_width(cs, "pagehead_bottom")
    ),
    sprintf(
      "\\renewcommand{\\footrulewidth}{%s}",
      .latex_band_rule_width(cs, "pagefoot_top")
    )
  )
  list(style = body, geometry = geometry)
}

# Resolve a page-band chrome border region to a fancyhdr rule width.
# Returns "0pt" when the region carries no rule (or style "none"), else
# the triple's width in pt.
.latex_band_rule_width <- function(cs, region) {
  triple <- .chrome_border_at(cs, region)
  if (is.null(triple) || identical(triple$style, "none")) {
    return("0pt")
  }
  sprintf("%gpt", as.numeric(triple$width))
}

# Emit the three `\fancyhead[L/C/R]{}` (when head = TRUE) or
# `\fancyfoot[L/C/R]{}` (head = FALSE) directives for one band.
# Empty slots emit `\fancyhead[L]{}` (or equivalent) so any prior
# default for that slot is cleared.
.latex_band_directives <- function(band, head, cs = NULL, preset = NULL) {
  cmd <- if (head) "\\fancyhead" else "\\fancyfoot"
  surface <- if (head) "pagehead" else "pagefoot"
  slot_letters <- c(left = "L", center = "C", right = "R")
  # fancyhdr typesets the head / foot in the output routine at the
  # \documentclass size (10/11/12pt), NOT the body \fontsize, so the page
  # chrome would print larger than an 8pt table. Set the body size as the
  # slot baseline; a cells_pagehead font_size (wrapped below) still wins via
  # its own group.
  size_cmd <- if (is_preset_spec(preset)) {
    .latex_body_font_size_line(preset)
  } else {
    ""
  }
  vapply(
    names(slot_letters),
    function(s) {
      txt <- .latex_band_slot_text(band[[s]], head = head)
      # Per-slot text props (bold / italic / colour / font) from
      # `style(cols = s, part = "pagehead")` wrap the slot content (Thread G).
      node <- .chrome_surface_at_slot(cs, surface, slot = s)
      if (nzchar(txt) && is_style_node(node)) {
        txt <- .latex_wrap_text_props(txt, node)
      }
      if (nzchar(txt) && nzchar(size_cmd)) {
        txt <- paste0(size_cmd, " ", txt)
      }
      sprintf("%s[%s]{%s}", cmd, slot_letters[[s]], txt)
    },
    character(1L)
  )
}

# Collapse N rows of one slot's inline_asts to a single LaTeX
# fragment suitable for the inside of `\fancyhead[L]{...}`. Rows
# join with `\\` (a LaTeX line break that works inside fancyhdr
# slot content). An empty cell is an empty line (`\strut`), and a slot
# without any text is `""`. Token substitution (`{page}` -> `\thepage`, `{npages}`
# -> `\pageref{LastPage}`) runs per-cell after `.render_latex_inline`.
.latex_band_slot_text <- function(slot_asts, head) {
  if (length(slot_asts) == 0L) {
    return("")
  }
  empty <- vapply(
    slot_asts,
    \(ast) !is_inline_ast(ast) || length(ast@runs) == 0L,
    logical(1L)
  )
  # TeX stops at a line break without a line before it.
  if (all(empty)) {
    return("")
  }
  order <- if (head) rev(seq_along(slot_asts)) else seq_along(slot_asts)
  parts <- vapply(
    order,
    function(i) {
      ast <- slot_asts[[i]]
      if (empty[[i]]) {
        return("\\strut")
      }
      # \strut pins every band row to the TeX line box (0.7 above /
      # 0.3 below the baseline at the band's \fontsize), so the band's
      # bottom edge is deterministic — fancyhdr otherwise bottom-aligns
      # the natural ink depth, which shifts with descenders in the
      # content ("Page" vs "PROTOCOL"). The header geometry
      # (headsep = 0, band bottom on the top-margin line) relies on it.
      paste0(
        .latex_resolve_page_tokens(.render_latex_inline(ast)),
        "\\strut"
      )
    },
    character(1L)
  )
  paste(parts, collapse = "\\\\")
}

# Substitute the backend-phase `{page}` and `{npages}` tokens
# inside a flat LaTeX fragment string. `.render_latex_inline`
# escapes braces in plain text, so the tokens arrive here as
# `\{page\}` / `\{npages\}`; we match the escaped form and swap in
# the LaTeX field commands. fancyhdr expands `\thepage` /
# `\pageref{LastPage}` at compile time. Idempotent on text that
# contains neither token.
.latex_resolve_page_tokens <- function(text) {
  text <- gsub("\\{npages\\}", "\\pageref{LastPage}", text, fixed = TRUE)
  text <- gsub("\\{page\\}", "\\thepage{}", text, fixed = TRUE)
  text
}

# Compose the `geometry` package option list from a preset_spec.
# Emits the paper-size keyword; appends `landscape` when set;
# emits per-side margin options driven by `preset@margins`,
# which follows CSS shorthand:
#
# * length 1: all four sides equal
# * length 2: vertical (top + bottom), horizontal (left + right)
# * length 4: top, right, bottom, left
#
# Each value is interpreted in inches. To use different units,
# pass a character expression instead (e.g. `c("2cm","1cm")`).
.latex_geometry_opts <- function(preset) {
  paper <- preset@paper_size
  paper_opt <- switch(
    paper,
    letter = "letterpaper",
    legal = "legalpaper",
    a4 = "a4paper",
    sprintf("%spaper", paper)
  )
  parts <- c(paper_opt, .latex_margin_opts(preset@margins))
  if (identical(preset@orientation, "landscape")) {
    parts <- c(parts, "landscape")
  }
  paste(parts, collapse = ", ")
}

# Expand a CSS-shorthand margin vector to one or more
# `geometry` margin keywords (`margin=` for uniform; `top=` /
# `right=` / `bottom=` / `left=` for per-side). Each element
# routes through `.parse_dim` so numeric inches and character
# units (in/cm/mm/pt/pc) format consistently.
.latex_margin_opts <- function(m) {
  parsed <- lapply(seq_along(m), function(i) {
    .parse_dim(m[[i]], allow_percent = FALSE)
  })
  if (length(parsed) == 1L) {
    return(sprintf("margin=%s", .dim_format(parsed[[1L]])))
  }
  if (length(parsed) == 2L) {
    return(c(
      sprintf("top=%s", .dim_format(parsed[[1L]])),
      sprintf("bottom=%s", .dim_format(parsed[[1L]])),
      sprintf("left=%s", .dim_format(parsed[[2L]])),
      sprintf("right=%s", .dim_format(parsed[[2L]]))
    ))
  }
  c(
    sprintf("top=%s", .dim_format(parsed[[1L]])),
    sprintf("right=%s", .dim_format(parsed[[2L]])),
    sprintf("bottom=%s", .dim_format(parsed[[3L]])),
    sprintf("left=%s", .dim_format(parsed[[4L]]))
  )
}

# LaTeX's standard classes (article / report / book) only
# accept 10pt / 11pt / 12pt as the class option. For other
# sizes we still pass the nearest standard option here and
# scale via `\fontsize` inside the document body — that path
# is added by backend_pdf when it wraps backend_latex's output.
.latex_class_size <- function(font_size) {
  size <- tryCatch(
    as.numeric(font_size),
    error = function(e) .latex_default_class_pt
  )
  if (length(size) == 0L || !is.finite(size)) {
    return(sprintf("%dpt", .latex_default_class_pt))
  }
  if (size <= 10.5) {
    return("10pt")
  }
  if (size <= 11.5) {
    return("11pt")
  }
  "12pt"
}

# Compose the font-family preamble lines. Engine-agnostic:
# emits both a `fontspec` block (used by xelatex / lualatex) and
# a conservative `pdflatex` fallback (mapping common family
# names to their TeX bundle packages). The `iftex` package guard
# keeps the file compilable under all three engines.
#
# `font_family` may be a single generic (`"serif"`/`"sans"`/`"mono"`),
# a single named font (`"Times New Roman"`), or an explicit stack
# (`c("Courier New", "mono")`). For LaTeX we resolve the chain
# via `.resolve_font_stack("latex")` and take the first entry as
# the primary fontspec font; the pdflatex branch picks the right
# TeX bundle from the generic-family hint embedded in the chain.
.latex_font_lines <- function(font_family, font_size) {
  if (length(font_family) == 0L) {
    font_family <- "serif"
  }
  chain <- .resolve_font_stack(font_family, "latex")
  size <- tryCatch(
    as.numeric(font_size),
    error = function(e) .latex_default_class_pt
  )
  if (length(size) == 0L || !is.finite(size)) {
    size <- .latex_default_class_pt
  }
  pdftex_pkg <- .latex_pdftex_font_pkg(font_family)
  c(
    "\\usepackage{iftex}",
    "\\ifPDFTeX",
    if (nzchar(pdftex_pkg)) {
      sprintf("  \\usepackage{%s}", pdftex_pkg)
    } else {
      "  % pdflatex: keep default Computer Modern"
    },
    "\\else",
    "  \\usepackage{fontspec}",
    # TeX would squeeze the spaces of a line to take one word more.
    "  \\defaultfontfeatures{WordSpace={1,1,0}}",
    .latex_fontspec_cascade(chain),
    "\\fi"
  )
}

# The body font-size command. Emitted right AFTER `\begin{document}`, never
# in the preamble: `\begin{document}` issues `\normalsize`, which resets the
# font to the `\documentclass` size (10/11/12pt), so a `\fontsize` placed in
# the preamble is silently discarded. Standard classes have no 8pt option, so
# an 8pt body MUST set its size in the document body or every line (and the
# title / footnote chrome a figure box is sized around) renders too tall.
# `\tabularline` is the height of a line of 1pt: `8\tabularline` that of 8pt.
# A point is 1/72 in here as in Word, `bp` in TeX, whose own `pt` is smaller.
.latex_body_font_size_line <- function(preset) {
  if (is.null(preset) || !is_preset_spec(preset)) {
    preset <- preset_spec()
  }
  size <- tryCatch(
    as.numeric(.effective_font_size(preset)),
    error = function(e) .latex_default_class_pt
  )
  if (length(size) == 0L || !is.finite(size)) {
    size <- .latex_default_class_pt
  }
  sprintf(
    "\\setlength{\\tabularline}{%gbp}\\fontsize{%gbp}{%g\\tabularline}\\selectfont",
    .line_ratio(.effective_font_family(preset)),
    size,
    size
  )
}

# Compose a fontspec `\IfFontExistsTF` cascade for the resolved
# chain. xelatex / lualatex checks each candidate at compile time
# on the consuming machine and uses the first one present —
# analogous to how a browser walks a CSS `font-family` stack. The
# last entry is used unconditionally as the final fallback (no
# `\IfFontExistsTF` wrap, since by then we've exhausted the
# chain and want SOME font to render).
.latex_fontspec_cascade <- function(chain) {
  if (length(chain) == 0L) {
    return("  \\setmainfont{Latin Modern Roman}")
  }
  if (length(chain) == 1L) {
    return(sprintf("  \\setmainfont{%s}", chain[[1L]]))
  }
  # Build nested IfFontExistsTF blocks: each tier tries one font,
  # falls through to the next on failure. The deepest tier is the
  # unconditional final fallback.
  tail_entry <- chain[[length(chain)]]
  inner <- sprintf("\\setmainfont{%s}", tail_entry)
  for (i in seq.int(length(chain) - 1L, 1L)) {
    inner <- sprintf(
      "\\IfFontExistsTF{%s}{\\setmainfont{%s}}{%s}",
      chain[[i]],
      chain[[i]],
      inner
    )
  }
  paste0("  ", inner)
}

# Map a font-family input to a pdflatex package. Generic families
# (`serif` / `sans` / `mono`) route to the TeX Gyre bundles that
# ship with TeX Live — universal where LaTeX is installed. Common
# named families (Times / Helvetica / Arial / Courier / Palatino)
# route to their classic pdflatex bundles. Everything else falls
# back to Computer Modern (the LaTeX default) under pdflatex; the
# `\setmainfont` line under xelatex / lualatex uses the named
# family verbatim.
.latex_pdftex_font_pkg <- function(family) {
  if (length(family) == 0L) {
    return("")
  }
  # For an explicit stack take the head; the chain semantics are
  # CSS-style and pdflatex can only honour one bundle at a time.
  fam <- as.character(family)[[1L]]
  if (.is_generic_family(fam)) {
    return(switch(
      .normalize_generic(fam),
      serif = "tgtermes",
      sans = "tgheros",
      mono = "tgcursor",
      ""
    ))
  }
  fam <- tolower(fam)
  if (grepl("times", fam, fixed = TRUE)) {
    return("mathptmx")
  }
  if (
    grepl("helvetica", fam, fixed = TRUE) || grepl("arial", fam, fixed = TRUE)
  ) {
    return("helvet")
  }
  if (grepl("courier", fam, fixed = TRUE)) {
    return("courier")
  }
  if (grepl("palatino", fam, fixed = TRUE)) {
    return("mathpazo")
  }
  ""
}

# ---------------------------------------------------------------------
# Register with the backend dispatcher
# ---------------------------------------------------------------------

.register_backend("latex", backend_latex)
