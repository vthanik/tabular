# backend_typst() — native #table Typst backend.
#
# The backend self-registers at package-load time. Until the emit()
# dispatch lands, these tests render through the internal writer with a
# grid resolved at format = "typst" (native pagination, like LaTeX).

# Helper: render a spec to a typ string in one shot.
render_typ <- function(spec) {
  grid <- tabular:::.resolve_spec_to_grid(spec, format = "typst")
  out <- withr::local_tempfile(fileext = ".typ")
  tabular:::backend_typst(grid, out)
  paste(readLines(out), collapse = "\n")
}

# ---------------------------------------------------------------------
# Registry wiring
# ---------------------------------------------------------------------

test_that("typst backend is registered at package load", {
  expect_true(tabular:::.has_backend("typst"))
})

test_that("typst is a native-pagination format", {
  expect_true("typst" %in% tabular:::.native_pagination_formats)
})

# ---------------------------------------------------------------------
# End-to-end document shape
# ---------------------------------------------------------------------

test_that("backend_typst writes a non-empty standalone .typ file", {
  txt <- render_typ(tabular(
    data.frame(x = c(1L, 2L), y = c("a", "b")),
    titles = "T",
    footnotes = "F"
  ))
  expect_match(txt, "#set page(", fixed = TRUE)
  expect_match(txt, "#set text(font: (", fixed = TRUE)
  expect_match(txt, "#table(", fixed = TRUE)
  expect_match(txt, "table.header(", fixed = TRUE)
  expect_match(txt, "table.footer(", fixed = TRUE)
})

test_that("backend_typst renders cdisc_saf_demo golden pipeline end to end", {
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics", "Safety Population"),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        drug_50 = "Low Dose\nN=96",
        drug_100 = "High Dose\nN=72",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, drug_50, drug_100, Total), align = "decimal") |>
    row_groups(by = "variable")
  txt <- render_typ(spec)
  expect_match(txt, "Demographics", fixed = TRUE)
  # `\n` in col labels becomes ` \ ` (typst linebreak).
  expect_match(txt, "Placebo \\ N\\=86", fixed = TRUE)
  expect_match(txt, "Source: ADSL.", fixed = TRUE)
  # Group headers are full-span bold cells.
  expect_match(txt, "colspan: 5", fixed = TRUE)
  expect_match(txt, "#text(weight: \"bold\")[Age (years)]", fixed = TRUE)
})

test_that("golden .typ source is stable (snapshot)", {
  spec <- tabular(
    cdisc_saf_demo,
    titles = c("Table 14.1.1", "Demographics"),
    footnotes = "Source: ADSL."
  ) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, Total), align = "decimal") |>
    row_groups(by = "variable")
  grid <- tabular:::.resolve_spec_to_grid(spec, format = "typst")
  expect_snapshot(
    cat(tabular:::.render_typst_doc(grid), sep = "\n")
  )
})

# ---------------------------------------------------------------------
# Prelude (preset-driven)
# ---------------------------------------------------------------------

test_that("default prelude uses preset defaults", {
  txt <- render_typ(tabular(data.frame(x = 1L)))
  expect_match(txt, "paper: \"us-letter\",", fixed = TRUE)
  expect_match(txt, "flipped: true,", fixed = TRUE)
  # The rule below the table takes its height from the page.
  expect_match(txt, "bottom: 1in + 0.5pt, left: 1in),", fixed = TRUE)
  expect_match(txt, "size: 10pt", fixed = TRUE)
  expect_match(
    txt,
    "top-edge: 0.793em, bottom-edge: -0.3398em",
    fixed = TRUE
  )
  expect_match(txt, "#set par(leading: 0em, spacing: 0em)", fixed = TRUE)
  expect_match(txt, "#set block(spacing: 0pt)", fixed = TRUE)
})

test_that("prelude honours paper, orientation, and margins", {
  spec <- tabular(data.frame(x = 1L)) |>
    preset(
      paper_size = "a4",
      orientation = "portrait",
      margins = c(0.5, 1)
    )
  txt <- render_typ(spec)
  expect_match(txt, "paper: \"a4\",", fixed = TRUE)
  expect_no_match(txt, "flipped: true", fixed = TRUE)
  expect_match(
    txt,
    "margin: (top: 0.5in, right: 1in, bottom: 0.5in + 0.5pt, left: 1in),",
    fixed = TRUE
  )
})

test_that("prelude resolves the font chain with the typst tail", {
  txt <- render_typ(
    tabular(data.frame(x = 1L)) |> preset(font_family = "mono")
  )
  expect_match(
    txt,
    paste0(
      "#set text(font: (\"Courier New\", \"Courier\", \"Nimbus Mono PS\", ",
      "\"Liberation Mono\", \"DejaVu Sans Mono\",), size: 10pt,"
    ),
    fixed = TRUE
  )
})

test_that(".typst_paper maps the three common sizes and passes others", {
  expect_identical(tabular:::.typst_paper("letter"), "us-letter")
  expect_identical(tabular:::.typst_paper("legal"), "us-legal")
  expect_identical(tabular:::.typst_paper("a4"), "a4")
  expect_identical(tabular:::.typst_paper("a3"), "a3")
})

test_that(".typst_margin_dict expands the CSS shorthand", {
  expect_identical(tabular:::.typst_margin_dict(1), "1in")
  expect_identical(
    tabular:::.typst_margin_dict(c("2cm", "1cm")),
    "(top: 2cm, bottom: 2cm, left: 1cm, right: 1cm)"
  )
  expect_identical(
    tabular:::.typst_margin_dict(c(1, 2, 3, 4)),
    "(top: 1in, right: 2in, bottom: 3in, left: 4in)"
  )
})

# ---------------------------------------------------------------------
# Page chrome bands
# ---------------------------------------------------------------------

test_that("page bands emit header/footer grids with page tokens", {
  spec <- tabular(data.frame(x = 1L)) |>
    preset(
      pagehead = list(
        left = "Protocol: ABC-123",
        right = "Page {page} of {npages}"
      ),
      pagefoot = list(left = "Program: t_demo.R")
    )
  txt <- render_typ(spec)
  expect_match(txt, "header: context [", fixed = TRUE)
  expect_match(txt, "footer: context [", fixed = TRUE)
  expect_match(txt, "columns: (1fr, auto, auto),", fixed = TRUE)
  expect_match(txt, "Protocol: #box[ABC\\-123]", fixed = TRUE)
  expect_match(txt, "#counter(page).display()", fixed = TRUE)
  expect_match(txt, "#counter(page).final().first()", fixed = TRUE)
})

test_that("no page bands -> no header/footer page args", {
  txt <- render_typ(tabular(data.frame(x = 1L)))
  expect_no_match(txt, "header: context", fixed = TRUE)
  expect_no_match(txt, "footer: context", fixed = TRUE)
})

test_that(".typst_resolve_page_tokens swaps the escaped tokens", {
  out <- tabular:::.typst_resolve_page_tokens(
    "Page \\{page\\} of \\{npages\\}"
  )
  expect_identical(
    out,
    "Page #counter(page).display() of #counter(page).final().first()"
  )
  expect_identical(tabular:::.typst_resolve_page_tokens("plain"), "plain")
})

# ---------------------------------------------------------------------
# Header block: titles, bands, labels
# ---------------------------------------------------------------------

test_that("titles repeat inside table.header by default", {
  txt <- render_typ(tabular(data.frame(x = 1L), titles = c("T1", "T2")))
  expect_match(txt, "repeat: true,", fixed = TRUE)
  expect_match(
    txt,
    "#text(weight: \"bold\")[T1] \\ #text(weight: \"bold\")[T2]",
    fixed = TRUE
  )
})

test_that("spanner bands emit colspan cells with an inset-trimmed underline", {
  spec <- tabular(data.frame(a = 1L, b = 2L, c = 3L)) |>
    define_cols(label = c(a = "A", b = "B", c = "C")) |>
    spanners("Group" = c("b", "c"))
  txt <- render_typ(spec)
  expect_match(txt, "colspan: 2", fixed = TRUE)
  expect_match(txt, "#text(weight: \"bold\")[Group]", fixed = TRUE)
  expect_match(txt, "#line(length: 100%, stroke: ", fixed = TRUE)
})

test_that("column labels honour decimal centring and bottom valign", {
  spec <- tabular(data.frame(v = 1.5)) |>
    define_cols(v, label = "Value", align = "decimal")
  txt <- render_typ(spec)
  expect_match(
    txt,
    "align: center + bottom, inset: (top: 3.5pt, bottom: 3.5pt))[#text(weight: \"bold\")[Value]]",
    fixed = TRUE
  )
})

# ---------------------------------------------------------------------
# Body rows
# ---------------------------------------------------------------------

test_that("indent depth is stripped and re-applied as #pad", {
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(variable = "Char", stat_label = "Stat", placebo = "P")
    ) |>
    row_groups(by = "variable")
  txt <- render_typ(spec)
  expect_match(txt, "#pad(left: 12pt)[", fixed = TRUE)
})

test_that("engine-guaranteed single-line cells become non-breaking", {
  spec <- tabular(data.frame(v = "12 (34.5)")) |>
    define_cols(v, label = "N (%)")
  txt <- render_typ(spec)
  # The interior space is rewritten to `~` (typst NBSP) so metric drift
  # cannot re-wrap a cell the engine sized to fit.
  expect_match(txt, "[12~(34.5)]", fixed = TRUE)
})

test_that("multi-line cell text renders typst linebreaks", {
  spec <- tabular(data.frame(v = "line1\nline2")) |>
    define_cols(v, label = "V")
  txt <- render_typ(spec)
  expect_match(txt, "line1 \\ line2", fixed = TRUE)
})

test_that("plain blank separators become discardable row-gutter entries", {
  # A page must never end on a stray blank line above the repeated
  # closing rule: typst discards a row-gutter entry at a page break,
  # so the group separator is emitted as gutter, not as a row.
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(variable = "Char", stat_label = "Stat", placebo = "P")
    ) |>
    row_groups(by = "variable")
  txt <- render_typ(spec)
  expect_match(txt, "row-gutter: (", fixed = TRUE)
  # A single-spaced 10pt row -> a gap as high entry.
  expect_match(txt, "11.328pt")
  expect_false(grepl("#hide[X]", txt, fixed = TRUE))
})

test_that("ruled tables keep real blank separator rows", {
  # With rowrules through the body the blank row is part of the ruled
  # grid; converting it to gutter would cut the rules.
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(variable = "Char", stat_label = "Stat", placebo = "P")
    ) |>
    row_groups(by = "variable") |>
    preset(rules = "grid")
  txt <- render_typ(spec)
  expect_match(txt, "#hide[X]", fixed = TRUE)
  expect_false(grepl("row-gutter", txt, fixed = TRUE))
})

test_that("per-cell style overrides emit align / fill / text props", {
  spec <- tabular(data.frame(v = c("a", "b"))) |>
    define_cols(v, label = "V") |>
    style(
      rows = 1,
      bold = TRUE,
      italic = TRUE,
      color = "#ff0000",
      background = "#eeeeee",
      align = "right"
    )
  txt <- render_typ(spec)
  expect_match(
    txt,
    "#text(style: \"italic\")[#text(weight: \"bold\")[",
    fixed = TRUE
  )
  expect_match(txt, "fill: rgb(\"#ff0000\")", fixed = TRUE)
  expect_match(txt, "fill: rgb(\"#eeeeee\")", fixed = TRUE)
  expect_match(txt, "align: right", fixed = TRUE)
})

test_that("per-cell borders render natively as cell strokes", {
  spec <- tabular(data.frame(v = c("a", "b"))) |>
    define_cols(v, label = "V") |>
    style(rows = 2, border_top = brdr(width = 1, color = "#00ff00"))
  txt <- render_typ(spec)
  expect_match(txt, "stroke: (top: 1pt + rgb(\"#00ff00\")", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Empty states
# ---------------------------------------------------------------------

test_that("zero-row data renders the empty-state message as a body row", {
  spec <- tabular(
    data.frame(v = character(0)),
    titles = "Empty",
    footnotes = "Note."
  ) |>
    define_cols(v, label = "V")
  txt <- render_typ(spec)
  expect_match(txt, "No data available to report", fixed = TRUE)
  expect_match(txt, "Empty", fixed = TRUE)
  expect_match(txt, "Note.", fixed = TRUE)
})

test_that(".render_typst_empty handles a zero-page grid", {
  grid <- tabular:::tabular_grid(
    pages = list(),
    metadata = list(titles_ast = list(), footnotes_ast = list())
  )
  lines <- tabular:::.render_typst_empty(grid)
  expect_match(
    paste(lines, collapse = "\n"),
    "#align(center)[No data available to report]",
    fixed = TRUE
  )
})

# ---------------------------------------------------------------------
# Inline AST + escaping
# ---------------------------------------------------------------------

test_that("inline AST maps every run type to typst markup", {
  ast <- tabular:::.parse_inline(text_md(
    "**b** *i* `c` [l](https://x.io) plain"
  ))
  out <- tabular:::.render_typst_inline(ast)
  expect_match(out, "#text(weight: \"bold\")[b]", fixed = TRUE)
  expect_match(out, "#text(style: \"italic\")[i]", fixed = TRUE)
  expect_match(out, "#raw(\"c\")", fixed = TRUE)
  expect_match(out, "#link(\"https://x.io\")[l]", fixed = TRUE)
})

test_that(".typst_escape backslash-escapes every markup special", {
  expect_identical(
    tabular:::.typst_escape("a*b_c#d$e@f<g>h[i]j{k}~l-m+n/o=p`q\\r"),
    "a\\*b\\_c\\#d\\$e\\@f\\<g\\>h\\[i\\]j\\{k\\}\\~l\\-m\\+n\\/o\\=p\\`q\\\\r"
  )
  expect_identical(tabular:::.typst_escape(NULL), "")
  expect_identical(tabular:::.typst_escape(NA_character_), "")
})

test_that(".typst_escape_cell converts newlines and peels footnote markers", {
  expect_identical(
    tabular:::.typst_escape_cell("a\nb", preserve = FALSE),
    "a \\ b"
  )
})

test_that(".typst_escape_str escapes string-literal specials", {
  expect_identical(tabular:::.typst_escape_str('a"b\\c'), "a\\\"b\\\\c")
  expect_identical(tabular:::.typst_escape_str(NULL), "")
})

# ---------------------------------------------------------------------
# Strokes + colours
# ---------------------------------------------------------------------

test_that(".typst_stroke lowers triples to stroke expressions", {
  expect_null(tabular:::.typst_stroke(NULL))
  expect_null(tabular:::.typst_stroke(list(style = "none")))
  expect_identical(
    tabular:::.typst_stroke(list(style = "solid", width = 0.5, color = NULL)),
    "0.5pt"
  )
  expect_identical(
    tabular:::.typst_stroke(
      list(style = "solid", width = 1, color = "#ff0000")
    ),
    "1pt + rgb(\"#ff0000\")"
  )
  expect_identical(
    tabular:::.typst_stroke(
      list(style = "dashed", width = 0.5, color = "#00ff00")
    ),
    "(thickness: 0.5pt, paint: rgb(\"#00ff00\"), dash: \"dashed\")"
  )
  expect_identical(
    tabular:::.typst_stroke(list(style = "double", width = 2, color = NULL)),
    "tabular-double(2pt, black)"
  )
})

test_that(".typst_color resolves hex, named, and invalid colours", {
  expect_identical(tabular:::.typst_color("#A1B2C3"), "rgb(\"#A1B2C3\")")
  expect_identical(tabular:::.typst_color("red"), "rgb(\"#ff0000\")")
  expect_identical(tabular:::.typst_color("not-a-colour"), "black")
})

# ---------------------------------------------------------------------
# Columns / alignment / inset
# ---------------------------------------------------------------------

test_that(".typst_columns emits inch widths and auto fallbacks", {
  cols <- list(
    a = tabular:::.col_spec_class(),
    b = tabular:::.col_spec_class()
  )
  cols$a@width <- 1.25
  expect_identical(
    tabular:::.typst_columns(c("a", "b"), cols),
    "(1.2503in, auto,)"
  )
})

test_that(".typst_cell collapses to bare content with no attributes", {
  expect_identical(tabular:::.typst_cell("x"), "[x]")
  expect_identical(
    tabular:::.typst_cell("x", colspan = 3, fill = "black"),
    "table.cell(colspan: 3, fill: black)[x]"
  )
})

test_that(".typst_cell_fits enforces the engine's fit decision", {
  afm <- tabular:::.resolve_afm_name("mono", bold = FALSE)
  # 6 chars at 10pt Courier = 36pt.
  expect_true(tabular:::.typst_cell_fits("abcdef", 40, afm, 10))
  expect_false(tabular:::.typst_cell_fits("abcdef", 30, afm, 10))
  expect_false(tabular:::.typst_cell_fits("a\nb", 100, afm, 10))
  expect_false(tabular:::.typst_cell_fits("abc", NA_real_, afm, 10))
  expect_false(tabular:::.typst_cell_fits(NA_character_, 40, afm, 10))
})

# ---------------------------------------------------------------------
# Figures
# ---------------------------------------------------------------------

test_that("figure grids render #image sidecars with placement glue", {
  png_stub <- as.raw(c(
    0x89,
    0x50,
    0x4e,
    0x47,
    0x0d,
    0x0a,
    0x1a,
    0x0a,
    0x00,
    0x00,
    0x00,
    0x0d,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x10,
    0x00,
    0x00,
    0x00,
    0x08,
    0x08,
    0x02,
    0x00,
    0x00,
    0x00
  ))
  pg <- list(
    image_bytes = png_stub,
    image_ext = "png",
    draw_w_in = 5,
    draw_h_in = 4,
    titles_ast = list(),
    footnotes_ast = list(),
    place = list(halign = "left", valign = "top")
  )
  block <- tabular:::.typst_figure_image_block(pg, "fig-1.png")
  expect_identical(block[[2L]], "#v(1fr)")
  expect_match(
    block[[1L]],
    "#align(left)[#image(\"fig-1.png\", width: 5in, height: 4in",
    fixed = TRUE
  )
  # bottom / middle variants flip the glue.
  pg$place <- list(halign = "right", valign = "bottom")
  block <- tabular:::.typst_figure_image_block(pg, "fig-1.png")
  expect_identical(block[[1L]], "#v(1fr)")
  pg$place <- list(halign = "center", valign = "middle")
  block <- tabular:::.typst_figure_image_block(pg, "fig-1.png")
  expect_identical(block[[1L]], "#v(1fr)")
  expect_identical(block[[3L]], "#v(1fr)")
})

# ---------------------------------------------------------------------
# Coverage: figure path, subgroup banner, repeat variants, inline runs
# ---------------------------------------------------------------------

test_that("emit(.typ) renders a figure with sidecar, glue, and chrome", {
  skip_if_not_installed("ggplot2")
  fig <- figure(function() plot(1), titles = "Figure 1", footnotes = "fn") |>
    preset(
      pagehead = list(left = "Protocol: X", right = "Page {page} of {npages}")
    )
  f <- withr::local_tempfile(fileext = ".typ")
  suppressMessages(emit(fig, f))
  txt <- paste(readLines(f), collapse = "\n")
  expect_match(txt, "#image(\"", fixed = TRUE)
  expect_match(txt, "#v(1fr)", fixed = TRUE)
  expect_match(txt, "Figure 1", fixed = TRUE)
  expect_match(txt, "fn", fixed = TRUE)
  # The sidecar landed next to the .typ.
  stem <- tools::file_path_sans_ext(basename(f))
  expect_true(
    length(list.files(dirname(f), pattern = paste0(stem, "-fig1"))) == 1L
  )
})

test_that("subgroup banner rides the header block as a spanning cell", {
  spec <- tabular(cdisc_saf_vital) |>
    define_cols(
      label = c(
        visit = "Visit",
        stat_label = "Statistic",
        placebo = "Placebo"
      )
    ) |>
    subgroup(by = "param")
  txt <- render_typ(spec)
  expect_match(txt, "#pagebreak()", fixed = TRUE)
  expect_match(txt, "Diastolic Blood Pressure", fixed = TRUE)
})

test_that("non-repeating titles emit once before the table", {
  spec <- tabular(data.frame(x = 1L), titles = "Once") |>
    paginate(repeat_content = "headers")
  txt <- render_typ(spec)
  # Title block precedes #table( and no title cell rides the header.
  expect_lt(
    regexpr("#text(weight: \"bold\")[Once]", txt, fixed = TRUE)[[1L]],
    regexpr("#table(", txt, fixed = TRUE)[[1L]]
  )
})

test_that("continuation marker appears on continuation panels", {
  spec <- tabular(
    data.frame(a = 1:3, b = 4:6, c = 7:9, d = 10:12),
    titles = "T"
  ) |>
    define_cols(label = c(a = "A", b = "B", c = "C", d = "D")) |>
    define_cols(c(a, b, c, d), width = 3) |>
    paginate(panels = 2, repeat_cols = "a", continuation = "(cont.)")
  txt <- render_typ(spec)
  expect_match(txt, "#text(style: \"italic\")[\\(cont.)]", fixed = TRUE)
})

test_that("inline sup, sub, and unknown runs render", {
  ast <- tabular:::inline_ast(
    runs = list(
      list(type = "sup", children = list(list(type = "plain", text = "a"))),
      list(type = "sub", children = list(list(type = "plain", text = "b"))),
      list(type = "newline")
    )
  )
  out <- tabular:::.render_typst_inline(ast)
  expect_match(out, "#super[a]", fixed = TRUE)
  expect_match(out, "#sub[b]", fixed = TRUE)
  expect_match(out, " \\ ", fixed = TRUE)
  # Unknown run types fall through to their escaped text field.
  expect_identical(
    tabular:::.render_typst_run(list(type = "mystery", text = "c*d")),
    "c\\*d"
  )
})

test_that("alignment keyword helpers cover every branch", {
  expect_identical(tabular:::.typst_halign("center"), "center")
  expect_identical(tabular:::.typst_halign("right"), "right")
  expect_identical(tabular:::.typst_halign("junk"), "left")
  expect_identical(tabular:::.typst_valign("middle"), "horizon")
  expect_identical(tabular:::.typst_valign("bottom"), "bottom")
  expect_identical(tabular:::.typst_valign("junk"), "top")
  expect_identical(tabular:::.typst_halign_letterlike(NULL), "left")
  expect_identical(tabular:::.typst_halign_letterlike("right"), "right")
  expect_identical(tabular:::.typst_halign_letterlike("junk"), "left")
})

test_that(".typst_chrome_stroke falls back to the SSOT rule width", {
  expect_identical(
    tabular:::.typst_chrome_stroke(chrome_style(), "header_top"),
    "0.5pt"
  )
})

test_that(".typst_prelude defaults a missing preset", {
  lines <- tabular:::.typst_prelude(preset = NULL)
  expect_match(paste(lines, collapse = "\n"), "#set page(", fixed = TRUE)
})

test_that(".typst_wrap_text_props passes through non-scalar text", {
  expect_identical(tabular:::.typst_wrap_text_props(1L, NULL), 1L)
  # Chrome-surface font overrides emit one #text() wrapper.
  node <- tabular:::style_node(font_size = 7, font_family = "Inter")
  out <- tabular:::.typst_wrap_text_props("x", node)
  expect_match(out, "#text(size: 7pt, font: (\"Inter\",))[x]", fixed = TRUE)
})

test_that("nested group keys indent the inner group-header rows", {
  df <- data.frame(
    outer = c("A", "A", "B"),
    inner = c("a1", "a2", "b1"),
    lbl = c("r1", "r2", "r3"),
    v = c(1, 2, 3)
  )
  spec <- tabular(df) |>
    define_cols(label = c(lbl = "Row", v = "V")) |>
    row_groups(by = c("outer", "inner"))
  txt <- render_typ(spec)
  # Inner header cell carries the band-depth #pad indent.
  expect_match(txt, "#pad(left: ", fixed = TRUE)
})

test_that(".render_typst_body_rows handles a zero-row matrix", {
  out <- tabular:::.render_typst_body_rows(
    matrix(character(), nrow = 0L, ncol = 2L)
  )
  expect_identical(out$lines, character())
  expect_identical(out$n_rows, 0L)
})

test_that(".typst_escape_cell handles NULL and preserves whitespace runs", {
  expect_identical(tabular:::.typst_escape_cell(NULL), "")
  expect_identical(
    tabular:::.typst_escape_cell("a  b", preserve = TRUE),
    "a~ b"
  )
})

test_that("header background and padding reach the column-label cells", {
  # The band spanner cells already carry `fill:`; the column-label row
  # dropped both the header surface background and its padding, so
  # `preset(colors = list(header = ...))` / `padding = list(header = ...)`
  # (and the equivalent style(part = "header")) were silent no-ops
  # on typst while RTF / HTML / LaTeX / DOCX honoured them.
  spec <- tabular(data.frame(v = "1")) |>
    define_cols(v, label = "V") |>
    preset(
      colors = list(header = c(background = "#dddddd")),
      padding = list(header = c(top = 6, bottom = 6))
    )
  txt <- render_typ(spec)
  labels_row <- grep(
    "[#text(weight: \"bold\")[V]]",
    strsplit(txt, "\n")[[1L]],
    fixed = TRUE
  )
  expect_length(labels_row, 1L)
  row <- strsplit(txt, "\n")[[1L]][labels_row]
  expect_match(row, "fill: rgb(\"#dddddd\")", fixed = TRUE)
  expect_match(row, "inset: (top: 6.5pt, bottom: 6.5pt)", fixed = TRUE)
})

test_that(".typst_cell_inset is silent for non-nodes and all-silent nodes", {
  # Contract: NULL (inherit the table-level inset) unless a padding side
  # is explicitly set. The non-node guard fires only for internal
  # callers that pass a bare value; the all-silent guard is the default
  # header/body cell path.
  expect_null(tabular:::.typst_cell_inset(42))
  expect_null(tabular:::.typst_cell_inset(tabular:::style_node()))
  expect_identical(
    tabular:::.typst_cell_inset(
      tabular:::style_node(padding_top = 6, padding_left = 3)
    ),
    "(top: 6pt, left: 3pt)"
  )
})

test_that("preset(whitespace = 'collapse') folds 2+ space runs in body cells", {
  # The no-wrap hardening rewrites every remaining space to `~` before
  # typst's native markup folding can collapse a run, so the collapse
  # must happen at the escape chokepoint — otherwise "collapse" was a
  # silent no-op on typst while RTF / HTML / LaTeX / MD all honoured it.
  expect_identical(
    tabular:::.typst_escape_cell("a  spaced  cell", preserve = FALSE),
    "a spaced cell"
  )
  spec <- tabular(data.frame(lbl = c("a  spaced  cell", "b"))) |>
    define_cols(lbl, label = "L") |>
    preset(whitespace = "collapse")
  txt <- render_typ(spec)
  expect_match(txt, "a~spaced~cell", fixed = TRUE)
  expect_no_match(txt, "a~~spaced~~cell", fixed = TRUE)
})

test_that("the rule between body rows is on every row but the first", {
  spec <- tabular(data.frame(v = c("a", "b", "c"))) |>
    define_cols(v, label = "V") |>
    preset(rules = list(rowrule = brdr("thin")))
  txt <- render_typ(spec)
  # Each cell carries it, so no line of the whole table is needed.
  row <- "table.cell(stroke: (top: 0.5pt + rgb(\"#212529\")"
  expect_no_match(txt, paste0(row, "))[a]"), fixed = TRUE)
  # The row is higher by the rule, as in Word.
  inset <- "), inset: (top: 0.5pt, bottom: 0pt))[b]"
  expect_match(txt, paste0(row, inset), fixed = TRUE)
  expect_match(txt, paste0(row, ", bottom: "), fixed = TRUE)
})

test_that("outer frame edges emit table-level vlines", {
  spec <- tabular(data.frame(v = c("a", "b"))) |>
    define_cols(v, label = "V") |>
    preset(rules = "frame")
  txt <- render_typ(spec)
  expect_match(txt, "table.vline(x: 0,", fixed = TRUE)
  expect_match(txt, "table.vline(x: 1,", fixed = TRUE)
})

# ---------------------------------------------------------------------
# Body-anchored page bands, page-centred table, keep-with-next
# ---------------------------------------------------------------------

test_that("page bands anchor to the body edges, not fixed page positions", {
  spec <- tabular(data.frame(x = 1L)) |>
    preset(
      pagehead = list(left = "Protocol: ABC-123"),
      pagefoot = list(left = "Program: t_demo.R")
    )
  txt <- render_typ(spec)
  # RTF/DOCX/LaTeX parity (font 10, line pitch 12): the header band's
  # bottom edge sits exactly ON the top-margin line (ascent = 0) and
  # the footer's first baseline one line under the bottom-margin line
  # (descent = 0.3 of a line, less the rule = 2.9pt), instead of typst's margin-proportional
  # default.
  expect_match(txt, "header-ascent: 0pt,", fixed = TRUE)
  expect_match(txt, "footer-descent: 2.9pt,", fixed = TRUE)
  # The header bottom-aligns in the top margin (rows grow upward from
  # the body edge); the footer top-aligns (rows grow downward).
  expect_match(txt, "#align(bottom)[", fixed = TRUE)
  expect_match(txt, "#align(top)[", fixed = TRUE)
})

test_that("no page bands -> no ascent/descent overrides", {
  txt <- render_typ(tabular(data.frame(x = 1L)))
  expect_no_match(txt, "header-ascent", fixed = TRUE)
  expect_no_match(txt, "footer-descent", fixed = TRUE)
})

test_that("the table centres on the page like the other backends", {
  txt <- render_typ(tabular(data.frame(x = 1L)))
  expect_match(txt, "#align(center)[\n", fixed = TRUE)
})

test_that("paginate(keep_together) emits unbreakable rowspans in a hidden 0pt column", {
  spec <- tabular(cdisc_saf_vital) |>
    define_cols(
      label = c(
        stat_label = "Statistic",
        placebo = "Placebo",
        drug_50 = "Drug 50",
        drug_100 = "Drug 100"
      )
    ) |>
    define_cols(paramcd, visible = FALSE) |>
    row_groups(by = c("param", "visit"), display = "section") |>
    paginate(keep_together = "visit")
  txt <- render_typ(spec)
  expect_match(txt, "columns: (0pt, ", fixed = TRUE)
  expect_match(txt, "table.cell(rowspan: ", fixed = TRUE)
  expect_match(txt, "breakable: false", fixed = TRUE)
})

test_that("keep-free tables emit no hidden keep column", {
  txt <- render_typ(tabular(data.frame(x = 1:3)))
  expect_no_match(txt, "columns: (0pt", fixed = TRUE)
  expect_no_match(txt, "rowspan", fixed = TRUE)
})

test_that(".typst_keep_leads maps the keep mask to rowspan lead cells", {
  leads <- tabular:::.typst_keep_leads(
    c(TRUE, TRUE, FALSE, FALSE, TRUE),
    5L
  )
  expect_identical(
    leads,
    c(
      "table.cell(rowspan: 3, breakable: false)[], ",
      "",
      "",
      "[], ",
      # A trailing TRUE has no next row to glue to -> solo.
      "[], "
    )
  )
  # NULL / all-FALSE masks mean no hidden column: every lead empty.
  expect_identical(tabular:::.typst_keep_leads(NULL, 3L), rep("", 3L))
  expect_identical(
    tabular:::.typst_keep_leads(c(FALSE, FALSE), 2L),
    rep("", 2L)
  )
})

test_that("outer frame vlines shift right of the hidden keep column", {
  spec <- tabular(cdisc_saf_vital) |>
    define_cols(
      label = c(
        stat_label = "Statistic",
        placebo = "Placebo",
        drug_50 = "Drug 50",
        drug_100 = "Drug 100"
      )
    ) |>
    define_cols(paramcd, visible = FALSE) |>
    row_groups(by = c("param", "visit"), display = "section") |>
    paginate(keep_together = "visit") |>
    preset(rules = "frame")
  txt <- render_typ(spec)
  # 4 visible columns + the hidden keep column: outer edges at x = 1
  # and x = 5, never x = 0 (the hidden track's outer boundary).
  expect_match(txt, "table.vline(x: 1,", fixed = TRUE)
  expect_match(txt, "table.vline(x: 5,", fixed = TRUE)
  expect_no_match(txt, "table.vline(x: 0,", fixed = TRUE)
})


# ---------------------------------------------------------------------
# Decimal padding lowering (old-typst NBSP edge trim / lexer collapse)
# ---------------------------------------------------------------------

test_that(".typst_split_edge_pad splits edge NBSP decimal padding (#47)", {
  nb <- "\u00a0"
  p <- tabular:::.typst_split_edge_pad(paste0(nb, "8 (", nb, "9.3)", nb, nb))
  expect_identical(p$lead, 1L)
  expect_identical(p$trail, 2L)
  expect_identical(p$body, paste0("8 (", nb, "9.3)"))
  # No padding: zero counts, body untouched.
  q <- tabular:::.typst_split_edge_pad("78 (90.7)")
  expect_identical(q$lead, 0L)
  expect_identical(q$trail, 0L)
  expect_identical(q$body, "78 (90.7)")
  # NA-safe: an NA cell carries no padding.
  r <- tabular:::.typst_split_edge_pad(NA_character_)
  expect_identical(r$lead, 0L)
  expect_identical(r$trail, 0L)
})

test_that(".typst_escape_cell lowers interior NBSP to the ~ shorthand (#47)", {
  nb <- "\u00a0"
  # Typst's lexer treats a literal U+00A0 run in markup as source
  # whitespace and collapses it; the ~ shorthand never collapses.
  expect_identical(
    tabular:::.typst_escape_cell(paste0("52", nb, nb, ",", nb, "89")),
    "52~~,~89"
  )
})

test_that("decimal cells emit inset padding, never edge NBSP (#47)", {
  spec <- tabular(cdisc_saf_demo) |>
    define_cols(
      label = c(
        variable = "Characteristic",
        stat_label = "Statistic",
        placebo = "Placebo\nN=86",
        Total = "Total\nN=254"
      )
    ) |>
    define_cols(c(placebo, Total), align = "decimal") |>
    row_groups(by = "variable")
  txt <- render_typ(spec)
  # No literal U+00A0 anywhere: edges become per-cell inset padding,
  # interior gaps become the ~ shorthand.
  expect_no_match(txt, "\u00a0", fixed = TRUE)
  # A padded cell rides table.cell(inset: ...) with a left offset above
  # the 5.4pt base (lead pad) on the 8 (9.3) style rows.
  expect_match(txt, "table.cell(inset: (left: ", fixed = TRUE)
  # Interior decimal gap 8~( 9.3): tilde between digits, not raw bytes.
  expect_match(txt, "8~(~9.3)", fixed = TRUE)
})

test_that("a Typst column is never narrower than its measured width", {
  spec <- tabular(data.frame(a = "0.004")) |>
    define_cols(a, label = "p-value", align = "center")
  f <- withr::local_tempfile(fileext = ".typ")
  emit(spec, f)
  # 7 characters of 0.6001em (Courier New) at 10pt, and 10.8pt of padding.
  line <- grep("columns:", readLines(f), value = TRUE)
  width <- as.numeric(sub(".*\\(([0-9.]+)in.*", "\\1", line))
  expect_gt(width * 72, 7 * 10 * 1229 / 2048 + 10.8)

  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst binary")
  pdf <- withr::local_tempfile(fileext = ".pdf")
  emit(spec, pdf, format = "typst")
  expect_true("p-value" %in% pdftools::pdf_data(pdf)[[1L]]$text)
})

test_that("a Typst spanner keeps its bottom padding above its rule", {
  spec <- tabular(data.frame(s = "x", a = "1", b = "2")) |>
    spanners(Active = c("a", "b"))
  expect_match(render_typ(spec), "[Active]] #v(3pt) #line(", fixed = TRUE)
  own <- style(
    spec,
    rows = "Active",
    part = "spanner",
    padding = c(bottom = 7)
  )
  expect_match(render_typ(own), "[Active]] #v(7pt) #line(", fixed = TRUE)
})

test_that("Typst marks every continued page, and only those", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst binary")
  text <- function(spec) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = "typst")
    pdftools::pdf_text(f)
  }
  d <- data.frame(g = rep(c("A", "B"), each = 50), a = as.character(1:100))
  spec <- tabular(d, titles = "Listing") |>
    subgroup(by = "g") |>
    paginate(continuation = "(cont'd)")
  pages <- text(spec)
  first <- grepl("\\b(1|51)\\b", pages)
  expect_identical(sum(first), 2L)
  expect_gt(length(pages), 3L)
  expect_identical(grepl("(cont'd)", pages, fixed = TRUE), !first)
  # The marker takes no room: the rows break where they did without it.
  bare <- text(subgroup(tabular(d, titles = "Listing"), by = "g"))
  expect_identical(length(bare), length(pages))
  # Without a title it still prints.
  expect_match(
    text(tabular(d) |> paginate(continuation = "(cont'd)"))[[2L]],
    "(cont'd)",
    fixed = TRUE
  )
})

test_that("a long page footer uses the free middle of the line", {
  spec <- tabular(data.frame(a = "1"))
  path <- "/a/long/program/path/that/needs/more/than/a/third/of/the/line.R"
  typ <- render_typ(preset(spec, pagefoot = list(left = path, right = "x")))
  expect_match(typ, "columns: (1fr, auto, auto),", fixed = TRUE)
  # A filled middle slot stays centred on the page.
  typ <- render_typ(preset(spec, pagefoot = list(left = "a", center = "b")))
  expect_match(typ, "columns: (1fr, 1fr, 1fr),", fixed = TRUE)
})

test_that("a word kept whole sits on the same line as its neighbours in Typst", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  spec <- tabular(
    data.frame(a = "aged 65-80 years", b = "1"),
    titles = "Table 14-2.01",
    footnotes = "Uses a one-way model."
  ) |>
    preset(
      pagehead = list(left = "Protocol ABC-123"),
      pagefoot = list(left = "Program t-14.R")
    )
  f <- withr::local_tempfile(fileext = ".pdf")
  emit(spec, f, format = "typst")
  words <- pdftools::pdf_data(f)[[1L]]
  y <- function(w) {
    expect_equal(sum(words$text == w), 1L)
    words$y[words$text == w]
  }
  expect_identical(y("14-2.01"), y("Table"))
  expect_identical(y("65-80"), y("aged"))
  expect_identical(y("one-way"), y("Uses"))
  expect_identical(y("ABC-123"), y("Protocol"))
  expect_identical(y("t-14.R"), y("Program"))
})

test_that("the two PDF engines put every line at the same height", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  # The third row is empty in the data itself.
  spec <- tabular(
    data.frame(a = c("one", "two", "", "four"), b = c("1", "2", "", "4")),
    titles = c("Heading", "Second"),
    footnotes = "Note"
  )
  heights <- function(engine) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = engine)
    words <- pdftools::pdf_data(f)[[1L]]
    stats::setNames(words$y, words$text)[
      c("Heading", "Second", "one", "two", "four", "Note")
    ]
  }
  tex <- heights("latex")
  typ <- heights("typst")
  expect_false(anyNA(tex))
  expect_lte(max(abs(tex - typ)), 1)
})

test_that("the two PDF engines break a long subgroup table at the same rows", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  spec <- tabular(
    data.frame(
      g = rep(c("one", "two"), each = 60),
      a = sprintf("r%03d", 1:120),
      b = "1"
    ),
    titles = "Heading"
  ) |>
    define_cols(g, visible = FALSE) |>
    subgroup("g") |>
    paginate(continuation = "(continued)")
  layout <- function(engine) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = engine)
    lapply(pdftools::pdf_data(f), \(w) {
      w <- w[grepl("^r[0-9]{3}$|^Heading$|continued", w$text), ]
      w <- w[order(w$y), ]
      # XeTeX labels the brackets with look-alike characters.
      stats::setNames(w$y, gsub("[^A-Za-z0-9]", "", w$text))
    })
  }
  tex <- layout("latex")
  typ <- layout("typst")
  expect_gt(length(tex), 2L)
  expect_identical(lapply(tex, names), lapply(typ, names))
  expect_lte(max(abs(unlist(tex) - unlist(typ))), 1)
})

test_that("a spanner's own vertical alignment moves its text, not its rule", {
  spec <- tabular(data.frame(a = "1", b = "2", c = "3")) |>
    spanners("One" = c("a", "b"), "Two\nlines" = "c") |>
    style(part = "spanner", valign = "top")
  f <- withr::local_tempfile(fileext = ".typ")
  emit(spec, f)
  one <- grep("[One]", readLines(f), value = TRUE, fixed = TRUE)
  expect_match(one, "align: center + top", fixed = TRUE)
  expect_match(one, "#place(bottom + left, line(", fixed = TRUE)
})

test_that("the two PDF engines agree on header, footer, panels and spaces", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  spec <- tabular(
    data.frame(
      id = c("one", "two"),
      a = c("11 (2.5%)", "7       "),
      b = c("33", "44")
    ),
    titles = "Heading"
  ) |>
    define_cols(label = c(a = "Wide\nlabel", b = "Other")) |>
    define_cols(a, align = "right") |>
    paginate(panels = 2, repeat_cols = "id", continuation = "(continued)") |>
    preset(pagefoot = list(left = c("Program", "Second")))
  words <- function(engine) {
    f <- withr::local_tempfile(fileext = ".pdf")
    emit(spec, f, format = engine)
    pages <- pdftools::pdf_data(f)
    expect_length(pages, 2L)
    out <- do.call(rbind, Map(cbind, page = seq_along(pages), pages))
    out$text <- gsub("[^A-Za-z0-9.%]", "", out$text)
    out[order(out$page, out$text), c("page", "text", "x", "y")]
  }
  tex <- words("latex")
  typ <- words("typst")
  expect_identical(tex$text, typ$text)
  expect_lte(max(abs(tex$y - typ$y)), 1)
  expect_lte(max(abs(tex$x - typ$x)), 1)
  # The footer starts where the body ends, 1in above the page's edge.
  expect_gte(typ$y[typ$text == "Program"][[1L]], 612 - 72)
})

test_that("row heights and header alignment match in both PDF engines", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  skip_if_not(nzchar(Sys.which("xelatex")), "no xelatex")
  y <- function(spec, engine) {
    f <- withr::local_tempfile(fileext = ".pdf")
    suppressMessages(emit(spec, f, format = engine))
    p <- pdftools::pdf_data(f)[[1L]]
    p <- p[order(p$text, p$y), ]
    stats::setNames(p$y, p$text)
  }
  same <- function(spec) {
    tex <- y(spec, "latex")
    typ <- y(spec, "typst")
    expect_identical(names(tex), names(typ))
    expect_lte(max(abs(tex - typ)), 1)
    invisible(typ)
  }
  df <- data.frame(g = c("A", "A", "B"), x = c("one", "two", "three"))

  # Larger text makes its rows taller.
  same(
    tabular(df, footnotes = "Note") |>
      style(font_size = 18)
  )
  # A label set to the top of its row starts beside the first line.
  top <- same(
    tabular(df) |>
      define_cols(label = c(g = "Group", x = "First\nsecond")) |>
      style(cols = g, part = "header", valign = "top")
  )
  expect_equal(top[["Group"]], top[["First"]])
  # In the body, a value set to the bottom sits beside the last line.
  low <- same(
    tabular(data.frame(a = "top", b = "low", x = "First\nsecond")) |>
      style(cols = b, valign = "bottom")
  )
  expect_equal(low[["low"]], low[["second"]])
  # A gap before the last row is not repeated under it.
  gap <- same(
    tabular(df, footnotes = "Note") |>
      row_groups("g", display = "collapse", skip = "g")
  )
  expect_lt(gap[["Note"]] - gap[["three"]], 20)
})

test_that("a row stays on one page unless it is taller than a page", {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if(is.null(tabular:::.typst_bin()), "no typst")
  pages <- function(tall, before) {
    lines <- paste0("w", seq_len(tall), "w")
    df <- data.frame(a = c(rep("x", before), paste(lines, collapse = "\n")))
    f <- withr::local_tempfile(fileext = ".pdf")
    suppressMessages(emit(tabular(df), f, format = "typst"))
    list(lines = lines, text = pdftools::pdf_text(f))
  }
  short <- pages(tall = 6, before = 36)
  expect_length(short$text, 2L)
  expect_no_match(short$text[[1L]], "w1w")
  expect_match(short$text[[2L]], "w1w")
  # No line is lost when the row cannot fit on any page.
  long <- pages(tall = 90, before = 3)
  text <- paste(long$text, collapse = " ")
  expect_true(all(vapply(long$lines, grepl, NA, text, fixed = TRUE)))
})

test_that("Typst draws the first row's own top border and full subgroup rules", {
  spec <- tabular(data.frame(p = "Pulse", a = c("one", "two"), b = 1:2)) |>
    subgroup(by = "p") |>
    style(
      part = "subgroup",
      border_bottom = brdr("thin", "solid", "#CC0000")
    ) |>
    style(rows = 1, cols = b, border_top = brdr("thin", "solid", "#0000CC"))
  f <- withr::local_tempfile(fileext = ".typ")
  emit(spec, f)
  typ <- readLines(f)
  # After the header's own rule, which would hide it.
  own <- grep(
    "table.hline(start: 1, end: 2, stroke: 0.5pt + rgb(\"#0000CC\"))",
    typ,
    fixed = TRUE
  )
  expect_length(own, 1)
  expect_match(typ[[own - 1L]], "table.hline(stroke:", fixed = TRUE)
  # The rule under the banner runs through the cell margins.
  expect_match(
    paste(typ, collapse = "\n"),
    "outset: (left: 5.4pt, right: 5.4pt)",
    fixed = TRUE
  )
})

test_that("a double border of a cell ends at the edge of the cell", {
  # Typst runs a table line on past its ends by half its width.
  spec <- tabular(data.frame(a = "1", b = "2")) |>
    style(cols = b, border_left = brdr("medium", "double", "navy")) |>
    style(cols = b, padding = c(left = 9))
  out <- withr::local_tempfile(fileext = ".typ")
  emit(spec, out)
  lines <- readLines(out)
  row <- grep("inside: tabular-inset", lines, value = TRUE, fixed = TRUE)
  expect_length(row, 1L)
  # Drawn in the cell, across the cell's own padding.
  expect_match(
    row,
    paste0(
      "[#tabular-double-edge(\"left\", 1pt, rgb(\"#000080\"), ",
      "tabular-inset, (left: 9pt));2]"
    ),
    fixed = TRUE
  )
  expect_match(lines, "^#let tabular-inset = \\(left: ", all = FALSE)
})

test_that("a double border of a row that may break stays a table line", {
  local_mocked_bindings(.typst_rows_fit_page = function(...) FALSE)
  spec <- tabular(data.frame(a = "1", b = "2")) |>
    style(cols = b, border_left = brdr("medium", "double"))
  out <- withr::local_tempfile(fileext = ".typ")
  emit(spec, out)
  expect_true("#let tabular-inset = none" %in% readLines(out))
})

test_that("a row's own top border is not hidden by the rule between rows", {
  spec <- tabular(data.frame(a = c("x", "y", "z"))) |>
    preset(rules = "grid") |>
    style(rows = 3, border_top = brdr("thick", "solid", "red"))
  out <- withr::local_tempfile(fileext = ".typ")
  emit(spec, out)
  lines <- readLines(out)
  third <- grep("[z]", lines, fixed = TRUE)
  expect_match(lines[[third]], "#FF0000", fixed = TRUE)
  expect_no_match(lines[[third - 1L]], "table.hline", fixed = TRUE)
})

test_that("a bracket or a dot after marked text prints (#85)", {
  skip_on_cran()
  skip_if(is.null(tabular:::.typst_bin()))
  skip_if_not_installed("pdftools")
  marked <- c(
    "*n*(%)",
    "**n**.x",
    "`c`(d)",
    "x^2^(3)",
    "H~2~.f",
    "~~s~~(2)",
    "[a](https://example.org)(b)"
  )
  spec <- Reduce(
    \(spec, text) footnote(spec, text_md(text)),
    marked,
    tabular(data.frame(a = "x"))
  )
  out <- withr::local_tempfile(fileext = ".pdf")
  suppressMessages(emit(spec, out))
  text <- pdftools::pdf_text(out)
  for (want in c("n(%)", "n.x", "c(d)", "x2(3)", "H2.f", "s(2)", "a(b)")) {
    expect_match(gsub("[ \n]", "", text), want, fixed = TRUE)
  }
})

test_that("every page ends with its bottom line with notes on the last page only (#110)", {
  # Typst repeats a line at the end of each page only when it is the last
  # thing in the table, so the notes stand in a table of their own below it.
  spec <- tabular(
    data.frame(term = sprintf("Row %d", 1:70), n = 1:70),
    footnotes = "A note."
  ) |>
    paginate(repeat_content = c("titles", "headers"))
  out <- withr::local_tempfile(fileext = ".typ")
  emit(spec, out)
  lines <- readLines(out)
  end <- max(grep("table.hline(", lines, fixed = TRUE))
  expect_identical(lines[[end + 1L]], ")")
  expect_match(lines[[end + 2L]], "#block(above: 0pt)[#table(", fixed = TRUE)
  expect_gt(grep("A note.", lines, fixed = TRUE), end)
})
