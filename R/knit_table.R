# knit_table.R -- the real table inside a document or a notebook.
#
# Quarto and R Markdown show HTML only on web pages. For Word and Typst a
# chunk can hand Pandoc a piece of that format instead, and it goes into the
# document unchanged. Both writers make whole files, so what belongs to a
# file of its own (page, section, styles, links kept in other parts) is
# taken out here.

# A raw block for Word or Typst. NULL if there is none for this table, and
# then the caller prints a Markdown table: another format, a figure, or
# pictures in cells (they are files of their own).
.knit_raw <- function(x, to) {
  if (!to %in% c("docx", "typst") || !is_tabular_spec(x)) {
    return(NULL)
  }
  grid <- .knit_grid(x, to)
  if (is.null(grid) || length(.grid_images(grid))) {
    return(NULL)
  }
  .fidelity_warn_reset()
  raw <- if (to == "docx") .knit_docx(grid) else .knit_typst(grid)
  kind <- if (to == "docx") "openxml" else "typst"
  knitr::asis_output(sprintf("\n\n```{=%s}\n%s\n```\n\n", kind, raw))
}

# The table laid out for the usual page of a document: upright, with 1 inch
# around. A table wider than that gets smaller text, down to 8 pt. Then its
# widest column wraps, if half of its width is enough, or else all of them.
.knit_grid <- function(x, to) {
  call <- rlang::caller_env()
  x <- preset(x, orientation = "portrait", margins = 1)
  resolve <- function(...) {
    fits <- TRUE
    grid <- withCallingHandlers(
      .resolve_spec_to_grid(preset(x, ...), format = to, call = call),
      tabular_warning_layout = function(w) {
        fits <<- FALSE
        invokeRestart("muffleWarning")
      }
    )
    list(grid = grid, fits = fits)
  }
  size <- .effective_font_size(x@preset)
  for (size in seq(size, min(size, 8))) {
    got <- resolve(font_size = size)
    if (got$fits) break
  }
  if (!got$fits) {
    width <- unlist(lapply(got$grid@metadata$cols, \(col) {
      if (is.numeric(col@width)) col@width
    }))
    widest <- which.max(width)
    # 1 pt of room for each column, or Word wraps a text that just fits.
    less <- .available_content_width(x@preset) -
      sum(width[-widest]) -
      length(width) / 72
    if (isTRUE(less >= width[[widest]] / 2)) {
      width <- stats::setNames(less, names(widest))
      x <- define_cols(x, width = width)
      got <- resolve(font_size = size)
    }
  }
  if (!got$fits) {
    got <- resolve(font_size = size, width_mode = "window")
  }
  grid <- got$grid
  if (!.grid_has_columns(grid)) {
    return(NULL)
  }
  meta <- grid@metadata
  # Word: the notes stand under the table, not at the foot of the page.
  meta$repeat_footnotes <- FALSE
  S7::set_props(grid, metadata = meta)
}

.knit_typst <- function(grid) {
  lines <- .render_typst_doc(grid)
  page <- which(lines == "#set page(")
  end <- page - 1L + which(lines[-seq_len(page - 1L)] == ")")[[1L]]
  lines <- c(.typst_double_definition(lines), lines[-seq_len(end)])
  # A new page is not allowed inside everything a document can have.
  lines[lines == "#pagebreak()"] <- "#v(12pt)"
  # The document's own text may be justified and hyphenated.
  own <- c("#set par(justify: false)", "#set text(hyphenate: false)")
  paste(c("#[", own, lines, "]", "#v(6pt)"), collapse = "\n")
}

.knit_docx <- function(grid) {
  xml <- .docx_zip_entries(grid)[["word/document.xml"]]
  xml <- sub("(?s)^.*?<w:body>", "", xml, perl = TRUE)
  xml <- sub("</w:body></w:document>", "", xml, fixed = TRUE)
  xml <- gsub("(?s)<w:sectPr>.*?</w:sectPr>", "", xml, perl = TRUE)
  xml <- gsub(
    "(?s)<w:hyperlink r:id=\"link:([^\"]*)\">(.*?)</w:hyperlink>",
    "<w:fldSimple w:instr=\" HYPERLINK &quot;\\1&quot; \">\\2</w:fldSimple>",
    xml,
    perl = TRUE
  )
  .knit_docx_looks(
    xml,
    .docx_default_rpr(.docx_resolve_preset(grid@metadata$preset))
  )
}

# Write what our paragraph styles say into every paragraph and run, because
# the document has styles of its own. `rpr` is the font and size.
.knit_docx_looks <- function(xml, rpr) {
  space <- "<w:spacing w:before=\"0\" w:after=\"0\" w:line=\"240\" w:lineRule=\"auto\"/>"
  xml <- gsub("<w:p/>", "<w:p></w:p>", xml, fixed = TRUE)
  xml <- gsub("<w:pPr/>", "", xml, fixed = TRUE)
  xml <- gsub("<w:p>(?!<w:pPr>)", "<w:p><w:pPr></w:pPr>", xml, perl = TRUE)
  xml <- gsub("<w:r>(?!<w:rPr>)", "<w:r><w:rPr></w:rPr>", xml, perl = TRUE)
  at <- gregexpr("(?s)<w:p>.*?</w:p>", xml, perl = TRUE)
  par <- regmatches(xml, at)[[1L]]
  title <- grepl("<w:pStyle w:val=\"TabularTitle\"/>", par, fixed = TRUE)
  par <- gsub("<w:pStyle w:val=\"Tabular(Title|Foot)\"/>", "", par)
  middle <- title & !grepl("<w:jc ", par, fixed = TRUE)
  par[middle] <- sub(
    "</w:pPr>",
    "<w:jc w:val=\"center\"/></w:pPr>",
    par[middle],
    fixed = TRUE
  )
  own <- grepl("<w:spacing ", par, fixed = TRUE)
  par[own] <- gsub(
    "<w:spacing (?!w:before)",
    "<w:spacing w:before=\"0\" w:after=\"0\" ",
    par[own],
    perl = TRUE
  )
  par[!own] <- sub(
    "(?=<w:ind |<w:jc |</w:pPr>)",
    space,
    par[!own],
    perl = TRUE
  )
  par <- ifelse(
    title,
    gsub("<w:rPr>", paste0("<w:rPr>", rpr, "<w:b/>"), par, fixed = TRUE),
    gsub("<w:rPr>", paste0("<w:rPr>", rpr), par, fixed = TRUE)
  )
  regmatches(xml, at) <- list(par)
  # The last of two equal properties wins: the one the run had itself.
  at <- gregexpr("(?s)(?<=<w:rPr>).*?(?=</w:rPr>)", xml, perl = TRUE)
  found <- regmatches(xml, at)[[1L]]
  once <- unique(found)
  sorted <- vapply(once, .docx_sort_rpr, "", USE.NAMES = FALSE)
  regmatches(xml, at) <- list(sorted[match(found, once)])
  xml
}

# ---------------------------------------------------------------------
# Jupyter
# ---------------------------------------------------------------------

# The R kernel asks for HTML with this generic. NAMESPACE names the class as
# S7 writes it, and the methods wait there until repr is loaded.

#' @rawNamespace S3method(repr::repr_html, "tabular::tabular_spec", repr_html.tabular_spec)
#' @noRd
repr_html.tabular_spec <- function(obj, ...) {
  .notebook_html(obj)
}

#' @rawNamespace S3method(repr::repr_html, "tabular::figure_spec", repr_html.figure_spec)
#' @noRd
repr_html.figure_spec <- function(obj, ...) {
  .notebook_html(obj)
}

# On white paper, because a notebook can be dark. Jupyter also colours and
# stripes every table, and that must not reach ours.
.notebook_html <- function(x) {
  css <- paste0(
    ".tabular-paper{background:#fff;color:#212529;padding:12px;}",
    ".tabular-paper .tabular-doc .tabular-table{color:#212529;}",
    ".tabular-paper .tabular-doc .tabular-table tr:nth-child(n),",
    ".tabular-paper .tabular-doc .tabular-table tr:hover{background:none;}"
  )
  paste0(
    "<style>",
    css,
    "</style>\n<div class=\"tabular-paper\">\n",
    as.character(.spec_as_html_tags(x)),
    "\n</div>"
  )
}
