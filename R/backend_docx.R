# backend_docx.R — DOCX (Office Open XML, ECMA-376) backend.
# Consumes a resolved `tabular_grid` and writes a regulatory-grade
# `.docx` ZIP package whose page chrome, header bands, decimal
# alignment, multi-page pagination, inline formatting, and per-cell
# styling all honour the canonical submission layout contract. Output
# renders identically in Microsoft Word and LibreOffice Writer;
# no JVM, no `pandoc`, no `officer`.
#
# Architecture. The `.docx` is a ZIP archive with this fixed file
# set (see ECMA-376 Part 1 §11):
#
#   [Content_Types].xml          MIME map for the manifest
#   _rels/.rels                  top-level relationships
#   docProps/app.xml             creator = "tabular", version
#   docProps/core.xml            title = spec@titles[1], created
#   word/document.xml            body content: titles + table + footnotes
#   word/_rels/document.xml.rels document-level rels (styles + chrome)
#   word/footer1.xml             pagefoot_ast (only if populated)
#   word/header1.xml             pagehead_ast (only if populated)
#   word/_rels/<part>.xml.rels   links and images of a header or footer
#   word/settings.xml            compat mode + default tab stops
#   word/styles.xml              Default style: font_family + font_size
#
# Byte-determinism. Two `emit()` calls with the same input produce
# byte-identical .docx output (FDA reproducibility requirement).
# Two guarantees:
#   (1) Fixed mtime per zip entry — every file is `Sys.setFileTime()`d
#       to `.docx_fixed_mtime` (1980-01-01 00:00:00 UTC, the FAT
#       epoch floor) before zipping.
#   (2) Stable entry order — `[Content_Types].xml` pinned first per
#       OPC §11, remainder sorted alphabetically. No randomness.
#
# Width consumption. DOCX uses twips (1/1440 inch) for table grids.
# `<w:tblGrid><w:gridCol w:w="...">` reads `meta$cols` numeric
# inches (engine-resolved) and rounds to integer twips. The same
# unit conversion table feeds RTF, so cross-backend width parity
# is byte-for-byte (asserted in tests/testthat/test-backend_html.R).
#
# Inline ASTs render through `.render_docx_inline()` — a recursive
# walker over the `inline_ast@runs` list:
#
#   plain    -> <w:r><w:t xml:space="preserve">TEXT</w:t></w:r>
#   bold     -> <w:r><w:rPr><w:b/></w:rPr><w:t>...</w:t></w:r>
#   italic   -> <w:r><w:rPr><w:i/></w:rPr>...</w:r>
#   sup      -> <w:r><w:rPr><w:vertAlign w:val="superscript"/></w:rPr>...
#   sub      -> <w:r><w:rPr><w:vertAlign w:val="subscript"/></w:rPr>...
#   code     -> <w:r><w:rPr><w:rFonts w:ascii="Courier New".../>...
#   link     -> <w:hyperlink r:id="rIdN">...</w:hyperlink> + rels entry
#   span     -> children only
#   newline  -> <w:r><w:br/></w:r>
#
# Per-cell style cascade. DOCX is the first backend to fully consume
# `pages[[i]]$cells_style` — `.docx_tcPr_from_style()` translates
# `style_node@background / rule_above / rule_below / border_*` to
# `<w:tcPr>`; `.docx_rPr_from_style()` translates `@bold / italic /
# underline / color / font_family / font_size` to `<w:rPr>`.

# ---------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------

# OOXML namespace declarations needed on every `<w:document>` /
# `<w:hdr>` / `<w:ftr>` root. Pandoc and officer both declare the
# full nine-namespace prologue (w / m / r / o / v / w10 / a / pic /
# wp) even when the document body uses only `w:` elements; Word
# on macOS schema-validates the prologue and rejects documents
# that omit any of them. Kept in one place so all roots emit the
# identical prologue and byte-determinism stays trivial.
.docx_ns_decls <- paste(
  "xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"",
  "xmlns:m=\"http://schemas.openxmlformats.org/officeDocument/2006/math\"",
  "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"",
  "xmlns:o=\"urn:schemas-microsoft-com:office:office\"",
  "xmlns:v=\"urn:schemas-microsoft-com:vml\"",
  "xmlns:w10=\"urn:schemas-microsoft-com:office:word\"",
  "xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\"",
  "xmlns:pic=\"http://schemas.openxmlformats.org/drawingml/2006/picture\"",
  "xmlns:wp=\"http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing\"",
  sep = " "
)

# Bare XML prologue. Pandoc omits `standalone="yes"`; Word on macOS
# rejects standalone-declared OOXML when the package references
# external relationships (which every OOXML doc does). Match
# pandoc's prologue exactly.
.docx_xml_prologue <- "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"

# Fixed mtime for every zip entry. The FAT filesystem epoch floor
# (1980-01-01 00:00:00 UTC) — anything earlier is invalid in a zip
# central directory. This is the OOXML reproducibility convention.
.docx_fixed_mtime <- as.POSIXct("1980-01-01 00:00:00", tz = "UTC")

# ---------------------------------------------------------------------
# Backend entry — receives the resolved grid + a writable file path
# ---------------------------------------------------------------------

# Render `grid` to a `.docx` ZIP at `file`. Called by `emit()` via
# the backend registry. Returns the file path invisibly.
backend_docx <- function(grid, file) {
  grids <- .as_grids(grid)
  entries <- if (length(grids) == 1L) {
    .docx_grid_entries(grids[[1L]])
  } else {
    .docx_stack_entries(grids)
  }
  .docx_write_zip(.docx_resolve_refs(entries), file)
  invisible(file)
}

.docx_grid_entries <- function(grid) {
  if (.is_figure_grid(grid)) {
    .docx_figure_zip_entries(grid)
  } else {
    .docx_zip_entries(grid)
  }
}

# Give every link and image its relationship. The renderers name the target
# itself: `r:id="link:<address>"` and `r:embed="image:<file>"`. Word looks an
# id up in the relationships of the part it stands in, so the document and
# each header and footer get their own. Text in a cell cannot look like a
# reference, because its `<` is escaped.
.docx_resolve_refs <- function(entries) {
  entries <- as.list(entries)
  base <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
  kinds <- list(
    list(
      tag = "<w:hyperlink r:id=\"",
      key = "link:",
      rel = paste0(
        base,
        "hyperlink\" Target=\"%s\" TargetMode=\"External\"/>"
      )
    ),
    list(
      tag = "<a:blip r:embed=\"",
      key = "image:",
      rel = paste0(base, "image\" Target=\"media/%s\"/>")
    )
  )
  parts <- grep(
    "^word/(document|header|footer)",
    names(entries),
    value = TRUE
  )
  for (part in parts) {
    rels_name <- sprintf("word/_rels/%s.rels", basename(part))
    rels <- entries[[rels_name]] %||% .docx_no_rels
    used <- as.integer(sub(
      "Id=\"rId",
      "",
      regmatches(rels, gregexpr("Id=\"rId[0-9]+", rels))[[1L]]
    ))
    next_id <- max(0L, used) + 1L
    for (kind in kinds) {
      bits <- strsplit(entries[[part]], kind$tag, fixed = TRUE)[[1L]]
      if (length(bits) < 2L) {
        next
      }
      target <- substring(sub("\".*", "", bits[-1L]), nchar(kind$key) + 1L)
      found <- unique(target)
      ids <- sprintf("rId%d", seq.int(next_id, length.out = length(found)))
      next_id <- next_id + length(found)
      bits[-1L] <- paste0(
        ids[match(target, found)],
        substring(bits[-1L], nchar(kind$key) + nchar(target) + 1L)
      )
      entries[[part]] <- paste(bits, collapse = kind$tag)
      added <- sprintf(
        paste0("<Relationship Id=\"%s\" Type=\"", kind$rel),
        ids,
        found
      )
      rels <- sub(
        "</Relationships>",
        paste0(paste(added, collapse = ""), "</Relationships>"),
        rels,
        fixed = TRUE
      )
      entries[[rels_name]] <- rels
    }
  }
  entries <- .docx_number_drawings(.docx_declare_images(entries))
  # Word rejects a file whose first part is not `[Content_Types].xml`. The
  # rest go in alphabetical order, so that the same table gives the same file.
  ct_name <- "[Content_Types].xml"
  entries[c(ct_name, sort(setdiff(names(entries), ct_name)))]
}

# Number the drawings through the whole file, since Word wants no number
# twice. Images in text come with number 0; a file with only figures is
# numbered already.
.docx_number_drawings <- function(entries) {
  tag <- "<wp:docPr id=\""
  drawn <- Filter(
    \(x) is.character(x) && any(grepl(tag, x, fixed = TRUE)),
    entries
  )
  if (!any(grepl(paste0(tag, "0\""), unlist(drawn), fixed = TRUE))) {
    return(entries)
  }
  n <- 0L
  for (part in names(drawn)) {
    bits <- strsplit(drawn[[part]], tag, fixed = TRUE)[[1L]]
    bits[-1L] <- paste0(
      n + seq_len(length(bits) - 1L),
      sub("^[0-9]+", "", bits[-1L])
    )
    n <- n + length(bits) - 1L
    entries[[part]] <- paste(bits, collapse = tag)
  }
  entries
}

# Tell Word the type of the image files in `word/media/`.
.docx_declare_images <- function(entries) {
  media <- grep("^word/media/", names(entries), value = TRUE)
  ext <- unique(tools::file_ext(media))
  if (length(ext) == 0L) {
    return(entries)
  }
  type <- "<Default Extension=\"xml\" ContentType=\"application/xml\"/>"
  entries[["[Content_Types].xml"]] <- sub(
    type,
    paste0(
      type,
      paste(
        sprintf(
          "<Default Extension=\"%s\" ContentType=\"image/%s\"/>",
          ext,
          sub("^jpg$", "jpeg", ext)
        ),
        collapse = ""
      )
    ),
    entries[["[Content_Types].xml"]],
    fixed = TRUE
  )
  entries
}

# ---------------------------------------------------------------------
# Several grids in one file
# ---------------------------------------------------------------------

# Join the parts of several grids into one document. Each grid keeps its own
# section, so its own paper, orientation and margins, and its own header and
# footer parts. Text here is taken apart by its tags only: `<` in a cell is
# escaped, so no cell can look like one.
.docx_stack_entries <- function(grids) {
  presets <- lapply(grids, \(g) .docx_resolve_preset(g@metadata$preset))
  # Font and size of the running text. A grid that differs from the first
  # gets paragraph styles of its own.
  base <- lapply(presets, .docx_default_rpr)
  # rId1 to rId5 are the parts that the whole document shares.
  next_rid <- 6L
  out <- list()
  body <- character()
  rels <- types <- fonts <- styles <- character()
  bands <- c(header = FALSE, footer = FALSE)
  for (k in seq_along(grids)) {
    meta <- grids[[k]]@metadata
    meta$rid_start <- next_rid
    item <- as.list(.docx_grid_entries(
      S7::set_props(grids[[k]], metadata = meta)
    ))
    item_rels <- .docx_elements(
      item[["word/_rels/document.xml.rels"]],
      "Relationship"
    )
    xml <- item[["word/document.xml"]]
    xml <- sub("(?s)^.*?<w:body>", "", xml, perl = TRUE)
    xml <- sub("</w:body></w:document>", "", xml, fixed = TRUE)
    next_rid <- next_rid + length(item_rels) - 5L
    item_types <- .docx_elements(
      item[["[Content_Types].xml"]],
      "(?:Default|Override)"
    )
    for (band in names(bands)) {
      from <- paste0(band, "1.xml")
      to <- paste0(band, k, ".xml")
      part <- item[[paste0("word/", from)]]
      if (is.null(part) && bands[[band]]) {
        # Word gives a section without one the header of the section before.
        part <- .docx_blank_band(band)
        rid <- sprintf("rId%d", next_rid)
        next_rid <- next_rid + 1L
        item_rels <- c(item_rels, .docx_band_rel(band, rid, to))
        item_types <- c(item_types, .docx_band_type(band, to))
        xml <- gsub(
          "<w:sectPr>",
          sprintf(
            "<w:sectPr><w:%sReference r:id=\"%s\" w:type=\"default\"/>",
            band,
            rid
          ),
          xml,
          fixed = TRUE
        )
      }
      if (is.null(part)) {
        next
      }
      bands[[band]] <- TRUE
      item_rels <- sub(
        sprintf("Target=\"%s\"", from),
        sprintf("Target=\"%s\"", to),
        item_rels,
        fixed = TRUE
      )
      item_types <- sub(
        sprintf("\"/word/%s\"", from),
        sprintf("\"/word/%s\"", to),
        item_types,
        fixed = TRUE
      )
      if (!identical(base[[k]], base[[1L]])) {
        part <- .docx_restyle(part, k)
      }
      out[[paste0("word/", to)]] <- part
    }
    if (!identical(base[[k]], base[[1L]])) {
      xml <- .docx_restyle(xml, k)
      styles <- c(styles, .docx_item_styles(base[[k]], k))
    }
    body <- c(body, if (k < length(grids)) .docx_close_section(xml) else xml)
    rels <- unique(c(rels, item_rels))
    types <- unique(c(types, item_types))
    fonts <- c(fonts, .docx_elements(item[["word/fontTable.xml"]], "w:font"))
    media <- grep("^word/media/", names(item), value = TRUE)
    out[media] <- item[media]
    if (k == 1L) {
      shared <- item
    }
  }
  fonts <- fonts[
    !duplicated(sub("^<w:font (w:name=\"[^\"]*\").*", "\\1", fonts))
  ]

  # Parts of the first grid, with the joined content in place of its own.
  refill <- function(part, tag, content) {
    pattern <- sprintf("(?s)(<%s[^>]*>).*(</%s>)", tag, tag)
    ends <- regmatches(part, regexec(pattern, part, perl = TRUE))[[1L]]
    paste0(
      .docx_xml_prologue,
      ends[[2L]],
      paste(content, collapse = ""),
      ends[[3L]]
    )
  }
  for (name in c(
    "_rels/.rels",
    "docProps/app.xml",
    "docProps/core.xml",
    "word/settings.xml",
    "word/theme/theme1.xml",
    "word/webSettings.xml"
  )) {
    out[[name]] <- shared[[name]]
  }
  out[["[Content_Types].xml"]] <- refill(
    shared[["[Content_Types].xml"]],
    "Types",
    types
  )
  out[["word/_rels/document.xml.rels"]] <- refill(
    shared[["word/_rels/document.xml.rels"]],
    "Relationships",
    rels
  )
  out[["word/fontTable.xml"]] <- refill(
    shared[["word/fontTable.xml"]],
    "w:fonts",
    fonts
  )
  out[["word/styles.xml"]] <- sub(
    "</w:styles>",
    paste0(paste(styles, collapse = ""), "</w:styles>"),
    shared[["word/styles.xml"]],
    fixed = TRUE
  )
  out[["word/document.xml"]] <- paste0(
    .docx_xml_prologue,
    "<w:document ",
    .docx_ns_decls,
    "><w:body>",
    paste(body, collapse = ""),
    "</w:body></w:document>"
  )
  out
}

# Every `<tag .../>` or `<tag ...>...</tag>` directly in a part.
.docx_elements <- function(xml, tag) {
  pattern <- sprintf("(?s)<(%s) [^>]*?(?:/>|>.*?</\\1>)", tag)
  regmatches(xml, gregexpr(pattern, xml, perl = TRUE))[[1L]]
}

# Move the section settings at the end of a body into its last paragraph,
# which ends the section there. After a table the paragraph is an extra one,
# 1pt high so that it does not push a full page onto the next.
.docx_close_section <- function(xml) {
  at <- gregexpr("<w:sectPr>", xml, fixed = TRUE)[[1L]]
  at <- at[[length(at)]]
  sect <- substring(xml, at)
  xml <- substring(xml, 1L, at - 1L)
  if (endsWith(xml, "</w:p>")) {
    at <- gregexpr("<w:p>", xml, fixed = TRUE)[[1L]]
    at <- at[[length(at)]]
    before <- substring(xml, 1L, at - 1L)
    last <- substring(xml, at)
    last <- if (startsWith(last, "<w:p><w:pPr>")) {
      sub("</w:pPr>", paste0(sect, "</w:pPr>"), last, fixed = TRUE)
    } else {
      sub(
        "<w:p>",
        paste0("<w:p><w:pPr>", sect, "</w:pPr>"),
        last,
        fixed = TRUE
      )
    }
    return(paste0(before, last))
  }
  paste0(
    sub("<w:p/>$", "", xml),
    "<w:p><w:pPr><w:spacing w:line=\"20\" w:lineRule=\"exact\"/>",
    sect,
    "</w:pPr></w:p>"
  )
}

# Give every paragraph the paragraph styles of grid `k`.
.docx_restyle <- function(xml, k) {
  style <- sprintf("<w:pStyle w:val=\"Tabular%d\"/>", k)
  xml <- gsub("<w:p/>", "<w:p></w:p>", xml, fixed = TRUE)
  xml <- gsub("<w:p>(?!<w:pPr>)", "<w:p><w:pPr></w:pPr>", xml, perl = TRUE)
  xml <- gsub(
    "<w:p><w:pPr>(?!<w:pStyle )",
    paste0("<w:p><w:pPr>", style),
    xml,
    perl = TRUE
  )
  gsub(
    "<w:pStyle w:val=\"(TabularTitle|TabularFoot)\"/>",
    sprintf("<w:pStyle w:val=\"\\1%d\"/>", k),
    xml
  )
}

# The three paragraph styles of grid `k`, which `.docx_restyle()` names.
.docx_item_styles <- function(rpr, k) {
  style <- function(id, name, based_on, ppr, rpr) {
    paste0(
      sprintf(
        "<w:style w:type=\"paragraph\" w:customStyle=\"1\" w:styleId=\"%s%d\">",
        id,
        k
      ),
      sprintf("<w:name w:val=\"%s %d\"/>", name, k),
      sprintf("<w:basedOn w:val=\"%s\"/><w:qFormat/>", based_on),
      ppr,
      rpr,
      "</w:style>"
    )
  }
  own <- sprintf("Tabular%d", k)
  c(
    style(
      "Tabular",
      "Tabular",
      "Normal",
      "",
      paste0("<w:rPr>", rpr, "</w:rPr>")
    ),
    style(
      "TabularTitle",
      "Tabular Title",
      own,
      "<w:pPr><w:jc w:val=\"center\"/></w:pPr>",
      "<w:rPr><w:b/></w:rPr>"
    ),
    style(
      "TabularFoot",
      "Tabular Footnote",
      own,
      "<w:pPr><w:jc w:val=\"left\"/></w:pPr>",
      ""
    )
  )
}

# An empty header or footer, one line of 1pt.
.docx_blank_band <- function(band) {
  tag <- if (identical(band, "header")) "w:hdr" else "w:ftr"
  paste0(
    .docx_xml_prologue,
    sprintf("<%s %s>", tag, .docx_ns_decls),
    "<w:p><w:pPr><w:spacing w:line=\"20\" w:lineRule=\"exact\"/></w:pPr></w:p>",
    sprintf("</%s>", tag)
  )
}

# ---------------------------------------------------------------------
# Figure rendering (metadata$content_type == "figure")
# ---------------------------------------------------------------------

# Build the full OPC part set for a figure. Returns a named LIST whose
# text parts are UTF-8 strings and whose `word/media/image*` parts are raw
# image bytes (`.docx_write_zip` branches on `is.raw`). One image per page;
# footnotes trail each image in the body, the pagefoot band rides the page
# footer. This is the one DOCX path that embeds binary media + DrawingML.
.docx_figure_zip_entries <- function(grid) {
  meta <- grid@metadata
  pages <- grid@pages
  preset <- .docx_resolve_preset(meta$preset)
  cs <- meta$chrome_style %||% chrome_style()
  has_ph <- .page_band_is_populated(meta$pagehead_ast)
  has_footer <- .page_band_is_populated(meta$pagefoot_ast)

  n_img <- length(pages)
  rid_map <- .docx_rid_map(has_ph, has_footer, meta$rid_start %||% 6L)
  exts <- vapply(pages, function(p) p$image_ext %||% "png", character(1))
  # Image numbers run on through a file with several figures.
  offset <- meta$image_offset %||% 0L
  media_names <- sprintf("image%d.%s", seq_len(n_img) + offset, exts)

  doc_xml <- .docx_figure_document_xml(grid, preset, rid_map, media_names, cs)

  entries <- list(
    "[Content_Types].xml" = .docx_content_types(has_ph, has_footer),
    "_rels/.rels" = .docx_root_rels(),
    "docProps/app.xml" = .docx_app_xml(),
    "docProps/core.xml" = .docx_core_xml(meta),
    "word/_rels/document.xml.rels" = .docx_doc_rels(rid_map),
    "word/document.xml" = doc_xml,
    "word/fontTable.xml" = .docx_font_table(preset),
    "word/settings.xml" = .docx_settings_xml(),
    "word/styles.xml" = .docx_styles_xml(preset),
    "word/theme/theme1.xml" = .docx_theme_xml(preset),
    "word/webSettings.xml" = .docx_web_settings_xml()
  )
  if (has_ph) {
    entries[["word/header1.xml"]] <- .docx_header_xml(
      meta$pagehead_ast,
      preset,
      cs = cs
    )
  }
  if (has_footer) {
    entries[["word/footer1.xml"]] <- .docx_footer_xml(
      meta$pagefoot_ast,
      preset,
      footnote_block = "",
      cs = cs
    )
  }
  # Raw media parts.
  for (i in seq_len(n_img)) {
    entries[[paste0("word/media/", media_names[[i]])]] <- pages[[
      i
    ]]$image_bytes
  }
  entries
}

# rId registry for a figure: the five fixed XML parts, optional header /
# footer, then one image rId per page.
# Compose word/document.xml for a figure: per page, the title paragraphs,
# the image (a single-cell table sized to the body content box so the cell
# `<w:vAlign>` places it vertically and the paragraph `<w:jc>` horizontally),
# and the footnote paragraphs. A page break separates pages; the trailing
# `<w:sectPr>` carries page geometry + header / footer refs.
.docx_figure_document_xml <- function(
  grid,
  preset,
  rid_map,
  media_names,
  cs
) {
  pages <- grid@pages
  meta <- grid@metadata
  # Inter-section blank-line pads, resolved once from the spacing gaps
  # (`style()` per-surface override wins, else the preset `spacing` gap).
  # Footnotes follow the exact-height image table, so they bottom in the
  # content flow (the single shared footer1.xml cannot carry per-page
  # figure footnotes, so they are not routed through it).
  blank_p <- "<w:p/>"
  # A blank paragraph carrying only the page-break property; used to start
  # each continuation page on a fresh page (see the loop below).
  break_p <- "<w:p><w:pPr><w:pageBreakBefore/></w:pPr></w:p>"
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
  body_parts <- character()
  for (i in seq_along(pages)) {
    pg <- pages[[i]]
    title_block <- .docx_title_block(
      pg$titles_ast,
      preset = preset,
      cs = cs
    )
    titles <- if (length(pg$titles_ast) > 0L) {
      c(
        rep(blank_p, pad_above_title),
        title_block,
        rep(blank_p, pad_title_to_body)
      )
    } else {
      character()
    }
    drawing <- .docx_figure_drawing(
      media_names[[i]],
      pg$draw_w_in,
      pg$draw_h_in,
      i + (meta$image_offset %||% 0L)
    )
    foot_block <- .docx_footnote_block(
      pg$footnotes_ast %||% list(),
      preset = preset,
      cs = cs
    )
    foot <- if (length(pg$footnotes_ast %||% list()) > 0L) {
      c(rep(blank_p, pad_body_to_foot), foot_block)
    } else {
      character()
    }
    page_parts <- c(
      titles,
      .docx_figure_image_table(pg, drawing),
      foot
    )
    # Pages after the first start on a fresh page via a STRUCTURAL
    # `<w:pageBreakBefore/>` paragraph property, NOT a standalone
    # `<w:br w:type="page"/>` paragraph (which is stranded onto its own blank
    # page when the preceding exact-height figure block fills the page). The
    # page's leading blank pad already exists, so reuse it as the break
    # carrier (no extra line); a page with no leading pad (titles stripped,
    # or a title-less page leading with the image table) gets a dedicated
    # carrier, which also keeps the two adjacent image tables from merging.
    if (i > 1L) {
      if (length(page_parts) > 0L && identical(page_parts[[1L]], blank_p)) {
        page_parts[[1L]] <- break_p
      } else {
        page_parts <- c(break_p, page_parts)
      }
    }
    body_parts <- c(body_parts, page_parts)
  }
  # The body must not end on a table: Word requires a paragraph after a
  # table, and the final section `<w:sectPr>` is a bare child of `<w:body>`
  # (OOXML, mirroring the table path). A figure whose last page has no
  # footnotes ends on the image table, so append a terminal empty paragraph.
  if (
    length(body_parts) > 0L &&
      startsWith(body_parts[[length(body_parts)]], "<w:tbl")
  ) {
    body_parts <- c(body_parts, blank_p)
  }
  body <- paste0(
    paste(body_parts, collapse = ""),
    .docx_section_pr(
      preset,
      rid_map,
      head_rows = .page_band_nrow(grid@metadata$pagehead_ast),
      foot_rows = .page_band_nrow(grid@metadata$pagefoot_ast)
    )
  )
  paste0(
    .docx_xml_prologue,
    "<w:document ",
    .docx_ns_decls,
    "><w:body>",
    body,
    "</w:body></w:document>"
  )
}

# One image as an inline DrawingML `<w:drawing>`. EMU = inches * 914400.
# `media` is the image's file name in `word/media/`; `.docx_resolve_refs()`
# gives it its relationship.
.docx_figure_drawing <- function(media, draw_w_in, draw_h_in, idx, alt = "") {
  cx <- .docx_emu(draw_w_in)
  cy <- .docx_emu(draw_h_in)
  name <- sprintf("Figure %d", idx)
  paste0(
    "<w:drawing>",
    "<wp:inline distT=\"0\" distB=\"0\" distL=\"0\" distR=\"0\">",
    sprintf("<wp:extent cx=\"%d\" cy=\"%d\"/>", cx, cy),
    "<wp:effectExtent l=\"0\" t=\"0\" r=\"0\" b=\"0\"/>",
    sprintf(
      "<wp:docPr id=\"%d\" name=\"%s\"%s/>",
      idx,
      name,
      if (nzchar(alt)) {
        sprintf(" descr=\"%s\"", .docx_escape_attr(alt))
      } else {
        ""
      }
    ),
    "<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect=\"1\"/></wp:cNvGraphicFramePr>",
    "<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/picture\">",
    "<pic:pic>",
    sprintf(
      "<pic:nvPicPr><pic:cNvPr id=\"%d\" name=\"%s\"/><pic:cNvPicPr/></pic:nvPicPr>",
      idx,
      name
    ),
    sprintf(
      "<pic:blipFill><a:blip r:embed=\"image:%s\"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>",
      media
    ),
    sprintf(
      "<pic:spPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"%d\" cy=\"%d\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom></pic:spPr>",
      cx,
      cy
    ),
    "</pic:pic>",
    "</a:graphicData></a:graphic>",
    "</wp:inline></w:drawing>"
  )
}

# Single-cell table sized to the body content box, holding one figure's
# drawing. `<w:trHeight w:hRule="exact">` pins the row to the box height so
# the cell `<w:vAlign>` (valign) is exact; the paragraph `<w:jc>` (halign)
# positions the image horizontally within the cell.
.docx_figure_image_table <- function(pg, drawing) {
  place <- pg$place %||% list(halign = "center", valign = "middle")
  box_w <- as.integer(round(
    place$width_twips %||% .inches_to_twips(pg$draw_w_in)
  ))
  box_h <- as.integer(round(place$height_twips %||% 0))
  trheight <- if (box_h > 0L) {
    sprintf("<w:trHeight w:hRule=\"exact\" w:val=\"%d\"/>", box_h)
  } else {
    ""
  }
  valign_tok <- .docx_valign_token(place$valign %||% "middle")
  jc_tok <- .docx_align_token(place$halign %||% "center")
  paste0(
    "<w:tbl><w:tblPr>",
    sprintf("<w:tblW w:w=\"%d\" w:type=\"dxa\"/>", box_w),
    "<w:tblLayout w:type=\"fixed\"/>",
    # Without this Word adds 108 twips on each side, and a picture as wide as
    # the page does not fit (#105).
    "<w:tblCellMar><w:left w:w=\"0\" w:type=\"dxa\"/>",
    "<w:right w:w=\"0\" w:type=\"dxa\"/></w:tblCellMar>",
    "</w:tblPr>",
    sprintf("<w:tblGrid><w:gridCol w:w=\"%d\"/></w:tblGrid>", box_w),
    "<w:tr><w:trPr>",
    trheight,
    "</w:trPr>",
    "<w:tc><w:tcPr>",
    sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", box_w),
    valign_tok,
    "</w:tcPr>",
    "<w:p><w:pPr>",
    jc_tok,
    "</w:pPr>",
    "<w:r>",
    drawing,
    "</w:r>",
    "</w:p>",
    "</w:tc></w:tr></w:tbl>"
  )
}

# Inches -> EMU (English Metric Units). 1 inch = 914400 EMU.
.docx_emu <- function(inches) as.integer(round(inches * 914400))

# ---------------------------------------------------------------------
# Document assembly
# ---------------------------------------------------------------------

# Build the full set of OOXML files for this grid. Returns a named
# character vector (names = relative zip paths, values = file
# contents as UTF-8 strings). Pure — no I/O.
.docx_zip_entries <- function(grid) {
  meta <- grid@metadata
  preset <- .docx_resolve_preset(meta$preset)
  cs <- meta$chrome_style %||% chrome_style()
  has_ph <- .page_band_is_populated(meta$pagehead_ast)
  has_pf_band <- .page_band_is_populated(meta$pagefoot_ast)

  # Footnote placement (RTF parity): `repeat_footnotes` (the
  # `paginate(repeat_content)` "footnotes" member, default TRUE) puts
  # the footnote block into the repeating `footer1.xml` so Word renders
  # it at the foot of EVERY page; FALSE trails it in the body (final
  # page only). The page footer therefore exists whenever a `pagefoot`
  # band is set OR footnotes ride the footer.
  rep_footnotes <- meta$repeat_footnotes %||% TRUE
  has_footnotes <- length(meta$footnotes_ast %||% list()) > 0L
  footer_footnotes <- has_footnotes && isTRUE(rep_footnotes)
  has_footer <- has_pf_band || footer_footnotes

  rid_map <- .docx_rid_map(has_ph, has_footer, meta$rid_start %||% 6L)

  # Build the footnote section once. It trails in the body when NOT
  # repeating (final page only) and rides `footer1.xml` when repeating.
  foot_section <- if (has_footnotes) {
    .docx_footnote_section(grid, preset, cs)
  } else {
    ""
  }
  body_footnotes <- if (footer_footnotes) {
    ""
  } else {
    foot_section
  }
  footer_foot_block <- if (footer_footnotes) {
    foot_section
  } else {
    ""
  }

  images <- .grid_images(grid)
  names(images) <- sprintf("word/media/%s", names(images))
  entries <- list(
    "[Content_Types].xml" = .docx_content_types(
      has_ph,
      has_footer
    ),
    "_rels/.rels" = .docx_root_rels(),
    "docProps/app.xml" = .docx_app_xml(),
    "docProps/core.xml" = .docx_core_xml(meta),
    "word/_rels/document.xml.rels" = .docx_doc_rels(rid_map),
    "word/document.xml" = .docx_document_xml(
      grid,
      preset,
      rid_map,
      body_footnotes = body_footnotes
    ),
    "word/fontTable.xml" = .docx_font_table(preset),
    "word/settings.xml" = .docx_settings_xml(),
    "word/styles.xml" = .docx_styles_xml(preset),
    "word/theme/theme1.xml" = .docx_theme_xml(preset),
    "word/webSettings.xml" = .docx_web_settings_xml()
  )
  if (has_ph) {
    entries[["word/header1.xml"]] <- .docx_header_xml(
      meta$pagehead_ast,
      preset,
      cs = cs
    )
  }
  if (has_footer) {
    entries[["word/footer1.xml"]] <- .docx_footer_xml(
      meta$pagefoot_ast,
      preset,
      footnote_block = footer_foot_block,
      cs = cs
    )
  }
  c(entries, images)
}

# Resolve the active preset, falling back to factory defaults when
# the grid carries no preset attachment (matches every other
# backend's pattern).
.docx_resolve_preset <- function(preset) {
  if (is.null(preset) || !is_preset_spec(preset)) preset_spec() else preset
}

# Compute the per-document rId registry. Word on macOS schema-
# validates relationship IDs against the conventional `rId<N>`
# (1-indexed integers) pattern; semantic IDs like `rIdH` /
# `rIdLink1` parse-fail. Numeric rIds are assigned in a fixed
# order:
#
#   rId1 styles | rId2 settings | rId3 theme | rId4 fontTable | rId5 webSettings
#   rId6  header   (only when pagehead populated)
#   rId7  footer   (only when pagefoot populated; rId6 if header absent)
# Links and images are numbered after these by `.docx_resolve_refs()`.
#
# Returns a list:
#   $styles / $settings / $theme / $fontTable / $webSettings  one rId each
#   $header / $footer    one rId each (NULL when absent)
.docx_rid_map <- function(
  has_pagehead,
  has_pagefoot,
  start = 6L
) {
  m <- list(
    styles = "rId1",
    settings = "rId2",
    theme = "rId3",
    fontTable = "rId4",
    webSettings = "rId5",
    header = NULL,
    footer = NULL
  )
  next_id <- start
  if (has_pagehead) {
    m$header <- sprintf("rId%d", next_id)
    next_id <- next_id + 1L
  }
  if (has_pagefoot) {
    m$footer <- sprintf("rId%d", next_id)
  }
  m
}

# Compose `word/document.xml`. Body is: title block (page-1
# centred + bold) -> table (one `<w:tbl>` containing header bands +
# column labels + all body rows from grid@pages, with `<w:tblHeader/>`
# on header rows so Word naturally repeats them on page-break) ->
# footnote block -> trailing `<w:sectPr>` carrying page geometry.
# Inline AST runs through `.render_docx_inline()` everywhere user
# content appears (titles, footnotes, col labels, body cells).
# Commits 4-5 wire page chrome refs and per-cell styling.
.docx_document_xml <- function(
  grid,
  preset,
  rid_map,
  body_footnotes = ""
) {
  meta <- grid@metadata
  cs <- meta$chrome_style %||% chrome_style()
  blank_p <- "<w:p/>"
  pad_title_top <- .chrome_blank_count(
    cs,
    "title",
    "above",
    .meta_gap(meta, "above_title", 1L)
  )
  pad_title_bottom <- .chrome_blank_count(
    cs,
    "title",
    "below",
    .meta_gap(meta, "title_to_body", 1L)
  )

  # Title placement (RTF parity): `repeat_titles` (the
  # `paginate(repeat_content)` "titles" member, default TRUE) renders
  # titles as merged `<w:tblHeader/>` rows at the top of the table, so
  # Word repeats them at every page break; FALSE renders them as
  # paragraphs above the table (page 1 only). Either way the toprule
  # still rides the column-header block, below the titles.
  rep_titles <- meta$repeat_titles %||% TRUE
  titles_ast <- meta$titles_ast %||% list()
  title_in_table <- length(titles_ast) > 0L &&
    isTRUE(rep_titles) &&
    .grid_has_columns(grid)

  titles_block <- character()
  if (length(titles_ast) > 0L && !title_in_table) {
    titles_block <- c(
      rep(blank_p, pad_title_top),
      .docx_title_block(
        titles_ast,
        preset = preset,
        cs = cs
      ),
      rep(blank_p, pad_title_bottom)
    )
  }
  # One `<w:tbl>` per horizontal panel (one per subgroup when a subgroup or
  # per-page BigN is active, so each banner can lead ABOVE its column-header
  # band, matching RTF / PDF). Panels are separated by a next-page section
  # break -- a paragraph carrying the section's `<w:sectPr>` -- placed AFTER
  # every panel but the last, which is closed by the body-level sectPr. When
  # `repeat_titles` is set the title block rides each panel's table as
  # `<w:tblHeader/>` rows; otherwise it renders once as `titles_block` above
  # panel 1. An empty (zero-row) grid is just a single short panel whose
  # body is one centred message row: it renders through this same path with
  # the identical `shared_sect`, no special empty-panel section handling. A
  # zero-page grid (no panels) falls through to `.render_docx_table`'s
  # bare-paragraph branch.
  panel_groups <- .docx_panel_groups(grid)
  n_panels <- length(panel_groups)
  shared_sect <- .docx_section_pr(
    preset,
    rid_map,
    head_rows = .page_band_nrow(grid@metadata$pagehead_ast),
    foot_rows = .page_band_nrow(grid@metadata$pagefoot_ast)
  )
  panel_xml <- character(n_panels)
  panel_sect <- character(n_panels)
  for (gi in seq_len(n_panels)) {
    panel_pages <- panel_groups[[gi]]
    panel_grid <- S7::set_props(grid, pages = panel_pages)
    panel_xml[[gi]] <- .render_docx_table(
      panel_grid,
      preset,
      cs = cs,
      title_ast = if (title_in_table) titles_ast else list(),
      pad_title_top = pad_title_top,
      pad_title_bottom = pad_title_bottom
    )
    panel_sect[[gi]] <- shared_sect
  }

  if (n_panels == 0L) {
    # Zero-page degenerate (hand-built grid / every column hidden): the
    # bare-paragraph empty path in `.render_docx_table`.
    table_block <- .render_docx_table(
      grid,
      preset,
      cs = cs,
      title_ast = if (title_in_table) titles_ast else list(),
      pad_title_top = pad_title_top,
      pad_title_bottom = pad_title_bottom
    )
    body <- paste0(
      paste(titles_block, collapse = ""),
      table_block,
      body_footnotes,
      shared_sect
    )
  } else {
    pieces <- character()
    for (gi in seq_len(n_panels)) {
      pieces <- c(pieces, panel_xml[[gi]])
      if (gi < n_panels) {
        pieces <- c(
          pieces,
          # 1pt high, so that a full page is not followed by an empty one.
          sub("</w:pPr>", paste0(panel_sect[[gi]], "</w:pPr>"), .docx_thin)
        )
      }
    }
    body <- paste0(
      paste(titles_block, collapse = ""),
      paste(pieces, collapse = ""),
      # Without a line after the last table, Word adds one as high as a row.
      if (nzchar(paste(body_footnotes, collapse = ""))) {
        body_footnotes
      } else {
        .docx_thin
      },
      panel_sect[[n_panels]]
    )
  }
  paste0(
    .docx_xml_prologue,
    "<w:document ",
    .docx_ns_decls,
    "><w:body>",
    body,
    "</w:body></w:document>"
  )
}

# Render the title block: one paragraph per title, each tagged
# with the `TabularTitle` named style (centred + bold; defined in
# styles.xml). Inline AST flows through `.render_docx_inline()`.
# The style supplies bold so we don't need a `default_rpr`; nested
# bold/italic/sup runs still compound via inline `<w:rPr>` tokens.
.docx_title_block <- function(
  titles_ast,
  preset = NULL,
  cs = NULL
) {
  .docx_chrome_block(
    titles_ast,
    preset = preset,
    cs = cs,
    surface = "title",
    pstyle = "TabularTitle"
  )
}

# Run properties of a title or footnote line. The named paragraph style
# may be bold, so `bold = FALSE` has to be written out.
.docx_line_rpr <- function(node, preset) {
  paste0(
    if (is_style_node(node) && isFALSE(node@bold)) "<w:b w:val=\"0\"/>",
    .docx_rPr_from_style(node, preset = preset)
  )
}

# Shared title/footnote chrome renderer: one paragraph per AST line,
# each tagged with the `pstyle` named style (defined in styles.xml);
# the per-line halign cascade from the `surface` node overrides the
# style default when set. Inline AST flows through
# `.render_docx_inline()` with the surface's `<w:rPr>` as the run
# default.
.docx_chrome_block <- function(
  ast,
  preset = NULL,
  cs = NULL,
  surface,
  pstyle,
  edges = NULL
) {
  n <- length(ast)
  if (n == 0L) {
    return(character())
  }
  vapply(
    seq_len(n),
    function(i) {
      surface_node <- .chrome_line_node(cs, surface, i)
      surface_rpr <- .docx_line_rpr(surface_node, preset)
      runs <- .render_docx_inline(
        ast[[i]],
        default_rpr = surface_rpr
      )
      halign <- .surface_halign(surface_node)
      jc_override <- if (length(halign) == 1L && !is.na(halign)) {
        .docx_align_token(halign)
      } else {
        ""
      }
      paste0(
        sprintf("<w:p><w:pPr><w:pStyle w:val=\"%s\"/>", pstyle),
        if (surface == "title" || isTRUE(cs$own_cells)) {
          own <- .chrome_line_borders(cs, surface, i, n)
          .docx_par_edges(1L, 1L, own)
        } else {
          .docx_par_edges(i, n, edges)
        },
        .docx_shd_from_style(surface_node),
        .docx_par_padding(surface_node),
        jc_override,
        "</w:pPr>",
        runs,
        "</w:p>"
      )
    },
    character(1L)
  )
}

# The padding of a title or note that is a paragraph: space around it.
.docx_par_padding <- function(node) {
  p <- .node_padding(node)
  tag <- function(name, sides) {
    has <- !is.na(p[sides])
    if (any(has)) {
      at <- sprintf(" w:%s=\"%d\"", names(sides), as.integer(p[sides] * 20))
      paste0("<w:", name, paste(at[has], collapse = ""), "/>")
    }
  }
  paste0(
    tag("spacing", c(before = "top", after = "bottom")),
    tag("ind", c(left = "left", right = "right"))
  )
}

# Borders of line `i` of `n` in a block of paragraphs: the top one on the
# first line, the bottom one on the last.
.docx_par_edges <- function(i, n, edges) {
  edge <- function(side) {
    brd <- edges[[side]]
    if (is.null(brd) || identical(brd$style, "none")) {
      return("")
    }
    sprintf("<w:%s w:space=\"1\" %s/>", side, .docx_border_attrs(brd))
  }
  out <- paste0(
    if (i == 1L) edge("top") else "",
    if (i == n) edge("bottom") else ""
  )
  if (nzchar(out)) paste0("<w:pBdr>", out, "</w:pBdr>") else ""
}

# Render the title block as merged full-width table rows for the
# repeating-titles path. Each title is one `<w:tr>` carrying
# `<w:tblHeader/>` (so Word repeats it at every page break) and a
# single `<w:gridSpan>` cell spanning all visible columns, centred +
# bold via the `TabularTitle` paragraph style. `pad_top` / `pad_bottom`
# blank `<w:tblHeader/>` rows reproduce the title block's vertical
# spacing inside the table. Mirrors RTF's `.rtf_title_header_rows` +
# `.rtf_blank_trhdr_rows`. Returns "" when there are no titles.
.docx_title_header_rows <- function(
  titles_ast,
  total_twips,
  n_cols,
  pad_top = 0L,
  pad_bottom = 0L,
  preset = NULL,
  cs = NULL
) {
  n <- length(titles_ast)
  if (n == 0L) {
    return("")
  }
  blank_row <- .docx_full_width_row(total_twips, n_cols, "<w:p/>")
  title_rows <- vapply(
    seq_len(n),
    function(i) {
      surface_node <- .chrome_line_node(cs, "title", i)
      title_rpr <- .docx_line_rpr(surface_node, preset)
      # Reuse the TabularTitle paragraph style (centred + bold) so the
      # repeating title rows render identically to the paragraph path
      # (`.docx_title_block`); the per-line halign cascade overrides it.
      runs <- .render_docx_inline(
        titles_ast[[i]],
        default_rpr = title_rpr
      )
      halign <- .surface_halign(surface_node)
      jc_override <- if (length(halign) == 1L && !is.na(halign)) {
        .docx_align_token(halign)
      } else {
        ""
      }
      para <- paste0(
        "<w:p><w:pPr><w:pStyle w:val=\"TabularTitle\"/>",
        .docx_spacing(.text_tail(surface_node)),
        jc_override,
        "</w:pPr>",
        runs,
        "</w:p>"
      )
      # Title border (block edges) + background from the title surface
      # node. No region channel for the title, so the surface node is the
      # only path; no double-emission.
      tc_extra <- if (isTRUE(cs$own_cells)) {
        .docx_chrome_row_tc_extra(surface_node, 1L, 1L)
      } else {
        .docx_chrome_row_tc_extra(surface_node, i, n)
      }
      .docx_full_width_row(total_twips, n_cols, para, tc_extra = tc_extra)
    },
    character(1L)
  )
  paste0(
    paste(rep(blank_row, pad_top), collapse = ""),
    paste(title_rows, collapse = ""),
    paste(rep(blank_row, pad_bottom), collapse = "")
  )
}

# One full-width `<w:tr>` carrying `<w:tblHeader/>` and a single
# `<w:gridSpan>` cell spanning every visible column. Used for the
# repeating title rows and their blank spacing rows. `tc_extra` injects
# additional `<w:tcPr>` children (borders + shading) AFTER `gridSpan`
# in canonical CT_TcPr order; default "" keeps blank spacing rows bare.
.docx_full_width_row <- function(
  total_twips,
  n_cols,
  content,
  tc_extra = "",
  header = TRUE
) {
  span <- if (n_cols > 1L) {
    sprintf("<w:gridSpan w:val=\"%d\"/>", n_cols)
  } else {
    ""
  }
  paste0(
    "<w:tr>",
    if (header) "<w:trPr><w:tblHeader/></w:trPr>",
    "<w:tc><w:tcPr>",
    sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", total_twips),
    span,
    tc_extra,
    "</w:tcPr>",
    content,
    "</w:tc></w:tr>"
  )
}

# Build the `<w:tcBorders>` + `<w:shd>` `<w:tcPr>` children (canonical
# order) for a merged full-width chrome row (e.g. a title row) from its
# surface `style_node`. Block-edge semantics: `top` rides the first row
# (i == 1), `bottom` the last (i == n); `left` / `right` ride every row.
# `skip` names sides already drawn by a region channel. Returns "" when
# the node carries no border or background (byte-identical default).
.docx_chrome_row_tc_extra <- function(node, i, n, skip = character()) {
  if (!is_style_node(node)) {
    return("")
  }
  want <- function(side) {
    !(side %in% skip) &&
      (side != "top" || i == 1L) &&
      (side != "bottom" || i == n)
  }
  edge <- function(side) {
    if (!want(side)) {
      return("")
    }
    brd <- .effective_border(side, node)
    if (is.null(brd) || identical(brd$style, "none")) {
      return("")
    }
    sprintf("<w:%s w:space=\"0\" %s/>", side, .docx_border_attrs(brd))
  }
  borders <- .docx_tcborders(
    edge("top"),
    edge("left"),
    edge("bottom"),
    edge("right")
  )
  paste0(borders, .docx_shd_from_style(node), .docx_tcMar_from_style(node))
}

# Render the footnote block: one paragraph per footnote, each
# tagged with the `TabularFoot` named style (left-aligned; defined
# in styles.xml). Per-line horizontal alignment from the cascade
# (chrome_style$surfaces$footer@halign) overrides the style default
# when set. Inline AST flows through `.render_docx_inline()` so
# bold / italic / sup / link markup all surface in the .docx.
.docx_footnote_block <- function(
  footnotes_ast,
  preset = NULL,
  cs = NULL,
  edges = list(
    top = .chrome_border_at(cs, "footer_top"),
    bottom = .chrome_border_at(cs, "footer_bottom")
  )
) {
  .docx_chrome_block(
    footnotes_ast,
    preset = preset,
    cs = cs,
    surface = "footer",
    pstyle = "TabularFoot",
    edges = edges
  )
}

# The notes of a table made from finished cells, one row each.
.docx_note_rows <- function(footnotes_ast, width, preset, cs) {
  rows <- vapply(
    seq_along(footnotes_ast),
    function(i) {
      node <- .chrome_line_node(cs, "footer", i)
      bare <- cs
      # The row draws the borders and the fill, so its paragraph does not.
      line <- S7::set_props(
        .without_box(node),
        padding_bottom = .text_tail(node) / 20
      )
      bare$lines <- list(
        footer = list(style_layer(
          location = .new_location("footnotes"),
          style = line
        ))
      )
      .docx_full_width_row(
        width,
        1L,
        .docx_footnote_block(footnotes_ast[i], preset, bare),
        .docx_chrome_row_tc_extra(node, 1L, 1L),
        header = FALSE
      )
    },
    character(1L)
  )
  .docx_note_table(rows, width)
}

# Build the footnote-section opening rule (`footnoterule`) as a
# table-width single-cell `<w:tbl>` carrying a top border, placed just
# above the footnote paragraphs. OFF by default (the body `bottomrule`
# is the mutually-exclusive default closer). A paragraph border
# (`<w:pBdr>`) would span the full page text column (margin to margin);
# a 1-cell table sized to the table grid keeps the rule at TABLE width,
# matching the LaTeX foot-template rule and the RTF merged-row rule.
# NULL / "none" triple, or a non-positive width -> no rule.
.docx_foot_rule_table <- function(triple, total_twips) {
  if (
    is.null(triple) ||
      identical(triple$style, "none") ||
      total_twips <= 0L
  ) {
    return(character())
  }
  rule <- sprintf(
    "<w:tcBorders><w:top w:space=\"0\" %s/></w:tcBorders>",
    .docx_border_attrs(triple)
  )
  # 2pt keep the rule off the letters, as in a PDF.
  air <- sub("w:line=\"20\"", "w:line=\"40\"", .docx_thin, fixed = TRUE)
  .docx_note_table(
    .docx_full_width_row(total_twips, 1L, air, rule, header = FALSE),
    total_twips
  )
}

# Full-width rows as a table of their own, placed as the main one is.
.docx_note_table <- function(rows, total_twips) {
  paste0(
    "<w:tbl>",
    .docx_tbl_pr(total_twips),
    .docx_tbl_grid(total_twips),
    paste(rows, collapse = ""),
    "</w:tbl>"
  )
}

# Build the footnote section as one XML string: an optional
# table-width rule above and below (chrome `footer_top` and
# `footer_bottom`, opt-in) the footnote paragraphs. "" when no footnotes. The SAME section lands in
# the body (`trailing_footnotes`) or in `footer1.xml`
# (`footer_footnotes`), so both placements render identically. Mirrors
# RTF's `.render_rtf_footnote_block`.
#
.docx_footnote_section <- function(grid, preset, cs) {
  meta <- grid@metadata
  footnotes <- meta$footnotes_ast %||% list()
  if (length(footnotes) == 0L) {
    return("")
  }
  edges <- list(
    top = .chrome_border_at(cs, "footer_top"),
    bottom = .chrome_border_at(cs, "footer_bottom")
  )
  pages <- grid@pages
  width <- if (length(pages) > 0L) {
    sum(.docx_col_widths_twips(
      pages[[1L]]$col_names,
      meta$cols %||% list(),
      preset
    ))
  } else {
    0L
  }
  # Beside a table the lines are as wide as the table, so they are tables
  # of their own. Without one they belong to the paragraphs.
  paras <- .docx_footnote_block(
    footnotes,
    preset = preset,
    cs = cs,
    edges = if (width > 0L) list() else edges
  )
  # Word joins two tables that touch, and wants a paragraph after the last
  # one: a line of 1pt keeps a table apart from what follows.
  if (isTRUE(cs$own_cells) && width > 0L) {
    # Finished notes are rows: their borders and fills are their own.
    paras <- c(
      .docx_thin,
      .docx_note_rows(footnotes, width, preset, cs),
      .docx_thin
    )
  }
  rule_tbl <- .docx_foot_rule_table(edges$top, width)
  end_tbl <- .docx_foot_rule_table(edges$bottom, width)
  if (length(end_tbl) > 0L) {
    end_tbl <- c(end_tbl, .docx_thin)
  }
  # Blank line(s) above the footnote block: the footer surface's
  # `blank_above` (`style(part = "footnote", blank_above = N)`) wins,
  # else the `body_to_footnote` spacing gap.
  blank_above <- .chrome_blank_count(
    cs,
    "footer",
    "above",
    .meta_gap(meta, "body_to_footnote", 0L)
  )
  paste0(
    paste(rep("<w:p/>", blank_above), collapse = ""),
    paste(rule_tbl, collapse = ""),
    paste(paras, collapse = ""),
    paste(end_tbl, collapse = "")
  )
}

# ---------------------------------------------------------------------
# Table emission
# ---------------------------------------------------------------------

# Horizontal panels for this grid: one per subgroup when a subgroup (or
# per-page BigN) is active, else a single panel. `.docx_document_xml`
# renders one `<w:tbl>` per panel.
.docx_panel_groups <- function(grid) {
  sg_active <- any(vapply(
    grid@pages,
    function(p) !is.null(p$subgroup_index),
    logical(1L)
  ))
  .group_pages_into_panels(
    grid@pages,
    by_subgroup = isTRUE(grid@metadata$subgroup_big_n_active) || sg_active
  )
}

# Page grouping uses the shared `.group_pages_into_panels()`
# (R/as_grid.R). DOCX passes `by_subgroup = FALSE` normally (subgroups
# stay inline in one table per panel) and `TRUE` under per-page BigN
# (each subgroup gets its own `<w:tbl>` so its `(N=x)` header leads the
# table and Word repeats it on every page).

# Compose one `<w:tbl>` for the pages in `grid` (one horizontal panel
# after grouping). Renders: multi-level header bands -> column-labels
# row -> body rows concatenated across this panel's `grid@pages`
# entries. Header rows carry `<w:tblHeader/>` so Word repeats them
# after every page break it computes on its own. Caller emits one
# table per panel and inserts the inter-panel page break.
#
# Width consumption: every visible col_spec@width (numeric inches,
# engine-resolved) -> twips via `.tabular_unit_twips[["in"]] = 1440`.
# Fallback for any column lacking a resolved width: equal share of
# the printable area (so the document still renders rather than
# emitting `<w:gridCol w:w="0">`).
#
# Empty grid (zero pages): emit a left-aligned "(no rows)" paragraph
# instead of an empty table. Matches the RTF backend's `\plain\qc`
# behaviour and avoids Word's empty-table-row glitch.
.render_docx_table <- function(
  grid,
  preset,
  cs = NULL,
  title_ast = list(),
  pad_title_top = 0L,
  pad_title_bottom = 0L
) {
  meta <- grid@metadata
  pages <- grid@pages
  if (
    length(pages) == 0L ||
      (isTRUE(pages[[1L]]$is_empty_page) &&
        length(pages[[1L]]$col_names) == 0L)
  ) {
    # No column structure (a hand-built zero-page grid, or every column
    # hidden): the empty message stands alone as a centred paragraph.
    msg_runs <- if (is.null(meta$empty_text_ast)) {
      sprintf(
        "<w:r><w:t xml:space=\"preserve\">%s</w:t></w:r>",
        .tabular_empty_text_default
      )
    } else {
      .render_docx_inline(meta$empty_text_ast)
    }
    jc <- .docx_align_token("center")
    return(paste0("<w:p><w:pPr>", jc, "</w:pPr>", msg_runs, "</w:p>"))
  }
  col_names_vis <- pages[[1L]]$col_names
  cols <- meta$cols %||% list()
  widths <- .docx_col_widths_twips(col_names_vis, cols, preset)
  # Frame outer LEFT / RIGHT edges, applied structurally to the first /
  # last cell of every table-proper row (not in `<w:tblBorders>`: the
  # title rows live inside this same `<w:tbl>` and must stay outside the
  # box). The manifest is the SSOT; NULL when the frame is off.
  body_borders <- meta$body_borders %||% list()

  # Repeating titles: merged `<w:tblHeader/>` rows at the top of the
  # table (RTF's `\trhdr` title rows), so Word repeats the title block
  # at every page break. Empty when `repeat_titles` is FALSE (titles
  # then render as paragraphs above the table in `.docx_document_xml`).
  title_rows <- .docx_title_header_rows(
    title_ast,
    sum(widths),
    length(widths),
    pad_title_top,
    pad_title_bottom,
    preset = preset,
    cs = cs
  )

  # Structural rules from the SSOT chrome regions (RTF parity): the
  # toprule (`header_top`) rides the first row of the column-header
  # block; the midrule (`header_bottom`) closes the column-label band.
  # Both default solid and are suppressed only on an explicit "none".
  # The outer-frame `outer_top` triple wins over the chrome `header_top`
  # rule, so `style(part = "table")` thickens the column-header band's
  # top (the table top) rather than a body row.
  outer_top_triple <- if (is.list(body_borders)) {
    body_borders[["outer_top"]]
  } else {
    NULL
  }
  top_el <- if (!is.null(outer_top_triple)) {
    .docx_border_seg_from_triple(outer_top_triple, "top")
  } else {
    .docx_chrome_border_seg(cs, "header_top", "top")
  }
  mid_el <- .docx_chrome_border_seg(cs, "header_bottom", "bottom")

  # Resolve the header source once via the shared per-page resolver:
  # under per-page BigN it returns this segment's SUFFIXED bands + leaf
  # labels (each `<w:tbl>` is one subgroup), otherwise the global base
  # header. `.page_header_for_render` returns the global metadata when
  # big_n is off, so the non-big_n path is byte-identical.
  big_n_active <- isTRUE(meta$subgroup_big_n_active)
  first_page <- pages[[1L]]
  # A subgroup is active for this table when its lead page carries a
  # banner AST. Such tables lead with the banner above the header band
  # (RTF / PDF parity) even without per-page BigN; only the `(N=x)`
  # header suffix is BigN-specific.
  subgroup_active <- !is.null(first_page$subgroup_line_ast)
  hdr <- .page_header_for_render(meta, first_page)
  has_bands <- is.data.frame(hdr$headers) && nrow(hdr$headers) > 0L

  # Per-page BigN: lead the table with the SUFFIXED header in canonical
  # order (banner, then spanner bands, then column labels). Because the
  # block leads the table, Word repeats it on every continuation page,
  # so the `(N=x)` header and its banner reprint on every page, matching
  # RTF / PDF. The next-page section break between segments owns the
  # page break, so the lead banner must not also force one, and the body
  # drops the banner (`emit_banner = FALSE`) to avoid duplicating it.
  banner_lead <- if (big_n_active || subgroup_active) {
    banner <- .render_docx_subgroup_banner_row(
      first_page$subgroup_line_ast,
      n_cols = length(col_names_vis),
      widths_twips = widths,
      page_break_before = FALSE,
      preset = preset,
      cs = .subgroup_cs(cs, first_page),
      body_borders = body_borders
    )
    # Blank rows above and below the banner (anatomy). `.docx_full_width_row`
    # carries `<w:tblHeader/>`, so they repeat per page with the banner. The
    # counts come from the `subgroup` spacing gaps (default 1/1, so output is
    # unchanged; a `spacing` knob now tunes the banner gap).
    blank <- .docx_full_width_row(
      sum(widths),
      length(col_names_vis),
      "<w:p/>"
    )
    c(
      rep(blank, .meta_gap(meta, "subgroup_above", 1L)),
      banner,
      rep(blank, .meta_gap(meta, "subgroup_to_body", 1L))
    )
  } else {
    character()
  }
  band_rows <- .render_docx_header_bands(
    hdr$headers,
    col_names_vis,
    widths,
    cs = cs,
    top_border = top_el,
    body_borders = body_borders,
    preset = preset
  )
  label_row <- if (!isTRUE(cs$no_header)) {
    .render_docx_col_labels_row(
      hdr$col_labels_ast,
      col_names_vis,
      cols,
      widths,
      preset = preset,
      cs = cs,
      top_border = if (has_bands) "" else top_el,
      bottom_border = mid_el,
      body_borders = body_borders
    )
  }
  body_rows <- .render_docx_body_rows(
    pages,
    col_names_vis,
    cols,
    widths,
    preset = preset,
    cs = cs,
    body_borders = body_borders,
    emit_banner = !(big_n_active || subgroup_active)
  )

  # A zero-row (empty-state) page fills the body slot with ONE full-span,
  # horizontally centred message row carrying the data-region closing rule, so
  # the empty page is just a normal short table -- chrome, message, then the
  # trailing footnote (the document-level footnote block), with blank space
  # below.
  empty_row <- if (isTRUE(first_page$is_empty_page)) {
    .docx_empty_message_row(
      meta,
      widths,
      length(col_names_vis),
      preset,
      body_borders
    )
  } else {
    character()
  }

  paste0(
    "<w:tbl>",
    .docx_tbl_pr(sum(widths), body_borders[["outer_bottom"]]),
    .docx_tbl_grid(widths),
    title_rows,
    paste(banner_lead, collapse = ""),
    paste(band_rows, collapse = ""),
    paste(label_row, collapse = ""),
    paste(body_rows, collapse = ""),
    paste(empty_row, collapse = ""),
    "</w:tbl>"
  )
}

# One full-span, horizontally centred empty-state message row occupying the
# body slot of an otherwise-normal `<w:tbl>` when the spec resolves to zero
# data rows. A single `<w:gridSpan>` cell spanning every visible column,
# `<w:cantSplit/>` (a body row, NOT a repeating `<w:tblHeader/>`), carrying the
# data-region closing rule (`outer_bottom`, defaulting solid) as its bottom
# border plus the frame's left / right edges -- so the empty page closes
# exactly like a populated short table. Natural row height (no
# `<w:trHeight w:hRule="exact">`), so the message + trailing footnote cannot
# spill onto a phantom page.
.docx_empty_message_row <- function(
  meta,
  widths_twips,
  n_cols,
  preset,
  body_borders
) {
  default_rpr <- .docx_rPr_from_style(NULL, preset, bold_default = FALSE)
  msg_runs <- if (is.null(meta$empty_text_ast)) {
    paste0(
      "<w:r>",
      default_rpr,
      sprintf(
        "<w:t xml:space=\"preserve\">%s</w:t></w:r>",
        .tabular_empty_text_default
      )
    )
  } else {
    .render_docx_inline(meta$empty_text_ast, default_rpr = default_rpr)
  }
  bottom_triple <- if (is.list(body_borders)) {
    body_borders[["outer_bottom"]]
  } else {
    NULL
  }
  # CT_TcBorders order: top, left, bottom, right. No top rule (the column-label
  # band's midrule above already closes the header); the closing rule rides the
  # bottom; the frame rides left / right.
  merged_edges <- .docx_tcborders(
    "",
    .docx_frame_edge("left", body_borders),
    .docx_border_seg_from_triple(bottom_triple, "bottom", "solid"),
    .docx_frame_edge("right", body_borders)
  )
  paste0(
    "<w:tr><w:trPr><w:cantSplit/></w:trPr>",
    "<w:tc><w:tcPr>",
    sprintf(
      "<w:tcW w:w=\"%d\" w:type=\"dxa\"/>",
      sum(as.integer(widths_twips))
    ),
    sprintf("<w:gridSpan w:val=\"%d\"/>", n_cols),
    merged_edges,
    "</w:tcPr>",
    "<w:p><w:pPr><w:jc w:val=\"center\"/></w:pPr>",
    msg_runs,
    "</w:p>",
    "</w:tc></w:tr>"
  )
}

# Resolve every visible column to a positive integer twips width.
# Engine pre-resolves `col_spec@width` to numeric inches; we
# convert to twips here. Fallback (column without a resolved
# col_spec or width): equal share of printable area, floored at
# 720 twips (0.5 in) so the column doesn't collapse to a sliver.
#
# **Boundary-snapping for cross-backend parity.** Each column's
# final twip width is the diff of cumulative-then-rounded boundary
# positions, NOT a per-column round. This matches RTF's
# `.rtf_cellx_positions()` exactly, so the same engine inches
# produce byte-for-byte equal widths across RTF (\cellx) and DOCX
# (<w:gridCol>). Per-column rounding would diverge by +/- 1 twip on
# any column whose cumulative boundary crosses a 0.5-twip mark.
.docx_col_widths_twips <- function(col_names_vis, cols, preset) {
  paper <- .docx_paper_twips(preset@paper_size, preset@orientation)
  margins <- .docx_margins_twips(preset@margins)
  printable <- paper$width - margins$left - margins$right
  n <- length(col_names_vis)
  if (n == 0L) {
    return(integer(0L))
  }
  widths <- vapply(
    col_names_vis,
    function(nm) {
      cs <- cols[[nm]]
      if (!is_col_spec(cs)) {
        return(NA_real_)
      }
      w <- cs@width
      if (is.numeric(w) && length(w) == 1L && !is.na(w)) {
        return(w * .tabular_unit_twips[["in"]])
      }
      NA_real_
    },
    numeric(1L)
  )
  declared <- !is.na(widths)
  remaining <- printable - sum(widths[declared])
  share <- if (any(!declared)) {
    max(remaining %/% sum(!declared), 720L)
  } else {
    0L
  }
  widths[!declared] <- share
  # Boundary-snap to match RTF: cumsum -> round -> diff yields each
  # column's twip width as the difference of integer boundary
  # positions, so cumulative drift never exceeds 0.5 twips.
  positions <- as.integer(round(cumsum(widths)))
  as.integer(diff(c(0L, positions)))
}

# Compose the `<w:tblPr>` block: fixed-width layout (so engine
# widths are honoured verbatim, not auto-resized by Word) + table
# total width in twips + centred on the page (`<w:jc w:val="center"/>`,
# the OOXML twin of RTF's `\trqc`). Rules live on individual cells
# (per-cell rule_above / rule_below + the chrome toprule / midrule /
# bottomrule). Only the bottom rule, `bottom`, is on the table as well:
# Word then draws it wherever the table ends a page, so each page of a
# long table closes, not only the last one.
.docx_tbl_pr <- function(total_twips, bottom = NULL) {
  rule <- .docx_border_seg_from_triple(bottom, "bottom", "none")
  paste0(
    "<w:tblPr>",
    sprintf("<w:tblW w:w=\"%d\" w:type=\"dxa\"/>", total_twips),
    "<w:jc w:val=\"center\"/>",
    if (nzchar(rule)) paste0("<w:tblBorders>", rule, "</w:tblBorders>"),
    "<w:tblLayout w:type=\"fixed\"/>",
    "</w:tblPr>"
  )
}

# Compose the `<w:tblGrid>` block carrying one `<w:gridCol>` per
# visible column. Widths are twips integers (engine-resolved).
.docx_tbl_grid <- function(widths_twips) {
  cols <- vapply(
    widths_twips,
    function(w) sprintf("<w:gridCol w:w=\"%d\"/>", w),
    character(1L)
  )
  paste0("<w:tblGrid>", paste(cols, collapse = ""), "</w:tblGrid>")
}

# Render multi-level header bands. For each band depth we walk
# visible columns left-to-right, group contiguous runs sharing the
# same band label (or no band), and emit one `<w:tc>` per run with
# `<w:gridSpan w:val="N"/>` for runs wider than one column. Returns
# a character vector of `<w:tr>` strings (one per depth).
.render_docx_header_bands <- function(
  headers,
  col_names_vis,
  widths_twips,
  cs = NULL,
  top_border = "",
  body_borders = NULL,
  preset = NULL
) {
  if (!is.data.frame(headers) || nrow(headers) == 0L) {
    return(character())
  }
  depths <- sort(unique(headers$depth))
  out <- character()
  # Band underline = the SSOT `spanrule` (chrome region `header_between`,
  # muted by default), so band overrides + the "none" clear take effect
  # and DOCX matches the LaTeX / HTML muted band. NULL / "none" -> the
  # band cells stay borderless. Held as the bare `<w:bottom>` element so
  # it composes with the toprule top element in one `<w:tcBorders>`.
  span_triple <- .chrome_border_at(cs, "header_between")
  span_bottom <- if (
    is.null(span_triple) || identical(span_triple$style, "none")
  ) {
    ""
  } else {
    sprintf("<w:bottom w:space=\"0\" %s/>", .docx_border_attrs(span_triple))
  }
  for (d in depths) {
    # Toprule (chrome `header_top`) rides every cell of the topmost band
    # row across the full table width, including blank flanking cells.
    is_first_depth <- d == depths[[1L]]
    runs <- .header_runs(headers, match(d, depths), col_names_vis, cs)
    if (isTRUE(cs$own_cells)) {
      out <- c(
        out,
        .render_docx_col_labels_row(
          NULL,
          col_names_vis,
          list(),
          widths_twips,
          preset = preset,
          cs = cs,
          top_border = if (is_first_depth) top_border else "",
          bottom_border = span_bottom,
          body_borders = body_borders,
          labels = runs
        )
      )
      next
    }
    cells <- character(length(runs))
    cursor <- 1L
    for (i in seq_along(runs)) {
      run <- runs[[i]]
      span <- run$length
      end <- cursor + span - 1L
      cell_w <- sum(widths_twips[cursor:end])
      label <- run$value
      # Band cells carry the span-rule bottom border (cmidrule(lr) cell
      # semantics); blank flanking cells over unmapped columns omit it so
      # the rule does not extend across the full width. The toprule top
      # rides every cell of the first band row.
      top_part <- if (is_first_depth) top_border else ""
      bottom_part <- if (!is.na(label)) span_bottom else ""
      # Outer frame edges: left on the first run, right on the last run,
      # placed in canonical CT_TcBorders order (top, left, bottom, right).
      left_part <- if (i == 1L) .docx_frame_edge("left", body_borders) else ""
      right_part <- if (i == length(runs)) {
        .docx_frame_edge("right", body_borders)
      } else {
        ""
      }
      header_surface <- run$node
      tc_borders <- .docx_header_borders(
        header_surface,
        top_part,
        left_part,
        bottom_part,
        right_part
      )
      # Header surface drives the band background (so a coloured band
      # reads end-to-end, including the empty flanking cells) and the
      # header padding override. `<w:shd>` follows `<w:tcBorders>` and
      # precedes `<w:tcMar>` in CT_TcPr order. The preset supplies the
      # base left / right margins every grid cell shares (RTF parity:
      # \trgaph applies to every row); the header padding override wins
      # per side.
      band_shd <- .docx_shd_from_style(header_surface)
      band_rpr <- .docx_rPr_from_style(header_surface, bold_default = TRUE)
      tail <- if (is.na(label)) 0L else .text_tail(header_surface, preset)
      tc_mar <- .docx_tcMar_from_style(header_surface, preset, tail)
      tc_pr <- paste0(
        "<w:tcPr>",
        sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", cell_w),
        if (span > 1L) sprintf("<w:gridSpan w:val=\"%d\"/>", span) else "",
        tc_borders,
        band_shd,
        tc_mar,
        .docx_valign_token(.surface_valign(header_surface, "bottom")),
        "</w:tcPr>"
      )
      content <- if (is.na(label)) {
        "<w:p/>"
      } else {
        label_runs <- .docx_body_runs(
          label,
          paste0("<w:rPr>", band_rpr, "</w:rPr>")
        )
        paste0(
          "<w:p><w:pPr>",
          .docx_spacing(tail),
          .docx_align_token(.surface_halign(header_surface, "center")),
          "</w:pPr>",
          label_runs,
          "</w:p>"
        )
      }
      cells[[i]] <- paste0("<w:tc>", tc_pr, content, "</w:tc>")
      cursor <- end + 1L
    }
    out <- c(
      out,
      paste0(
        "<w:tr><w:trPr><w:tblHeader/></w:trPr>",
        paste(cells, collapse = ""),
        "</w:tr>"
      )
    )
  }
  out
}

# Render the column-labels row: one `<w:tc>` per visible column,
# alignment via the header cascade (col_spec@align / @valign >
# chrome_style$surfaces$header@halign / header_valign > Word default).
# Label flow from the inline AST through `.render_docx_inline()`.
# Default run formatting is bold (clinical header convention).
# Header row carries `<w:tblHeader/>` for Word's auto-repeat across
# pagination.
.render_docx_col_labels_row <- function(
  col_labels_ast,
  col_names_vis,
  cols,
  widths_twips,
  preset = NULL,
  cs = NULL,
  top_border = "",
  bottom_border = "",
  body_borders = NULL,
  labels = .label_runs(col_labels_ast, col_names_vis, cs)
) {
  end <- cumsum(vapply(labels, `[[`, 0L, "length"))
  cells <- vapply(
    seq_along(labels),
    function(j) {
      cell <- labels[[j]]
      nm <- cell$col
      surface_node <- cell$node
      # Column labels are bold unless their style turns bold off.
      hdr_rpr <- .docx_rPr_from_style(
        surface_node,
        preset = preset,
        bold_default = TRUE
      )
      ast <- cell$ast
      runs <- if (cell$down == 0L) {
        ""
      } else if (is_inline_ast(ast)) {
        .render_docx_inline(
          ast,
          default_rpr = hdr_rpr
        )
      } else {
        paste0(
          "<w:r><w:rPr>",
          hdr_rpr,
          "</w:rPr>",
          "<w:t xml:space=\"preserve\">",
          .docx_escape(nm),
          "</w:t></w:r>"
        )
      }
      col <- cols[[nm]]
      halign <- .header_label_align(
        cs,
        nm,
        col,
        "halign",
        NA_character_,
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
      side <- .turned_align(surface_node, halign, valign)
      jc <- .docx_align_token(side$halign)
      # textDirection stands right before vAlign in CT_TcPr.
      valign_tok <- paste0(
        .docx_turn(surface_node),
        .docx_valign_token(side$valign)
      )
      # Toprule rides the label row only when no band rows preceded it
      # (caller passes "" otherwise); the midrule (chrome `header_bottom`)
      # always closes the column-label band, full table width.
      # Outer frame edges: left on the first column, right on the last,
      # in canonical CT_TcBorders order (top, left, bottom, right).
      left_border <- if (j == 1L) {
        .docx_frame_edge("left", body_borders)
      } else {
        ""
      }
      right_border <- if (j == length(labels)) {
        .docx_frame_edge("right", body_borders)
      } else {
        ""
      }
      tc_borders <- .docx_header_borders(
        surface_node,
        top_border,
        left_border,
        bottom_border,
        right_border
      )
      # Header surface drives the column-label background (RTF / HTML
      # parity) and the header padding override; the preset supplies the
      # base left / right margins every grid cell shares (RTF parity:
      # \trgaph applies to every row). Canonical CT_TcPr order is
      # tcW -> tcBorders -> shd -> tcMar -> vAlign.
      col_shd <- .docx_shd_from_style(surface_node)
      tc_mar <- .docx_tcMar_from_style(surface_node, preset)
      tc_pr <- sprintf(
        "<w:tcPr><w:tcW w:w=\"%d\" w:type=\"dxa\"/>%s%s%s%s%s</w:tcPr>",
        sum(widths_twips[seq(end[[j]] - cell$length + 1L, end[[j]])]),
        .docx_span(cell$length, cell$down),
        tc_borders,
        col_shd,
        tc_mar,
        valign_tok
      )
      paste0(
        "<w:tc>",
        tc_pr,
        "<w:p><w:pPr>",
        .docx_spacing(.text_tail(surface_node, preset)),
        jc,
        "</w:pPr>",
        runs,
        "</w:p></w:tc>"
      )
    },
    character(1L)
  )
  paste0(
    "<w:tr><w:trPr>",
    .docx_row_height(
      .label_row_height(labels, preset)
    ),
    "<w:tblHeader/></w:trPr>",
    paste(cells, collapse = ""),
    "</w:tr>"
  )
}

# How many columns and rows a cell covers.
.docx_span <- function(span, down) {
  size <- c(
    if (span > 1L) sprintf("<w:gridSpan w:val=\"%d\"/>", span),
    if (down > 1L) "<w:vMerge w:val=\"restart\"/>",
    if (down == 0L) "<w:vMerge/>"
  )
  paste(size, collapse = "")
}

# Least height of a row, in points.
.docx_row_height <- function(height) {
  if (!is.na(height)) {
    sprintf(
      "<w:trHeight w:val=\"%d\" w:hRule=\"atLeast\"/>",
      as.integer(round(height * 20))
    )
  }
}

# Direction of a turned cell's text.
.docx_turn <- function(node) {
  if (.is_turned(node)) {
    sprintf(
      "<w:textDirection w:val=\"%s\"/>",
      if (node@rotate == 90) "btLr" else "tbRl"
    )
  }
}

.docx_indent_token <- function(depth, twips_per_level) {
  if (depth > 0L && twips_per_level > 0L) {
    sprintf("<w:ind w:left=\"%d\"/>", twips_per_level * depth)
  } else {
    ""
  }
}

# Render the body rows for every page in `grid@pages`. Returns a
# character vector of `<w:tr>` strings. Cell text is the post-
# engine_decimal flat string (`cells_text`). Per-cell alignment
# goes through the three-layer cascade:
#
#   style_node@halign / @valign  >  col_spec@align / @valign
#                                  >  cells_style[r,c]@halign / body_valign
#
# Per-cell style cascade (`cells_style[i, j]`) drives `<w:tcPr>`
# (background, borders, vAlign) and `<w:rPr>` (bold, italic, color,
# font, size).
.render_docx_body_rows <- function(
  pages,
  col_names_vis,
  cols,
  widths_twips,
  preset = NULL,
  cs = NULL,
  body_borders = NULL,
  emit_banner = TRUE
) {
  n_cols_vis <- length(col_names_vis)
  indent_twips_per_level <- .indent_native_twips_per_level(preset)
  out <- list()
  prev_subgroup_index <- NULL
  for (page in pages) {
    sg_index <- page$subgroup_index
    # `emit_banner` is FALSE under per-page BigN: each subgroup is its
    # own table whose leading `<w:tblHeader/>` block already carries the
    # banner above the header (rendered by `.render_docx_table`), so the
    # body must not repeat it. Otherwise (subgroups inline in one table)
    # the banner rides the body at each subgroup boundary.
    if (
      isTRUE(emit_banner) &&
        !is.null(sg_index) &&
        !identical(sg_index, prev_subgroup_index)
    ) {
      page_break_before <- !is.null(prev_subgroup_index)
      banner_row <- .render_docx_subgroup_banner_row(
        page$subgroup_line_ast,
        n_cols = n_cols_vis,
        widths_twips = widths_twips,
        page_break_before = page_break_before,
        preset = preset,
        cs = .subgroup_cs(cs, page),
        body_borders = body_borders
      )
      if (length(banner_row) > 0L) {
        out[[length(out) + 1L]] <- banner_row
      }
      prev_subgroup_index <- sg_index
    }
    ct <- page$cells_text
    nrows <- nrow(ct)
    if (is.null(nrows) || nrows == 0L) {
      next
    }
    body <- .body_layout(
      ct,
      page$cells_ast,
      cols,
      col_names_vis,
      page$cells_style,
      page$cells_indent,
      page$is_header_row,
      page$is_blank_row,
      page$keep_with_next,
      preset,
      glue = TRUE
    )
    cell_runs <- function(i, j, rpr) {
      ast <- body$rich[[i, j]]
      if (is.null(ast)) {
        if (nzchar(rpr)) {
          rpr <- paste0("<w:rPr>", rpr, "</w:rPr>")
        }
        return(.docx_body_runs(body$text[i, j], rpr))
      }
      .render_docx_inline(ast, rpr)
    }
    span_total_twips <- sum(as.integer(widths_twips))
    page_rows <- vector("list", nrows)
    for (i in seq_len(nrows)) {
      row <- body$rows[[i]]
      first <- row$cells[[1L]]
      # `<w:keepNext/>` keeps the row on the page of the next one.
      keep_next_tok <- if (row$keep) "<w:keepNext/>" else ""
      if (row$kind == "blank") {
        # Merged full-width cell: both frame edges ride this single cell,
        # plus the stripe fill stamped onto the row's node (so the zebra
        # band stays continuous across the gap). `<w:shd>` follows
        # `<w:tcBorders>` in CT_TcPr order.
        above <- .effective_border("top", first$node)
        merged_edges <- .docx_tcborders(
          .docx_frame_edge("top", list(outer_top = above)),
          .docx_frame_edge("left", body_borders),
          .docx_frame_edge("right", body_borders)
        )
        blank_shd <- .docx_shd_from_style(first$node)
        page_rows[[i]] <- c(
          paste0(
            "<w:tr><w:trPr><w:cantSplit/></w:trPr>",
            "<w:tc><w:tcPr>",
            sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", span_total_twips),
            sprintf("<w:gridSpan w:val=\"%d\"/>", n_cols_vis),
            merged_edges,
            blank_shd,
            .docx_tcMar_from_style(NULL, preset, tail = 0L),
            "</w:tcPr>",
            "<w:p><w:pPr>",
            keep_next_tok,
            "</w:pPr><w:r><w:t xml:space=\"preserve\"> </w:t></w:r></w:p>",
            "</w:tc></w:tr>"
          )
        )
        next
      }
      if (row$kind == "group") {
        host_idx <- first$col
        # Band-depth padding on the header paragraph via
        # `<w:ind w:left="N"/>` (twips) BEFORE `<w:jc>`. Band-1
        # (depth 0) emits no `<w:ind>`; band-2+ stamps the cell-side
        # left indent so the band-N header sits visibly nested under
        # band-(N-1).
        header_ind_tok <- .docx_indent_token(
          first$depth,
          indent_twips_per_level
        )
        # Group-header weight + text props from the host cell's stamped
        # style_node: NA bold == bold (default), `isFALSE` == off. The
        # run-property builder is shared with the subgroup banner.
        host_node <- first$node
        rpr_inner <- .docx_rPr_from_style(
          host_node,
          preset,
          bold_default = TRUE
        )
        # Merged full-width group-header cell: the host node's per-side
        # borders (from `style(border_*, part = "group")`)
        # ride it, composing with the outer frame edges. A user border
        # wins over the frame on left / right; top / bottom come from the
        # host node only (the row has no region channel). An explicit
        # `brdr("none")` clears. No border set => frame edges only (byte-
        # identical to the prior output). `<w:shd>` follows
        # `<w:tcBorders>` in CT_TcPr order.
        gh_edge <- function(side, frame) {
          brd <- .effective_border(side, host_node)
          if (is.null(brd)) {
            return(frame)
          }
          if (identical(brd$style, "none")) {
            return("")
          }
          sprintf(
            "<w:%s w:space=\"0\" %s/>",
            side,
            .docx_border_attrs(brd)
          )
        }
        merged_edges <- .docx_tcborders(
          gh_edge("top", ""),
          gh_edge("left", .docx_frame_edge("left", body_borders)),
          gh_edge("bottom", ""),
          gh_edge("right", .docx_frame_edge("right", body_borders))
        )
        group_shd <- .docx_shd_from_style(host_node)
        # Group-header halign cascade: an explicit `style(halign,
        # part = "group")` lands on the host node; fall
        # back to "left" (the historical default) when unset. Mirrors
        # the subgroup-banner resolution below.
        header_halign <- .surface_halign(host_node, "left")
        header_jc_tok <- .docx_align_token(header_halign)
        page_rows[[i]] <- c(
          paste0(
            "<w:tr><w:trPr><w:cantSplit/></w:trPr>",
            "<w:tc><w:tcPr>",
            sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", span_total_twips),
            sprintf("<w:gridSpan w:val=\"%d\"/>", n_cols_vis),
            merged_edges,
            group_shd,
            # Base left / right cell margins shared with body cells (RTF
            # parity: \trgaph applies to every row); a per-cell padding
            # override on the group-header host node wins per side.
            .docx_tcMar_from_style(host_node, preset),
            "</w:tcPr>",
            "<w:p><w:pPr>",
            keep_next_tok,
            .docx_spacing(.text_tail(host_node, preset)),
            header_ind_tok,
            header_jc_tok,
            "</w:pPr>",
            if (!is.na(host_idx)) cell_runs(i, host_idx, rpr_inner),
            "</w:p>",
            "</w:tc></w:tr>"
          )
        )
        next
      }
      cells <- vapply(
        row$cells,
        function(cell) {
          j <- cell$col
          style <- cell$node
          side <- .turned_align(style, cell$halign, cell$valign)
          align_tok <- .docx_align_token(side$halign)
          valign_tok <- paste0(
            .docx_turn(style),
            .docx_valign_token(side$valign)
          )
          tc_pr <- .docx_tcPr_inject_valign(
            .docx_tcPr_from_style(
              style,
              sum(widths_twips[seq(j, length.out = cell$span)]),
              gridspan = cell$span,
              down = cell$down,
              preset = preset,
              frame_left = if (j == 1L) {
                .docx_frame_edge("left", body_borders)
              } else {
                ""
              },
              frame_right = if (j + cell$span - 1L == n_cols_vis) {
                .docx_frame_edge("right", body_borders)
              } else {
                ""
              }
            ),
            valign_tok
          )
          r_pr_inner <- .docx_rPr_from_style(style, preset = preset)
          # Per-cell native left indent: `<w:ind w:left="N"/>` inside
          # `<w:pPr>` BEFORE `<w:jc>`, so wrapped continuation lines align
          # with the indented baseline.
          ind_tok <- .docx_indent_token(cell$depth, indent_twips_per_level)
          paste0(
            "<w:tc>",
            tc_pr,
            "<w:p><w:pPr>",
            keep_next_tok,
            .docx_spacing(.text_tail(style, preset), style@line_height),
            ind_tok,
            align_tok,
            "</w:pPr>",
            cell_runs(i, j, r_pr_inner),
            "</w:p></w:tc>"
          )
        },
        character(1L)
      )
      # `<w:cantSplit/>` on every row prevents Word from splitting
      # a single row's content across two pages (e.g. a multi-line
      # cell value). Applies to every body row regardless of
      # position; the paragraph-level `<w:keepNext/>` above handles
      # the row-to-row glue.
      tr_pr <- paste0(
        "<w:trPr><w:cantSplit/>",
        .docx_row_height(.word_row_height(
          row$height,
          lapply(row$cells, `[[`, "node"),
          preset
        )),
        "</w:trPr>"
      )
      page_rows[[i]] <- paste0(
        "<w:tr>",
        tr_pr,
        paste(cells, collapse = ""),
        "</w:tr>"
      )
    }
    out[[length(out) + 1L]] <- unlist(page_rows)
  }
  as.character(unlist(out))
}

# Inject a `<w:vAlign .../>` element into an existing `<w:tcPr>...
# </w:tcPr>` string just before the closing tag. Returns the input
# unchanged when `valign_tok` is empty. Used by the body / header /
# subgroup-banner row renderers so the per-cell vertical alignment
# rides alongside the existing tcPr properties (width, borders,
# shading, gridSpan) without churning the original helper.
.docx_tcPr_inject_valign <- function(tcpr_xml, valign_tok) {
  if (!nzchar(valign_tok)) {
    return(tcpr_xml)
  }
  sub("</w:tcPr>$", paste0(valign_tok, "</w:tcPr>"), tcpr_xml)
}

# Subgroup banner row — a single `<w:tc>` with `<w:gridSpan w:val="N"/>`
# spanning every visible column, centred + bold. `<w:trPr>` carries
# `<w:tblHeader/>` so Word repeats the banner if the table spills
# inside the group, and `<w:pageBreakBefore/>` on the paragraph
# when transitioning into a non-initial group so each subgroup
# value starts on a fresh page (the canonical submission contract). Returns
# character(0) when the page has no subgroup runtime.
.render_docx_subgroup_banner_row <- function(
  subgroup_line_ast,
  n_cols,
  widths_twips,
  page_break_before,
  preset = NULL,
  cs = NULL,
  body_borders = NULL
) {
  if (
    is.null(subgroup_line_ast) ||
      !is_inline_ast(subgroup_line_ast) ||
      length(subgroup_line_ast@runs) == 0L ||
      n_cols < 1L
  ) {
    return(character())
  }
  span_w <- sum(as.integer(widths_twips))
  surface_node <- .chrome_surface_at(cs, "subgroup")
  # Subgroup banner weight + text props from the resolved surface node:
  # NA bold == bold (default), `isFALSE` == off. Shares the run-property
  # builder with the group-header rows; previously hardcoded `<w:b/>`,
  # ignoring an overriding bold / italic / color / font on the node.
  default_rpr <- .docx_rPr_from_style(
    surface_node,
    preset,
    bold_default = TRUE
  )
  inner_runs <- .render_docx_inline(
    subgroup_line_ast,
    default_rpr = default_rpr
  )
  page_break <- if (isTRUE(page_break_before)) {
    "<w:pageBreakBefore/>"
  } else {
    ""
  }
  halign <- .surface_halign(surface_node, "left")
  valign <- .surface_valign(surface_node)
  valign_tok <- .docx_valign_token(valign)
  jc_tok <- .docx_align_token(halign)
  # Merged full-width cell: both frame edges ride it, plus the subgroup
  # surface background (RTF parity). `<w:tcBorders>` then `<w:shd>` then
  # `<w:vAlign>` in CT_TcPr order.
  # Frame L/R edges plus the subgroup top / bottom rules from
  # `style(border_*, part = "subgroup")` (chrome subgroup_top /
  # subgroup_bottom regions, RTF parity). CT_TcBorders order: top, left,
  # bottom, right.
  merged_edges <- .docx_tcborders(
    .docx_border_seg_from_triple(
      .chrome_border_at(cs, "subgroup_top"),
      "top",
      "none"
    ),
    .docx_frame_edge("left", body_borders),
    .docx_border_seg_from_triple(
      .chrome_border_at(cs, "subgroup_bottom"),
      "bottom",
      "none"
    ),
    .docx_frame_edge("right", body_borders)
  )
  banner_shd <- .docx_shd_from_style(surface_node)
  paste0(
    "<w:tr><w:trPr><w:tblHeader/></w:trPr>",
    "<w:tc><w:tcPr>",
    sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", span_w),
    sprintf("<w:gridSpan w:val=\"%d\"/>", n_cols),
    merged_edges,
    banner_shd,
    # Base left / right cell margins shared with body cells (RTF
    # parity: \trgaph applies to every row). CT_TcPr: tcMar -> vAlign.
    .docx_tcMar_from_style(surface_node, preset),
    valign_tok,
    "</w:tcPr>",
    "<w:p><w:pPr>",
    page_break,
    .docx_spacing(.text_tail(surface_node, preset)),
    jc_tok,
    "</w:pPr>",
    inner_runs,
    "</w:p>",
    "</w:tc></w:tr>"
  )
}

# Map an `align` value to a `<w:pPr><w:jc w:val="...">` token.
# Defaults to left when align is unset / NA. `decimal` -> right
# (engine_decimal has already padded with NBSP for visual alignment).
.docx_align_token <- function(align) {
  if (is.null(align) || length(align) == 0L || is.na(align)) {
    return("<w:jc w:val=\"left\"/>")
  }
  switch(
    align,
    left = "<w:jc w:val=\"left\"/>",
    center = "<w:jc w:val=\"center\"/>",
    right = "<w:jc w:val=\"right\"/>",
    justify = "<w:jc w:val=\"both\"/>",
    # decimal: the engine_decimal phase pads every cell to a uniform column
    # width with NBSP, so the block centres under the (centred) decimal
    # header rather than hugging the right edge (HTML / RTF / LaTeX parity).
    decimal = "<w:jc w:val=\"center\"/>",
    "<w:jc w:val=\"left\"/>"
  )
}

# Map a `valign` value to a `<w:tcPr><w:vAlign w:val="..."/>` token.
# Returns "" when valign is NA / NULL so the caller can drop the
# element (Word defaults to vertical-align: top per OOXML spec).
# OOXML uses "center" for visual middle (not "middle"); we translate.
.docx_valign_token <- function(valign) {
  if (is.null(valign) || length(valign) == 0L || is.na(valign)) {
    return("")
  }
  switch(
    valign,
    top = "<w:vAlign w:val=\"top\"/>",
    middle = "<w:vAlign w:val=\"center\"/>",
    bottom = "<w:vAlign w:val=\"bottom\"/>",
    ""
  )
}

# ---------------------------------------------------------------------
# Section properties (page geometry)
# ---------------------------------------------------------------------

# Compose the trailing `<w:sectPr>` carrying paper size, orientation,
# margins, and (when chrome is populated) header / footer references.
# Lives at the end of `<w:body>` so it applies to the document body.
.docx_section_pr <- function(
  preset,
  rid_map = NULL,
  head_rows = 1L,
  foot_rows = 0L
) {
  paper <- .docx_paper_twips(preset@paper_size, preset@orientation)
  margins <- .docx_margins_twips(preset@margins)

  pg_sz <- sprintf(
    "<w:pgSz w:w=\"%d\" w:h=\"%d\"%s/>",
    paper$width,
    paper$height,
    if (identical(preset@orientation, "landscape")) {
      " w:orient=\"landscape\""
    } else {
      ""
    }
  )
  # Header / footer placement mirrors RTF's `.rtf_section_def`
  # (`\headery` / `\footery`). Margins stay EXACTLY the preset values: the
  # header sits its own lines above the top margin, and the page footer its
  # own lines into the bottom margin, as in a PDF. The footnotes above it
  # reach into the body: Word gives a footer the room it needs.
  head_line <- as.integer(round(preset@font_size * 28))
  header_dist <- max(360L, margins$top - head_line * max(1L, head_rows))
  footer_dist <- .footer_dist_twips(preset, margins$bottom, foot_rows)
  pg_mar <- sprintf(
    "<w:pgMar w:top=\"%d\" w:right=\"%d\" w:bottom=\"%d\" w:left=\"%d\" w:header=\"%d\" w:footer=\"%d\" w:gutter=\"0\"/>",
    margins$top,
    margins$right,
    margins$bottom,
    margins$left,
    header_dist,
    footer_dist
  )
  hdr_id <- if (!is.null(rid_map)) rid_map$header else NULL
  ftr_id <- if (!is.null(rid_map)) rid_map$footer else NULL
  refs <- character()
  if (!is.null(hdr_id)) {
    refs <- c(
      refs,
      sprintf("<w:headerReference r:id=\"%s\" w:type=\"default\"/>", hdr_id)
    )
  }
  if (!is.null(ftr_id)) {
    refs <- c(
      refs,
      sprintf("<w:footerReference r:id=\"%s\" w:type=\"default\"/>", ftr_id)
    )
  }
  paste0(
    "<w:sectPr>",
    paste(refs, collapse = ""),
    pg_sz,
    pg_mar,
    "</w:sectPr>"
  )
}

# Paper dimensions in twips. Letter, legal, a4; orientation swaps
# w/h for landscape. Mirrors `.rtf_paper_twips`.
.docx_paper_twips <- function(paper, orientation) {
  dims <- switch(
    paper,
    letter = list(width = 12240L, height = 15840L),
    legal = list(width = 12240L, height = 20160L),
    a4 = list(width = 11906L, height = 16838L),
    list(width = 12240L, height = 15840L)
  )
  if (identical(orientation, "landscape")) {
    dims <- list(width = dims$height, height = dims$width)
  }
  dims
}

# Resolve `preset@margins` (CSS shorthand: length 1, 2, or 4) into
# twips for each of the four sides. Mirrors `.rtf_margins_twips`.
.docx_margins_twips <- function(margins) {
  parsed <- .parse_margins(margins)
  twips <- as.integer(round(vapply(parsed, .dim_to_twips, numeric(1L))))
  if (length(twips) == 1L) {
    return(list(
      top = twips[[1L]],
      right = twips[[1L]],
      bottom = twips[[1L]],
      left = twips[[1L]]
    ))
  }
  if (length(twips) == 2L) {
    return(list(
      top = twips[[1L]],
      right = twips[[2L]],
      bottom = twips[[1L]],
      left = twips[[2L]]
    ))
  }
  list(
    top = twips[[1L]],
    right = twips[[2L]],
    bottom = twips[[3L]],
    left = twips[[4L]]
  )
}

# ---------------------------------------------------------------------
# Page chrome — header1.xml / footer1.xml with L/C/R slot tables +
# PAGE / NUMPAGES dynamic fields
# ---------------------------------------------------------------------

# Render `word/header1.xml`. Each populated page-band row emits as
# a one-row borderless `<w:tbl>` with up to three cells (Left /
# Center / Right slots; empty slots collapse). Rows emit in
# REVERSE index order so row 1 (body edge) ends up at the bottom of
# the header zone, closest to the table body — matches the RTF
# header convention.
# Page-head band rows, REVERSE index order (row 1 = body edge ends at the
# bottom of the header zone). Shared by `header1.xml` and the empty-section
# header part, so the page chrome renders identically in both.
.docx_pagehead_rows <- function(pagehead_ast, preset, cs = NULL) {
  nrow_band <- .page_band_nrow(pagehead_ast)
  rows <- character()
  for (i in rev(seq_len(nrow_band))) {
    row_ast <- .page_band_row(pagehead_ast, i)
    rows <- c(
      rows,
      .docx_chrome_row(row_ast, preset, cs = cs, surface = "pagehead")
    )
  }
  rows
}

.docx_header_xml <- function(pagehead_ast, preset, cs = NULL) {
  paste0(
    .docx_xml_prologue,
    "<w:hdr ",
    .docx_ns_decls,
    ">",
    paste(.docx_pagehead_rows(pagehead_ast, preset, cs = cs), collapse = ""),
    "</w:hdr>"
  )
}

# Render `word/footer1.xml`. Each populated page-band row emits as
# a one-row borderless `<w:tbl>` with up to three cells (Left /
# Center / Right slots; empty slots collapse). Rows emit in
# FORWARD index order so row 1 (body edge) ends up at the top of
# the footer zone — matches the RTF footer convention.
# `footnote_block` (when `repeat_footnotes` is on) is placed ABOVE the
# pagefoot chrome rows, so the footer reads footnotes-then-program-path
# top to bottom, repeating on every page. Mirrors RTF's `{\footer}`
# (footnote lines above the program-path band).
# Page-foot band rows, FORWARD index order (row 1 = body edge at the top of
# the footer zone). Shared by `footer1.xml` and the empty-section footer part.
.docx_pagefoot_rows <- function(pagefoot_ast, preset, cs = NULL) {
  nrow_band <- .page_band_nrow(pagefoot_ast)
  rows <- character()
  for (i in seq_len(nrow_band)) {
    row_ast <- .page_band_row(pagefoot_ast, i)
    rows <- c(
      rows,
      .docx_chrome_row(row_ast, preset, cs = cs, surface = "pagefoot")
    )
  }
  rows
}

.docx_footer_xml <- function(
  pagefoot_ast,
  preset,
  footnote_block = "",
  cs = NULL
) {
  paste0(
    .docx_xml_prologue,
    "<w:ftr ",
    .docx_ns_decls,
    ">",
    footnote_block,
    paste(.docx_pagefoot_rows(pagefoot_ast, preset, cs = cs), collapse = ""),
    "</w:ftr>"
  )
}

# Render one band row as a borderless 3-cell table. Cells COLLAPSE
# for NULL / empty slot ASTs — no blank-padded cells. Each cell
# alignment matches its slot (L = left, C = center, R = right).
# Page tokens (`{page}` / `{npages}`) inside any cell's inline AST
# resolve to Word `<w:fldSimple>` PAGE / NUMPAGES fields at view
# time. No borders, no shading; chrome cells stay visually
# transparent against the page background.
.docx_chrome_row <- function(
  row_slots_ast,
  preset,
  cs = NULL,
  surface = NULL
) {
  slots <- c("left", "center", "right")
  alignments <- c(left = "left", center = "center", right = "right")
  cells_data <- list()
  for (s in slots) {
    ast <- row_slots_ast[[s]]
    if (is_inline_ast(ast) && length(ast@runs) > 0L) {
      # Per-slot text props (bold/italic/color/font) from
      # `style(cols = s, part = "pagehead")` ride as the cell runs' default rPr
      # (Thread G); .render_docx_inline merges + canonically orders them.
      slot_node <- if (!is.null(surface)) {
        .chrome_surface_at_slot(cs, surface, slot = s)
      } else {
        NULL
      }
      slot_rpr <- if (is_style_node(slot_node)) {
        .docx_rPr_from_style(slot_node)
      } else {
        ""
      }
      runs_xml <- .render_docx_inline(
        ast,
        default_rpr = slot_rpr
      )
      runs_with_fields <- .docx_resolve_page_tokens(runs_xml)
      slot_shd <- if (is_style_node(slot_node)) {
        .docx_shd_from_style(slot_node)
      } else {
        ""
      }
      cells_data[[length(cells_data) + 1L]] <- list(
        align = alignments[[s]],
        body = runs_with_fields,
        shd = slot_shd
      )
    }
  }
  if (length(cells_data) == 0L) {
    return(character())
  }

  paper <- .docx_paper_twips(preset@paper_size, preset@orientation)
  margins <- .docx_margins_twips(preset@margins)
  printable <- paper$width - margins$left - margins$right
  per_cell <- as.integer(printable %/% length(cells_data))

  # Band rule (Thread G): `style(border_bottom = brdr(), part = "pagehead")` draws a rule on the header band's bottom edge
  # (`border_top` on the footer's top edge), from the chrome border
  # region. The other three edges, and the default (no region), stay nil.
  band_edge <- if (identical(surface, "pagefoot")) "top" else "bottom"
  region <- if (identical(surface, "pagehead")) {
    "pagehead_bottom"
  } else if (identical(surface, "pagefoot")) {
    "pagefoot_top"
  } else {
    NULL
  }
  edge_el <- if (is.null(region)) {
    ""
  } else {
    .docx_chrome_border_seg(cs, region, band_edge, "none")
  }
  border_el <- function(side) {
    if (identical(side, band_edge) && nzchar(edge_el)) {
      edge_el
    } else {
      sprintf("<w:%s w:val=\"nil\"/>", side)
    }
  }
  nil_borders <- paste0(
    "<w:tcBorders>",
    border_el("top"),
    border_el("left"),
    border_el("bottom"),
    border_el("right"),
    "</w:tcBorders>"
  )

  cells_xml <- vapply(
    seq_along(cells_data),
    function(i) {
      c <- cells_data[[i]]
      width <- if (i == length(cells_data)) {
        printable - per_cell * (length(cells_data) - 1L)
      } else {
        per_cell
      }
      tc_pr <- paste0(
        "<w:tcPr>",
        sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", width),
        nil_borders,
        c$shd %||% "",
        "</w:tcPr>"
      )
      paste0(
        "<w:tc>",
        tc_pr,
        sprintf(
          "<w:p><w:pPr><w:jc w:val=\"%s\"/></w:pPr>%s</w:p>",
          c$align,
          c$body
        ),
        "</w:tc>"
      )
    },
    character(1L)
  )

  grid_cols <- paste0(
    rep(
      sprintf("<w:gridCol w:w=\"%d\"/>", per_cell),
      length(cells_data) - 1L
    ),
    collapse = ""
  )
  last_w <- printable - per_cell * (length(cells_data) - 1L)
  grid_cols <- paste0(
    grid_cols,
    sprintf("<w:gridCol w:w=\"%d\"/>", last_w)
  )

  tbl_pr <- paste0(
    "<w:tblPr>",
    sprintf("<w:tblW w:w=\"%d\" w:type=\"dxa\"/>", printable),
    "<w:tblLayout w:type=\"fixed\"/>",
    "<w:tblBorders>",
    "<w:top w:val=\"nil\"/><w:left w:val=\"nil\"/>",
    "<w:bottom w:val=\"nil\"/><w:right w:val=\"nil\"/>",
    "<w:insideH w:val=\"nil\"/><w:insideV w:val=\"nil\"/>",
    "</w:tblBorders>",
    "</w:tblPr>"
  )

  paste0(
    "<w:tbl>",
    tbl_pr,
    "<w:tblGrid>",
    grid_cols,
    "</w:tblGrid>",
    "<w:tr>",
    paste(cells_xml, collapse = ""),
    "</w:tr></w:tbl>"
  )
}

# Substitute the user-typed `{page}` / `{npages}` tokens in a
# rendered OOXML chrome fragment for Word `<w:fldSimple>` field
# codes. The tokens live verbatim inside `<w:t xml:space="preserve">`
# elements after `.render_docx_inline()` runs. We split the
# enclosing `<w:r>` / `<w:t>` so the field element lands at the
# correct paragraph level (fields are not legal inside `<w:t>`).
# Word and LibreOffice both auto-update the placeholder digit
# ("1") on view / print, so the value shown matches the real page
# number even though the static fallback is "1".
.docx_resolve_page_tokens <- function(xml) {
  at <- gregexpr(
    "(?s)<w:r>(?:(?!</w:r>).)*[{]n?pages?[}].*?</w:r>",
    xml,
    perl = TRUE
  )
  regmatches(xml, at) <- lapply(regmatches(xml, at), \(runs) {
    # What the run says about its look goes on to each of its parts.
    look <- sub(
      "(?s)^<w:r>(<w:rPr>.*?</w:rPr>)?.*$",
      "\\1",
      runs,
      perl = TRUE
    )
    for (token in c("page", "npages")) {
      field <- paste0(
        "</w:t></w:r><w:fldSimple w:instr=\"",
        toupper(sub("^n", "num", token)),
        " \\* MERGEFORMAT\"><w:r>",
        look,
        "<w:t>1</w:t></w:r></w:fldSimple><w:r>",
        look,
        "<w:t xml:space=\"preserve\">"
      )
      runs <- mapply(
        \(run, field) gsub(paste0("{", token, "}"), field, run, fixed = TRUE),
        runs,
        field,
        USE.NAMES = FALSE
      )
    }
    runs
  })
  xml
}

# ---------------------------------------------------------------------
# Manifest files (static-ish OOXML scaffolding)
# ---------------------------------------------------------------------

# `[Content_Types].xml` — MIME type map. Defaults cover rels + XML;
# overrides nail down each document part. Header / footer overrides
# are conditional on chrome presence.
.docx_content_types <- function(has_pagehead, has_pagefoot) {
  overrides <- c(
    "<Override PartName=\"/docProps/app.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.extended-properties+xml\"/>",
    "<Override PartName=\"/docProps/core.xml\" ContentType=\"application/vnd.openxmlformats-package.core-properties+xml\"/>",
    "<Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/>",
    "<Override PartName=\"/word/fontTable.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.fontTable+xml\"/>",
    "<Override PartName=\"/word/settings.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml\"/>",
    "<Override PartName=\"/word/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml\"/>",
    "<Override PartName=\"/word/theme/theme1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.theme+xml\"/>",
    "<Override PartName=\"/word/webSettings.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.webSettings+xml\"/>"
  )
  if (has_pagehead) {
    overrides <- c(
      overrides,
      .docx_band_type("header", "header1.xml")
    )
  }
  if (has_pagefoot) {
    overrides <- c(
      overrides,
      .docx_band_type("footer", "footer1.xml")
    )
  }
  paste0(
    .docx_xml_prologue,
    "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">",
    "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>",
    "<Default Extension=\"xml\" ContentType=\"application/xml\"/>",
    paste(overrides, collapse = ""),
    "</Types>"
  )
}

# How a header or footer part is declared, and how the document names it.
.docx_band_type <- function(band, part) {
  sprintf(
    "<Override PartName=\"/word/%s\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.%s+xml\"/>",
    part,
    band
  )
}

.docx_band_rel <- function(band, rid, part) {
  sprintf(
    "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/%s\" Target=\"%s\"/>",
    rid,
    band,
    part
  )
}

# `_rels/.rels` — top-level relationships. Points at the main
# document, the core properties, and the extended properties.
.docx_root_rels <- function() {
  paste0(
    .docx_xml_prologue,
    "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
    "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/>",
    "<Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties\" Target=\"docProps/core.xml\"/>",
    "<Relationship Id=\"rId3\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties\" Target=\"docProps/app.xml\"/>",
    "</Relationships>"
  )
}

# A relationships file without entries.
.docx_no_rels <- paste0(
  .docx_xml_prologue,
  "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
  "</Relationships>"
)

# `word/_rels/document.xml.rels` — document-level relationships:
# styles + settings + theme + fontTable + webSettings always;
# header / footer conditionally. `.docx_resolve_refs()` adds the links
# and images.
# Numeric rIds are assigned by `.docx_rid_map()` so the format
# matches the convention Word's relationship resolver expects.
.docx_doc_rels <- function(rid_map) {
  rels <- c(
    sprintf(
      "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/>",
      rid_map$styles
    ),
    sprintf(
      "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings\" Target=\"settings.xml\"/>",
      rid_map$settings
    ),
    sprintf(
      "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme\" Target=\"theme/theme1.xml\"/>",
      rid_map$theme
    ),
    sprintf(
      "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/fontTable\" Target=\"fontTable.xml\"/>",
      rid_map$fontTable
    ),
    sprintf(
      "<Relationship Id=\"%s\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/webSettings\" Target=\"webSettings.xml\"/>",
      rid_map$webSettings
    )
  )
  if (!is.null(rid_map$header)) {
    rels <- c(
      rels,
      .docx_band_rel("header", rid_map$header, "header1.xml")
    )
  }
  if (!is.null(rid_map$footer)) {
    rels <- c(
      rels,
      .docx_band_rel("footer", rid_map$footer, "footer1.xml")
    )
  }
  paste0(
    .docx_xml_prologue,
    "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
    paste(rels, collapse = ""),
    "</Relationships>"
  )
}

# `word/styles.xml` — style definitions, pandoc-shaped. The default
# run font is the resolved `preset@font_family` primary face (e.g.
# `Courier New` for the `"mono"` default), pinned directly into
# `<w:rFonts w:ascii=>` and declared in `word/fontTable.xml` with a
# metric-compatible substitute (RTF's `\*\falt` discipline). This is
# the SSOT principle: the body font comes from the preset, not from
# the Office theme. The earlier `asciiTheme="minorHAnsi"` form let
# Word substitute Aptos/Calibri and silently dropped the user's font
# choice. Naming an installed face with a declared fallback is safe;
# the "Word rejects unknown fonts" hazard applies only to CSS generic
# names (`serif` / `sans`), which `.resolve_font_stack()` never emits.
#
# Three named styles are declared so other parts of `document.xml`
# can reference them via `<w:pStyle>` instead of repeating inline
# direct formatting on every paragraph:
#
#   Normal       — Word's default; we attach docDefaults to it.
#   TabularTitle — centred bold, used by the title block.
#   TabularFoot  — left-aligned, used by the footnote block.
.docx_styles_xml <- function(preset) {
  paste0(
    .docx_xml_prologue,
    "<w:styles ",
    .docx_ns_decls,
    ">",
    "<w:docDefaults><w:rPrDefault><w:rPr>",
    .docx_default_rpr(preset),
    "<w:lang w:val=\"en-US\" w:eastAsia=\"en-US\" w:bidi=\"ar-SA\"/>",
    "</w:rPr></w:rPrDefault>",
    "<w:pPrDefault><w:pPr><w:spacing w:after=\"0\" w:line=\"240\" w:lineRule=\"auto\"/></w:pPr></w:pPrDefault>",
    "</w:docDefaults>",
    "<w:style w:type=\"paragraph\" w:default=\"1\" w:styleId=\"Normal\">",
    "<w:name w:val=\"Normal\"/><w:qFormat/>",
    "</w:style>",
    "<w:style w:type=\"character\" w:default=\"1\" w:styleId=\"DefaultParagraphFont\">",
    "<w:name w:val=\"Default Paragraph Font\"/><w:uiPriority w:val=\"1\"/>",
    "<w:semiHidden/><w:unhideWhenUsed/>",
    "</w:style>",
    "<w:style w:type=\"paragraph\" w:customStyle=\"1\" w:styleId=\"TabularTitle\">",
    "<w:name w:val=\"Tabular Title\"/><w:basedOn w:val=\"Normal\"/><w:qFormat/>",
    "<w:pPr><w:jc w:val=\"center\"/></w:pPr>",
    "<w:rPr><w:b/></w:rPr>",
    "</w:style>",
    "<w:style w:type=\"paragraph\" w:customStyle=\"1\" w:styleId=\"TabularFoot\">",
    "<w:name w:val=\"Tabular Footnote\"/><w:basedOn w:val=\"Normal\"/><w:qFormat/>",
    "<w:pPr><w:jc w:val=\"left\"/></w:pPr>",
    "</w:style>",
    "<w:style w:type=\"character\" w:styleId=\"Hyperlink\">",
    "<w:name w:val=\"Hyperlink\"/><w:basedOn w:val=\"DefaultParagraphFont\"/>",
    "<w:uiPriority w:val=\"99\"/><w:unhideWhenUsed/>",
    "<w:rPr><w:color w:val=\"0563C1\"/><w:u w:val=\"single\"/></w:rPr>",
    "</w:style>",
    "</w:styles>"
  )
}

# Font and size of the running text.
.docx_default_rpr <- function(preset) {
  half_pts <- as.integer(round(preset@font_size * 2))
  face <- .docx_escape_attr(
    .docx_primary_font(.resolve_font_stack(preset@font_family, "docx"))
  )
  paste0(
    sprintf(
      "<w:rFonts w:ascii=\"%s\" w:hAnsi=\"%s\" w:cs=\"%s\"/>",
      face,
      face,
      face
    ),
    sprintf("<w:sz w:val=\"%d\"/><w:szCs w:val=\"%d\"/>", half_pts, half_pts)
  )
}

# `word/theme/theme1.xml` — Office Theme bundled at
# `inst/templates/theme1.xml`. Carries `minorHAnsi` (body font) /
# `majorHAnsi` (heading font) plus the standard Office colour
# scheme. We ship the verbatim pandoc-equivalent Office Theme so
# Word / LibreOffice / Pages all resolve our `asciiTheme`
# references identically. The user's `preset@font_family` does NOT
# influence the theme today (theme fonts are fixed to Office
# defaults); a future plan can swap in a user-customised theme.
.docx_theme_xml <- function(preset) {
  path <- system.file("templates", "theme1.xml", package = "tabular")
  if (!nzchar(path) || !file.exists(path)) {
    # devtools::load_all() path — inst/templates is at the repo
    # root in that case.
    path <- file.path("inst", "templates", "theme1.xml")
  }
  paste(readLines(path, warn = FALSE), collapse = "\n")
}

# OOXML font fingerprints keyed by family class. Word uses
# panose1 / charset / family / pitch / sig to find a metric-
# compatible substitute when a named face is absent. The three
# classes cover every face `.resolve_font_stack()` can emit:
# `modern` (mono, Courier-metric), `roman` (serif, Times-metric),
# `swiss` (sans, Arial-metric).
.docx_font_fingerprint <- list(
  modern = paste0(
    "<w:panose1 w:val=\"02070309020205020404\"/>",
    "<w:charset w:val=\"00\"/><w:family w:val=\"modern\"/><w:pitch w:val=\"fixed\"/>",
    "<w:sig w:usb0=\"E0002AFF\" w:usb1=\"C0007843\" w:usb2=\"00000009\" w:usb3=\"00000000\" w:csb0=\"000001FF\" w:csb1=\"00000000\"/>"
  ),
  roman = paste0(
    "<w:panose1 w:val=\"02020603050405020304\"/>",
    "<w:charset w:val=\"00\"/><w:family w:val=\"roman\"/><w:pitch w:val=\"variable\"/>",
    "<w:sig w:usb0=\"E0002EFF\" w:usb1=\"C000785B\" w:usb2=\"00000009\" w:usb3=\"00000000\" w:csb0=\"000001FF\" w:csb1=\"00000000\"/>"
  ),
  swiss = paste0(
    "<w:panose1 w:val=\"020B0604020202020204\"/>",
    "<w:charset w:val=\"00\"/><w:family w:val=\"swiss\"/><w:pitch w:val=\"variable\"/>",
    "<w:sig w:usb0=\"E0002AFF\" w:usb1=\"C000247B\" w:usb2=\"00000009\" w:usb3=\"00000000\" w:csb0=\"000001FF\" w:csb1=\"00000000\"/>"
  )
)

# Map a resolved font stack to one OOXML family class via the shared
# `.font_generic_class()` SSOT (the same classifier the RTF backend uses),
# translating its generic class to the OOXML vocabulary: mono -> modern,
# serif -> roman, sans (and any unclassified face) -> swiss, the safe
# variable-pitch default. Keeping both Word-family backends on the one
# classifier prevents the RTF and DOCX font fingerprints from drifting.
.docx_font_class <- function(stack) {
  switch(
    .font_generic_class(stack) %||% "sans",
    mono = "modern",
    serif = "roman",
    "swiss"
  )
}

# `word/fontTable.xml` — declares the resolved `preset@font_family`
# stack so the consuming app can substitute a metric-compatible face
# when the primary is absent. The primary face (e.g. `Liberation
# Mono`) leads; the stack tail (e.g. `Courier New`, `Courier`) are
# the declared substitutes, the OOXML form of RTF's `\*\falt`. Every
# face in one stack shares the class fingerprint, since the stack is
# metric-compatible by construction.
#
# Each `<w:font>` also carries `<w:altName>` naming the NEXT in-class face
# in the resolved stack. Without it Word, on a box missing the primary
# (e.g. a Windows reader with no Liberation Mono), falls back via panose
# guessing and can land out of class (a mono face rendering as serif). The
# explicit named successor keeps the substitution in class (Liberation Mono
# -> Courier New -> Courier ...). `<w:altName>` is the FIRST child of
# CT_Font (the schema sequence is altName, panose1, charset, family,
# notTrueType, pitch, sig), so it precedes the shared fingerprint.
.docx_font_table <- function(preset) {
  stack <- .resolve_font_stack(preset@font_family, "docx")
  fp <- .docx_font_fingerprint[[.docx_font_class(stack)]]
  faces <- unique(stack)
  decls <- vapply(
    seq_along(faces),
    function(i) {
      successor <- if (i < length(faces)) faces[[i + 1L]] else NA_character_
      alt <- if (!is.na(successor)) {
        sprintf("<w:altName w:val=\"%s\"/>", .docx_escape_attr(successor))
      } else {
        ""
      }
      sprintf(
        "<w:font w:name=\"%s\">%s%s</w:font>",
        .docx_escape_attr(faces[[i]]),
        alt,
        fp
      )
    },
    character(1L)
  )
  paste0(
    .docx_xml_prologue,
    "<w:fonts ",
    .docx_ns_decls,
    ">",
    paste(decls, collapse = ""),
    "</w:fonts>"
  )
}

# `word/webSettings.xml` — minimum Word web-compatibility settings.
# `allowPNG` lets Word save embedded images as PNG;
# `doNotSaveAsSingleFile` keeps multi-file output. Both are
# Office-template defaults pandoc emits verbatim.
.docx_web_settings_xml <- function() {
  paste0(
    .docx_xml_prologue,
    "<w:webSettings ",
    .docx_ns_decls,
    "><w:allowPNG/><w:doNotSaveAsSingleFile/></w:webSettings>"
  )
}

# `word/settings.xml` — minimum settings: compatibility mode
# (Word 2013+), default tab stop. Determinism: no `<w:rsids>`
# block, which would otherwise carry random revision-save IDs.
.docx_settings_xml <- function() {
  paste0(
    .docx_xml_prologue,
    "<w:settings ",
    .docx_ns_decls,
    "><w:defaultTabStop w:val=\"720\"/>",
    "<w:compat><w:compatSetting w:name=\"compatibilityMode\" w:uri=\"http://schemas.microsoft.com/office/word\" w:val=\"15\"/></w:compat>",
    "</w:settings>"
  )
}

# `docProps/app.xml` — application metadata. Static so the output
# stays byte-deterministic. `Application` names the creator;
# `AppVersion` MUST be the Office `MM.mmmm` form (major.minor4) per
# ECMA-376 Part 1 (and Word's strict macOS parser enforces it). A
# multi-dot version like `0.0.0.9000` (the R package version, which
# we used originally) parses as invalid and Word refuses to open
# the whole `.docx`. We fix the value at `16.0000` (Office 2019 +
# 2021 + 2024 use this) — it's a tombstone for "OOXML-compliant
# Office-compatible writer", not a literal claim of being Word.
.docx_app_xml <- function() {
  paste0(
    .docx_xml_prologue,
    "<Properties xmlns=\"http://schemas.openxmlformats.org/officeDocument/2006/extended-properties\" xmlns:vt=\"http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes\">",
    "<Application>tabular (R package)</Application>",
    "<AppVersion>16.0000</AppVersion>",
    "</Properties>"
  )
}

# `docProps/core.xml` — Dublin Core metadata. `title` is the
# first non-empty title; `creator` is "tabular"; `created` /
# `modified` are fixed at the FAT-epoch floor for byte-
# determinism. Customising creator from preset is a v0.2 knob.
.docx_core_xml <- function(meta) {
  titles <- meta$titles %||% character()
  # The text a reader sees: no Markdown, no mark that XML does not allow.
  title <- if (length(titles) > 0L) {
    .ast_flatten_text(.parse_inline(titles[[1L]]))
  } else {
    ""
  }
  fixed_ts <- "1980-01-01T00:00:00Z"
  paste0(
    .docx_xml_prologue,
    "<cp:coreProperties xmlns:cp=\"http://schemas.openxmlformats.org/package/2006/metadata/core-properties\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\" xmlns:dcterms=\"http://purl.org/dc/terms/\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\">",
    sprintf("<dc:title>%s</dc:title>", .docx_escape(title)),
    "<dc:creator>tabular</dc:creator>",
    sprintf(
      "<dcterms:created xsi:type=\"dcterms:W3CDTF\">%s</dcterms:created>",
      fixed_ts
    ),
    sprintf(
      "<dcterms:modified xsi:type=\"dcterms:W3CDTF\">%s</dcterms:modified>",
      fixed_ts
    ),
    "</cp:coreProperties>"
  )
}

# Pick the primary font face from a resolved preset@font_family
# chain. The chain is already the resolved cross-backend stack
# (e.g. c("Liberation Serif", "Times New Roman", "Times")); we
# name the first entry in OOXML and let Word's font-fallback
# table handle substitution at render time. Mirrors RTF's
# decision in `.rtf_font_table()`.
.docx_primary_font <- function(font_family) {
  if (length(font_family) == 0L) {
    return("Times New Roman")
  }
  family <- font_family[[1L]]
  if (is.na(family) || !nzchar(family)) "Times New Roman" else family
}

# ---------------------------------------------------------------------
# Zip writer — byte-deterministic
# ---------------------------------------------------------------------

# Write `entries` (a named character vector of zip-relative paths
# -> UTF-8 string contents) to `file` as an OPC-compliant ZIP.
#
# Why `utils::zip()` over `zip::zip()`: the `zip` package emits ZIP
# entries with the **data-descriptor flag** (bit 3 of the local-file-
# header flags). The OOXML / OPC spec allows it, but Microsoft
# Word's parser is intolerant of it on macOS and refuses to open
# the archive ("Word experienced an error trying to open the file").
# The system `zip` binary used by `utils::zip(flags = "-X9q")`
# stores pre-computed CRCs in the local header (no descriptor),
# matching pandoc's output and what Word expects.
#
# Determinism is preserved by (a) writing each file with a fixed
# mtime (`.docx_fixed_mtime`, 1980-01-01 00:00:00 UTC) BEFORE
# zipping, and (b) passing files to `utils::zip()` in a stable
# order (caller sorted `entries`, with `[Content_Types].xml` pinned
# first per the OPC spec). The `-X` flag strips host metadata
# (UID/GID/extra fields); `-9` is max compression; `-q` is quiet.
.docx_write_zip <- function(entries, file) {
  tmp <- tempfile("tabular_docx_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  rels <- names(entries)
  for (rel in rels) {
    abs_path <- file.path(tmp, rel)
    dir.create(dirname(abs_path), recursive = TRUE, showWarnings = FALSE)
    content <- entries[[rel]]
    # Binary parts (figure images in word/media) carry raw bytes;
    # everything else is UTF-8 XML text. `entries` is a named list when
    # any raw part is present, a named character vector otherwise.
    if (is.raw(content)) {
      writeBin(content, abs_path)
    } else {
      writeLines(content, abs_path, useBytes = TRUE)
    }
    Sys.setFileTime(abs_path, .docx_fixed_mtime)
  }

  # utils::zip writes in the order `files` is given. Caller pinned
  # `[Content_Types].xml` first per OPC. Anchor `file` at the CALLER's
  # working directory before entering `tmp` (emit absolutises it
  # eagerly; this guards direct backend calls with a relative path).
  file <- file.path(
    normalizePath(dirname(file), mustWork = FALSE),
    basename(file)
  )
  if (file.exists(file)) {
    unlink(file)
  }
  withr::local_dir(tmp)
  status <- utils::zip(
    zipfile = file,
    files = rels,
    flags = "-X9q"
  )
  if (!identical(status, 0L)) {
    cli::cli_abort(
      c(
        "DOCX zip write failed.",
        "x" = "utils::zip returned status {.val {status}}.",
        "i" = "Ensure a {.code zip} binary is on PATH or {.envvar R_ZIPCMD} is set."
      ),
      class = "tabular_error_backend",
      call = rlang::caller_env()
    )
  }
  invisible(file)
}

# ---------------------------------------------------------------------
# Per-cell style cascade — style_node -> OOXML
# ---------------------------------------------------------------------

# Translate a `style_node` to a `<w:tcPr>` XML fragment carrying
# cell-level properties: cell width, shading (background), borders
# (rule_above / rule_below / border_left / border_right), and any
# `<w:gridSpan>` for banded headers. Returns a complete `<w:tcPr>`
# element ready for insertion at the head of a `<w:tc>`.
#
# Property mapping (style_node -> OOXML):
#   @background = "#RRGGBB"   -> <w:shd w:val="clear" w:color="auto" w:fill="RRGGBB"/>
#   @rule_above  = TRUE       -> <w:tcBorders><w:top w:val="single" w:sz="4"/></w:tcBorders>
#   @rule_below  = TRUE       -> <w:tcBorders><w:bottom .../></w:tcBorders>
#   @border_left  = TRUE      -> <w:tcBorders><w:left .../></w:tcBorders>
#   @border_right = TRUE      -> <w:tcBorders><w:right .../></w:tcBorders>
#
# Border properties merge into a single `<w:tcBorders>` element.
# Properties are emitted in stable order (alphabetical by element
# tag) so byte-determinism is trivial.
.docx_tcPr_from_style <- function(
  style,
  width_twips,
  gridspan = NA_integer_,
  down = 1L,
  preset = NULL,
  frame_left = "",
  frame_right = ""
) {
  parts <- character()
  parts <- c(
    parts,
    sprintf("<w:tcW w:w=\"%d\" w:type=\"dxa\"/>", width_twips)
  )
  span <- .docx_span(if (is.na(gridspan)) 1L else gridspan, down)
  if (nzchar(span)) {
    parts <- c(parts, span)
  }
  if (is_style_node(style)) {
    # Per-side border resolution via the shared cascade helper —
    # explicit border_<side>_style/width/color win over the legacy
    # Boolean knobs (rule_above / rule_below / border_left /
    # border_right), which map to ("solid", 0.5pt, default) when
    # TRUE. The helper returns NULL when the side carries no
    # border; the corresponding `<w:top>` / `<w:left>` etc. is then
    # omitted. OOXML cell-border emission order is top -> left ->
    # bottom -> right (stable for byte determinism).
    border_inners <- character()
    border_entries <- list(
      list(side = "top", tag = "w:top"),
      list(side = "left", tag = "w:left"),
      list(side = "bottom", tag = "w:bottom"),
      list(side = "right", tag = "w:right")
    )
    for (entry in border_entries) {
      brd <- .effective_border(entry$side, style)
      tok <- if (!is.null(brd) && !identical(brd$style, "none")) {
        sprintf("<%s %s/>", entry$tag, .docx_border_attrs(brd))
      } else if (entry$side == "left") {
        # Structural outer-frame LEFT edge (retired from the per-cell
        # stamp; see .apply_table_layer). Slots into the canonical
        # top -> left -> bottom -> right order. A real per-cell border
        # still wins (the branch above).
        frame_left
      } else if (entry$side == "right") {
        frame_right
      } else {
        ""
      }
      if (nzchar(tok)) {
        border_inners <- c(border_inners, tok)
      }
    }
    if (length(border_inners) > 0L) {
      parts <- c(
        parts,
        paste0(
          "<w:tcBorders>",
          paste(border_inners, collapse = ""),
          "</w:tcBorders>"
        )
      )
    }
    bg <- style@background
    if (!is.na(bg) && nzchar(bg)) {
      hex <- .docx_normalize_color(bg)
      parts <- c(
        parts,
        sprintf(
          "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"%s\"/>",
          hex
        )
      )
    }
  }
  if (is_style_node(style) && isFALSE(style@wrap)) {
    parts <- c(parts, "<w:noWrap/>")
  }
  # CT_TcPr is a sequence: margins follow borders, shading and noWrap.
  parts <- c(parts, .docx_tcMar_from_style(style, preset))
  paste0("<w:tcPr>", paste(parts, collapse = ""), "</w:tcPr>")
}

# Map one resolved border triple (style, width pt, color) to the
# OOXML `<w:top|left|bottom|right>` attribute string. Width emits
# in eighths-of-a-point (w:sz unit), capped to >= 2 so very thin
# values still render in Word. Color "currentColor" surfaces as
# w:color="auto" (the OOXML "inherit from theme" sentinel).
.docx_border_attrs <- function(brd) {
  val <- switch(
    brd$style,
    solid = "single",
    dashed = "dashed",
    dotted = "dotted",
    double = "double",
    dashdot = "dotDash",
    "single"
  )
  sz <- max(2L, as.integer(round(brd$width * 8)))
  color_attr <- if (
    identical(brd$color, "currentColor") ||
      .is_default_ink(brd$color) ||
      is.na(brd$color)
  ) {
    "auto"
  } else {
    .docx_normalize_color(brd$color)
  }
  sprintf(
    "w:val=\"%s\" w:sz=\"%d\" w:color=\"%s\"",
    val,
    sz,
    color_attr
  )
}

# Resolve a chrome border region into one OOXML cell-side element
# (e.g. `<w:top w:space="0" w:val="single" .../>`) or "" when the
# region carries no rule. The OOXML twin of `.rtf_chrome_border_seg`:
# the resolved `chrome_style$borders` triple wins; a NULL region
# falls back to `backend_default` ("solid" -> 0.5pt ink, else no
# rule); an explicit "none" triple suppresses the side. `side` is
# the cell side this region writes to ("top" for `header_top`,
# "bottom" for `header_bottom`).
.docx_chrome_border_seg <- function(
  cs,
  region,
  side,
  backend_default = "solid"
) {
  .docx_border_seg_from_triple(
    .chrome_border_at(cs, region),
    side,
    backend_default
  )
}

# Build a `<w:top>` / `<w:bottom>` ... border element from a resolved
# (style, width, color) triple. NULL with a "solid" backend default emits
# the 0.5pt rule; an explicit "none" (or NULL with a non-solid default)
# emits nothing.
.docx_border_seg_from_triple <- function(
  triple,
  side,
  backend_default = "solid"
) {
  if (is.null(triple)) {
    if (!identical(backend_default, "solid")) {
      return("")
    }
    triple <- list(style = "solid", width = 0.5, color = .tabular_ink)
  } else if (identical(triple$style, "none")) {
    return("")
  }
  sprintf("<w:%s w:space=\"0\" %s/>", side, .docx_border_attrs(triple))
}

# Wrap an ordered set of cell-side border elements into a single
# `<w:tcBorders>`. Empty entries drop out; an all-empty set yields ""
# (no element emitted). OOXML side order is top -> left -> bottom ->
# right, so callers pass elements already in that order.
.docx_tcborders <- function(...) {
  sides <- c(...)
  sides <- sides[nzchar(sides)]
  if (length(sides) == 0L) {
    return("")
  }
  paste0("<w:tcBorders>", paste(sides, collapse = ""), "</w:tcBorders>")
}

# `<w:tcBorders>` of a header cell: its own border on a side wins over the
# rule the header draws there.
.docx_header_borders <- function(node, top, left, bottom, right) {
  rule <- c(top = top, left = left, bottom = bottom, right = right)
  for (side in names(rule)) {
    own <- .effective_border(side, node)
    if (!is.null(own)) {
      rule[[side]] <- if (own$style == "none") {
        ""
      } else {
        sprintf("<w:%s %s/>", side, .docx_border_attrs(own))
      }
    }
  }
  .docx_tcborders(rule)
}

# Outer frame edge element (`<w:left>` / `<w:right>`) for a DOCX table-
# proper cell, read from the body-border manifest. Applied to the first
# (left) and last (right) cell of every table-proper row, and to BOTH
# sides of a merged blank / group-header cell, so the vertical frame
# spans the whole table region (not in `<w:tblBorders>`: the
# title rows share the same `<w:tbl>` and must stay outside the box).
# Returns "" when the frame is off. The caller MUST place the result in
# canonical CT_TcBorders order (top, left, bottom, right) inside
# `.docx_tcborders()`.
.docx_frame_edge <- function(side, body_borders) {
  if (!is.list(body_borders)) {
    return("")
  }
  triple <- body_borders[[paste0("outer_", side)]]
  if (is.null(triple) || identical(triple$style, "none")) {
    return("")
  }
  sprintf("<w:%s w:space=\"0\" %s/>", side, .docx_border_attrs(triple))
}

# `<w:shd>` cell-shading element from a style_node's @background, or ""
# when no background is set. Mirrors the inline block in
# `.docx_tcPr_from_style()` so the special-row renderers (header band,
# blank separator, group-header, subgroup banner) can colour their cells
# from the resolved node (the stripe fill or the header surface colour),
# matching the body cell path. `<w:shd>` follows `<w:tcBorders>` and
# precedes `<w:tcMar>` / `<w:vAlign>` in CT_TcPr order.
.docx_shd_from_style <- function(style) {
  if (!is_style_node(style)) {
    return("")
  }
  bg <- style@background
  if (length(bg) != 1L || is.na(bg) || !nzchar(bg)) {
    return("")
  }
  sprintf(
    "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"%s\"/>",
    .docx_normalize_color(bg)
  )
}

# Translate a `style_node` to a `<w:rPr>` XML fragment carrying
# run-level properties: bold, italic, underline, color, font
# family, font size. Returns the fragment WITHOUT the outer
# `<w:rPr>` tag — callers concatenate with an inherited default
# run-property string to build the final element.
#
# Property mapping:
#   @bold = TRUE              -> <w:b/>
#   @italic = TRUE            -> <w:i/>
#   @underline = TRUE         -> <w:u w:val="single"/>
#   @color = "#RRGGBB"        -> <w:color w:val="RRGGBB"/>
#   @font_family = "Arial"    -> <w:rFonts w:ascii="Arial" w:hAnsi="Arial"/>
#   @font_size = 10           -> <w:sz w:val="20"/>  (half-points)
#
# Emission order is stable (declaration order in style_node) so
# byte-determinism is trivial.
.docx_rPr_from_style <- function(style, preset = NULL, bold_default = FALSE) {
  if (!is_style_node(style)) {
    style <- .blank_style()
  }
  parts <- character()
  if (!is.na(style@font_family) && nzchar(style@font_family)) {
    family <- .docx_escape_attr(.docx_primary_font(
      .resolve_font_stack(style@font_family, "docx")
    ))
    parts <- c(
      parts,
      sprintf(
        "<w:rFonts w:ascii=\"%s\" w:hAnsi=\"%s\"/>",
        family,
        family
      )
    )
  }
  # `bold_default = TRUE` (group-header / subgroup surfaces): bold unless
  # explicitly turned off (NA == bold). Otherwise (body cells): bold only
  # when explicitly set TRUE.
  bold_on <- if (bold_default) {
    !isFALSE(style@bold)
  } else {
    isTRUE(style@bold)
  }
  if (bold_on) {
    parts <- c(parts, "<w:b/>")
  }
  if (isTRUE(style@italic)) {
    parts <- c(parts, "<w:i/>")
  }
  if (isTRUE(style@strike)) {
    parts <- c(parts, "<w:strike/>")
  }
  # After the Task 4/5 cut, the lowered `preset(colors = list(text = ...))`
  # knob stamps `@color` onto every body cell via the body
  # layer cascade. So `style@color` already carries the theme
  # default — no preset slot to fall through to.
  if (!is.na(style@color) && nzchar(style@color)) {
    parts <- c(
      parts,
      sprintf(
        "<w:color w:val=\"%s\"/>",
        .docx_normalize_color(style@color)
      )
    )
  }
  if (!is.na(style@font_size) && is.numeric(style@font_size)) {
    parts <- c(
      parts,
      sprintf(
        "<w:sz w:val=\"%d\"/>",
        as.integer(round(style@font_size * 2))
      )
    )
  }
  if (isTRUE(style@underline)) {
    parts <- c(parts, "<w:u w:val=\"single\"/>")
  }
  if (!is.na(style@highlight)) {
    # Run shading takes any colour; `<w:highlight>` only 16 named ones.
    parts <- c(
      parts,
      sprintf(
        "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"%s\"/>",
        .docx_normalize_color(style@highlight)
      )
    )
  }
  paste(parts, collapse = "")
}

# Space after the paragraph of a cell (see `.text_tail()`), in twips, and
# the height of its lines.
.docx_spacing <- function(tail, line_height = NA_real_) {
  line <- !is.na(line_height)
  if (tail == 0L && !line) {
    return("")
  }
  paste0(
    "<w:spacing",
    if (tail > 0L) sprintf(" w:after=\"%d\"", tail),
    if (line) {
      sprintf(
        " w:line=\"%d\" w:lineRule=\"auto\"",
        as.integer(round(line_height * 240))
      )
    },
    "/>"
  )
}

# A line of 1pt: it keeps two tables apart, or follows the last one.
.docx_thin <- paste0(
  "<w:p><w:pPr><w:spacing w:line=\"20\" w:lineRule=\"exact\"/>",
  "</w:pPr></w:p>"
)

# Emit a `<w:tcMar>` block from the cell's per-side padding. Word's
# tcMar uses twentieths-of-a-point (dxa) per side. Per-cell
# `padding_<side>` overrides (lowered from `preset(padding =
# list(body = ...))` / `style(part = "body", padding = ...)`) win;
# unset sides fall back to the `preset@cell_padding` shorthand. A
# default-zero vertical margin is omitted (Word's own default applies),
# so the common case emits only left / right and matches the measured
# column width; an explicit per-cell vertical padding emits a 0 too.
# `tail` is the part of the bottom padding that `.docx_spacing()` gives to
# the paragraph.
.docx_tcMar_from_style <- function(
  style,
  preset = NULL,
  tail = .text_tail(style, preset)
) {
  base <- if (is_preset_spec(preset)) {
    .cell_padding_sides(preset)
  } else {
    c(top = NA_real_, right = NA_real_, bottom = NA_real_, left = NA_real_)
  }
  over <- c(
    top = NA_real_,
    right = NA_real_,
    bottom = NA_real_,
    left = NA_real_
  )
  if (is_style_node(style)) {
    over <- vapply(
      c("top", "right", "bottom", "left"),
      function(s) {
        v <- S7::prop(style, paste0("padding_", s))
        if (length(v) == 1L) as.numeric(v) else NA_real_
      },
      numeric(1L)
    )
  }
  inner <- character()
  # OOXML cell-margin order: top -> left -> bottom -> right.
  for (s in c("top", "left", "bottom", "right")) {
    overridden <- !is.na(over[[s]])
    val <- if (overridden) over[[s]] else base[[s]]
    if (is.na(val)) {
      next
    }
    # Skip a default-zero vertical margin (no per-cell override) to keep
    # the common case lean; emit it when explicitly set.
    if (val == 0 && !overridden && s %in% c("top", "bottom")) {
      next
    }
    inner <- c(
      inner,
      sprintf(
        "<w:%s w:w=\"%d\" w:type=\"dxa\"/>",
        s,
        as.integer(round(val * 20)) - if (s == "bottom") tail else 0L
      )
    )
  }
  if (length(inner) == 0L) {
    return("")
  }
  paste0("<w:tcMar>", paste(inner, collapse = ""), "</w:tcMar>")
}

# Normalize a hex color to the OOXML `RRGGBB` form (no leading "#",
# uppercase letters). Accepts "#RRGGBB", "#rrggbb", "RRGGBB", or
# "rrggbb" inputs. Defaults to "000000" on malformed input so the
# document never carries an invalid color attribute.
.docx_normalize_color <- function(color) {
  s <- toupper(sub("^#", "", as.character(color)))
  if (!grepl("^[0-9A-F]{6}$", s)) {
    return("000000")
  }
  s
}

# ---------------------------------------------------------------------
# Inline AST -> <w:r> runs
# ---------------------------------------------------------------------

# Render an inline_ast to an OOXML run sequence (zero or more
# `<w:r>` elements, possibly wrapped by `<w:hyperlink>` for links).
# Returns "" when `ast` is not an inline_ast (defensive — keeps
# callers terse).
#
# `default_rpr` is an `<w:rPr>` fragment applied to every otherwise-
# unstyled plain run. Callers use this to set a paragraph-wide
# default (e.g. bold for titles + column labels).
.render_docx_inline <- function(
  ast,
  default_rpr = ""
) {
  if (!is_inline_ast(ast)) {
    return("")
  }
  paste0(
    vapply(
      ast@runs,
      function(run) .render_docx_run(run, default_rpr),
      character(1L)
    ),
    collapse = ""
  )
}

# Render one inline_ast run record to its OOXML markup. Recurses
# through `children` for wrapping types via `.render_docx_children()`.
# The dispatch table mirrors `.render_rtf_run()` 1:1 so AST behaviour
# is consistent across backends — only the markup differs.
.render_docx_run <- function(
  run,
  default_rpr = ""
) {
  type <- run$type
  switch(
    type,
    plain = .docx_run_plain(run$text %||% "", default_rpr),
    bold = .docx_run_wrap(
      run$children,
      "<w:b/>",
      default_rpr
    ),
    italic = .docx_run_wrap(
      run$children,
      "<w:i/>",
      default_rpr
    ),
    sup = .docx_run_wrap(
      run$children,
      "<w:vertAlign w:val=\"superscript\"/>",
      default_rpr
    ),
    sub = .docx_run_wrap(
      run$children,
      "<w:vertAlign w:val=\"subscript\"/>",
      default_rpr
    ),
    code = .docx_run_wrap(
      run$children,
      "<w:rFonts w:ascii=\"Courier New\" w:hAnsi=\"Courier New\" w:cs=\"Courier New\"/>",
      default_rpr
    ),
    link = .render_docx_link(run, default_rpr),
    span = .docx_run_wrap(
      run$children,
      paste0(
        if (isFALSE(run$node@bold)) "<w:b w:val=\"0\"/>",
        if (isFALSE(run$node@italic)) "<w:i w:val=\"0\"/>",
        # Without it, a link takes the underline of Word's link style.
        if (isFALSE(run$node@underline)) "<w:u w:val=\"none\"/>",
        .docx_rPr_from_style(run$node)
      ),
      default_rpr
    ),
    image = paste0(
      "<w:r>",
      .docx_figure_drawing(run$name, run$width, run$height, 0L, run$alt),
      "</w:r>"
    ),
    newline = "<w:r><w:br/></w:r>",
    .docx_run_plain(run$text %||% "", default_rpr)
  )
}

# Canonical OOXML CT_RPr child order (ECMA-376-1:2016 17.3.2.7),
# restricted to the run-property elements tabular emits. The inline
# markup path accumulates rPr fragments in nesting order
# (`.docx_run_wrap()` appends each wrap token to the inherited string),
# which is arbitrary relative to the schema sequence: bold-inside-italic
# lands as `<w:i/><w:b/>` and a hyperlink inside bold as
# `<w:b/><w:rStyle/>`. That is well-formed XML but schema-invalid, and
# Word rejects it as "unreadable content". `.docx_sort_rpr()` reorders
# the accumulated self-closing fragments into canonical order at the one
# point where they become a `<w:rPr>` element. (`.docx_rPr_from_style()`
# already emits in canonical order, so single-property cell runs are
# unaffected; the sort is idempotent on an already-ordered string.)
.docx_rpr_order <- c(
  rStyle = 1L,
  rFonts = 2L,
  b = 3L,
  bCs = 4L,
  i = 5L,
  iCs = 6L,
  strike = 7L,
  color = 8L,
  sz = 9L,
  szCs = 10L,
  u = 11L,
  shd = 12L,
  vertAlign = 13L
)

.docx_sort_rpr <- function(rpr) {
  if (!nzchar(rpr)) {
    return(rpr)
  }
  frags <- regmatches(
    rpr,
    gregexpr("<w:[A-Za-z]+(?: [^>]*)?/>", rpr, perl = TRUE)
  )[[1L]]
  # Reorder only when the string is cleanly a run of self-closing tags
  # (it always is in practice). If the regex did not account for every
  # byte, something unexpected is present, so leave it untouched rather
  # than risk dropping content. A single fragment needs no sorting.
  if (length(frags) < 2L || sum(nchar(frags)) != nchar(rpr)) {
    return(rpr)
  }
  local <- sub("^<w:([A-Za-z]+).*$", "\\1", frags)
  # The schema allows each property once; the innermost one was added last.
  frags <- frags[!duplicated(local, fromLast = TRUE)]
  local <- local[!duplicated(local, fromLast = TRUE)]
  rank <- unname(.docx_rpr_order[local])
  rank[is.na(rank)] <- 999L
  # `order(rank, seq_along)` is a stable sort: equal-rank and unknown
  # elements keep their original relative position.
  paste0(frags[order(rank, seq_along(frags))], collapse = "")
}

# Render a plain text run with an optional `<w:rPr>` block. The
# `xml:space="preserve"` attribute is non-negotiable: cell text
# arrives with leading / trailing NBSP padding from engine_decimal,
# and Word collapses unprotected whitespace at render time.
.docx_run_plain <- function(text, default_rpr) {
  rpr <- if (nzchar(default_rpr)) {
    paste0("<w:rPr>", .docx_sort_rpr(default_rpr), "</w:rPr>")
  } else {
    ""
  }
  paste0(
    "<w:r>",
    rpr,
    "<w:t xml:space=\"preserve\">",
    .docx_escape(text),
    "</w:t></w:r>"
  )
}

# Emit a body / section-header cell's text as one or more runs,
# splitting embedded newlines (`\n`, `\r\n`) into `<w:br/>` breaks so a
# multi-line cell value renders as separate lines instead of a single
# space-joined line. `rpr` is the ready `<w:rPr>...</w:rPr>` block (or
# ""), reused on every text run; the break run carries no props.
# Significant spaces ride verbatim via `xml:space="preserve"`, so DOCX
# needs no non-breaking token. A single-line value yields exactly the
# prior one-run markup (byte-identical), so only multi-line cells move.
.docx_body_runs <- function(text, rpr) {
  if (is.null(text) || length(text) != 1L || is.na(text)) {
    text <- ""
  }
  # Peel any auto-footnote marker sentinel off the cell end; it becomes
  # a superscript run appended after the body runs.
  peeled <- .fn_peel(as.character(text))
  text <- gsub("\r\n", "\n", peeled$base, fixed = TRUE)
  parts <- strsplit(text, "\n", fixed = TRUE)[[1L]]
  if (length(parts) == 0L) {
    parts <- ""
  }
  run <- function(p) {
    paste0(
      "<w:r>",
      rpr,
      "<w:t xml:space=\"preserve\">",
      .docx_escape(p),
      "</w:t></w:r>"
    )
  }
  body <- paste0(
    vapply(parts, run, character(1L), USE.NAMES = FALSE),
    collapse = "<w:r><w:br/></w:r>"
  )
  if (isTRUE(peeled$has)) {
    body <- paste0(body, .docx_fn_sup_run(peeled$marker, rpr))
  }
  body
}

# Emit a footnote-marker superscript run: the cell's inherited run
# properties plus `<w:vertAlign w:val="superscript"/>`, canonically
# ordered. `rpr` is the cell's full `<w:rPr>...</w:rPr>` block (or "").
#' @noRd
.docx_fn_sup_run <- function(marker, rpr) {
  inner <- sub("^<w:rPr>(.*)</w:rPr>$", "\\1", rpr)
  if (identical(inner, rpr)) {
    inner <- "" # rpr was "" (no wrapper present)
  }
  inner <- paste0(inner, "<w:vertAlign w:val=\"superscript\"/>")
  paste0(
    "<w:r><w:rPr>",
    .docx_sort_rpr(inner),
    "</w:rPr><w:t xml:space=\"preserve\">",
    .docx_escape(marker),
    "</w:t></w:r>"
  )
}

# Render a wrapping run (`bold` / `italic` / `sup` / `sub` / `code`).
# Each child is rendered with the wrap's `<w:rPr>` token MERGED with
# the inherited `default_rpr` so nested formatting compounds
# correctly (e.g. bold inside italic -> both `<w:b/>` and `<w:i/>`
# inside the same `<w:rPr>`).
.docx_run_wrap <- function(
  children,
  rpr_token,
  default_rpr
) {
  inherited <- paste0(default_rpr, rpr_token)
  .render_docx_children(children, inherited)
}

# Render the children of a wrapping run.
.render_docx_children <- function(
  children,
  default_rpr
) {
  if (length(children) == 0L) {
    return("")
  }
  paste0(
    vapply(
      children,
      function(run) .render_docx_run(run, default_rpr),
      character(1L)
    ),
    collapse = ""
  )
}

# Render a link run as `<w:hyperlink>`, its text in the Hyperlink character
# style. The web address stands in for the relationship id until
# `.docx_resolve_refs()` gives it one. Without an address only the text
# is left.
.render_docx_link <- function(run, default_rpr) {
  href <- run$href %||% ""
  if (!nzchar(href)) {
    return(.render_docx_children(run$children, default_rpr))
  }
  link_rpr <- paste0(default_rpr, "<w:rStyle w:val=\"Hyperlink\"/>")
  sprintf(
    "<w:hyperlink r:id=\"link:%s\">%s</w:hyperlink>",
    .docx_escape_attr(href),
    .render_docx_children(run$children, link_rpr)
  )
}

# ---------------------------------------------------------------------
# XML escaping
# ---------------------------------------------------------------------

# Escape XML text content: &, <, >. " and ' are left alone (legal
# in text nodes). NULL / NA / character(0) coerce to "" for safety.
.docx_escape <- function(text) {
  if (is.null(text) || length(text) == 0L) {
    return("")
  }
  scalar <- length(text) == 1L
  text[is.na(text)] <- ""
  text <- gsub("&", "&amp;", text, fixed = TRUE)
  text <- gsub("<", "&lt;", text, fixed = TRUE)
  text <- gsub(">", "&gt;", text, fixed = TRUE)
  if (scalar) text else unname(text)
}

# Escape XML attribute content: text-escape rules plus " (the
# attribute delimiter). Use whenever a value is placed inside
# w:val="..." / w:ascii="..." / w:fill="..." etc.
.docx_escape_attr <- function(text) {
  out <- .docx_escape(text)
  gsub("\"", "&quot;", out, fixed = TRUE)
}

# ---------------------------------------------------------------------
# Self-registration
# ---------------------------------------------------------------------

.register_backend("docx", backend_docx)
