# Too slow for the time limit on CRAN; GitHub checks it on every change.
skip_on_cran()

# chrome_style() — parallel sidecar for non-body styling decisions.
#
# Phase 1 scope: chrome_style$borders is populated from
# preset@borders by engine_chrome_borders(); chrome_style$surfaces
# stays at default no-op style_nodes (Phase 2 reserved).

test_that("chrome_style() returns a list with borders + surfaces slots", {
  cs <- tabular:::chrome_style()
  expect_type(cs, "list")
  expect_named(cs, c("borders", "surfaces"))
})

test_that("chrome_style()$borders carries every chrome region key with NULL default", {
  cs <- tabular:::chrome_style()
  expect_named(
    cs$borders,
    c(
      "pagehead_bottom",
      "title_top",
      "title_bottom",
      "header_top",
      "header_bottom",
      "header_between",
      "subgroup_top",
      "subgroup_bottom",
      "footer_top",
      "footer_bottom",
      "pagefoot_top"
    )
  )
  expect_true(all(vapply(cs$borders, is.null, logical(1L))))
})

test_that("chrome_style()$surfaces carries every chrome surface key; page bands are slot-keyed", {
  cs <- tabular:::chrome_style()
  expect_named(
    cs$surfaces,
    c("pagehead", "title", "header", "subgroup", "footer", "pagefoot")
  )
  # Flat surfaces are a single default style_node.
  for (k in c("title", "header", "subgroup", "footer")) {
    expect_true(is_style_node(cs$surfaces[[k]]))
  }
  # pagehead / pagefoot are slot-keyed (left / center / right), each a
  # default style_node, so `style(part = "pagehead", cols = )` can
  # target one slot.
  for (k in c("pagehead", "pagefoot")) {
    expect_named(cs$surfaces[[k]], c("left", "center", "right"))
    expect_true(all(vapply(cs$surfaces[[k]], is_style_node, logical(1L))))
  }
})

test_that(".chrome_surface_at_slot resolves per-slot and broadcast (slot = NULL) views", {
  cs <- tabular:::chrome_style()
  cs$surfaces$pagehead$center <- S7::set_props(style_node(), bold = TRUE)
  cs$surfaces$pagehead$left <- S7::set_props(style_node(), italic = TRUE)
  expect_true(isTRUE(
    tabular:::.chrome_surface_at_slot(cs, "pagehead", "center")@bold
  ))
  expect_true(is.na(
    tabular:::.chrome_surface_at_slot(cs, "pagehead", "right")@bold
  ))
  # slot = NULL merges all three (broadcast view); a flat surface returns
  # its single node regardless of slot.
  merged <- tabular:::.chrome_surface_at_slot(cs, "pagehead", slot = NULL)
  expect_true(isTRUE(merged@bold) && isTRUE(merged@italic))
  expect_true(is_style_node(
    tabular:::.chrome_surface_at_slot(cs, "title", "center")
  ))
  # Legacy `.chrome_surface_at` degrades to the merged view (no crash).
  expect_true(isTRUE(tabular:::.chrome_surface_at(cs, "pagehead")@bold))
})

test_that(".chrome_surface_at(_slot) degrade to a default node on bad / missing input", {
  cs <- tabular:::chrome_style()
  # NULL cs / non-list surfaces -> default node.
  expect_true(is_style_node(tabular:::.chrome_surface_at_slot(
    NULL,
    "pagehead",
    "left"
  )))
  expect_true(is_style_node(tabular:::.chrome_surface_at(NULL, "pagehead")))
  expect_true(is_style_node(
    tabular:::.chrome_surface_at_slot(list(surfaces = 1L), "pagehead", "left")
  ))
  # Missing slot on a slot-keyed surface -> default node.
  expect_true(is_style_node(
    tabular:::.chrome_surface_at_slot(cs, "pagehead", "nope")
  ))
  # Surface value that is neither a style_node nor a slot list -> default.
  weird <- list(surfaces = list(x = 1L))
  expect_true(is_style_node(tabular:::.chrome_surface_at(weird, "x")))
  expect_true(is_style_node(tabular:::.chrome_surface_at_slot(
    weird,
    "x",
    "left"
  )))
})

test_that(".chrome_border_at() returns NULL on missing region or non-list input", {
  cs <- tabular:::chrome_style()
  expect_null(tabular:::.chrome_border_at(cs, "header_bottom"))
  expect_null(tabular:::.chrome_border_at(cs, "nonexistent_region"))
  expect_null(tabular:::.chrome_border_at(NULL, "header_bottom"))
})

test_that(".chrome_surface_at() returns a default style_node on missing surface or non-list input", {
  cs <- tabular:::chrome_style()
  expect_true(is_style_node(tabular:::.chrome_surface_at(cs, "header")))
  expect_true(is_style_node(tabular:::.chrome_surface_at(
    cs,
    "missing_surface"
  )))
  expect_true(is_style_node(tabular:::.chrome_surface_at(NULL, "header")))
})

# ---------------------------------------------------------------------
# engine_chrome_borders() — preset@borders -> chrome_style$borders
# ---------------------------------------------------------------------

test_that("engine_chrome_borders() injects the booktabs chrome defaults", {
  # The booktabs baseline drives the header (top / bottom) chrome rules
  # even with no user `rules` knob. `footer_top` (footnoterule) is OFF
  # by default: the body `bottomrule` closes the data->footnote
  # boundary (the two are mutually exclusive). page-band and subgroup
  # regions stay NULL until set.
  spec <- tabular(cdisc_saf_demo)
  cs <- tabular:::engine_chrome_borders(spec)
  expect_false(is.null(cs$borders$header_top))
  expect_false(is.null(cs$borders$header_bottom))
  expect_null(cs$borders$footer_top)
  expect_null(cs$borders$pagehead_bottom)
  expect_null(cs$borders$subgroup_bottom)
})

test_that("rules knob targets each header / footnote chrome region distinctly", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(
      rules = list(
        toprule = brdr(color = "#000000"),
        midrule = brdr(color = "#111111"),
        spanrule = brdr(color = "#222222"),
        footnoterule = brdr(color = "#333333")
      )
    )
  cs <- tabular:::engine_chrome_borders(spec)
  expect_equal(cs$borders$header_top$color, "#000000")
  expect_equal(cs$borders$header_bottom$color, "#111111")
  expect_equal(cs$borders$header_between$color, "#222222")
  expect_equal(cs$borders$footer_top$color, "#333333")
})

test_that("style(cells_subgroup_labels) sets the subgroup chrome border", {
  spec <- tabular(cdisc_saf_demo) |>
    style(
      part = "subgroup",
      border_bottom = brdr(width = 0.75, color = "#cc0000")
    )
  cs <- tabular:::engine_chrome_borders(spec)
  expect_equal(cs$borders$subgroup_bottom$color, "#cc0000")
  expect_equal(cs$borders$subgroup_bottom$width, 0.75)
})

test_that("rules knob honours the 'none' explicit-clear sentinel on midrule", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(rules = list(midrule = "none"))
  cs <- tabular:::engine_chrome_borders(spec)
  expect_equal(cs$borders$header_bottom$style, "none")
})

# ---------------------------------------------------------------------
# as_grid() exposes chrome_style on @metadata
# ---------------------------------------------------------------------

test_that("as_grid() puts chrome_style on grid@metadata", {
  spec <- tabular(cdisc_saf_demo) |>
    preset(rules = list(midrule = brdr(width = 1, color = "#000000")))
  grid <- suppressWarnings(as_grid(spec)) # incidental overflow warn
  cs <- grid@metadata$chrome_style
  expect_type(cs, "list")
  expect_named(cs, c("borders", "surfaces", "lines", "header"))
  expect_equal(cs$borders$header_bottom$width, 1)
})

# ---- One style per header cell -----------------------------------------

header_spec <- function() {
  tibble::tribble(
    ~stat  , ~a  , ~b  , ~c  ,
    "n"    , "1" , "2" , "3" ,
    "Mean" , "4" , "5" , "6"
  ) |>
    tabular() |>
    define_cols(stat, label = "Stat") |>
    spanners("Active" = c("a", "b"))
}
emit_text <- function(spec, ext) {
  f <- withr::local_tempfile(fileext = paste0(".", ext))
  suppressMessages(emit(spec, f))
  if (ext == "docx") {
    dir <- withr::local_tempdir()
    utils::unzip(f, exdir = dir)
    # The page bands live in parts of their own.
    parts <- "^(document|header\\d*|footer\\d*)[.]xml$"
    f <- list.files(file.path(dir, "word"), parts, full.names = TRUE)
  }
  lines <- lapply(f, readLines, warn = FALSE, encoding = "UTF-8")
  paste(unlist(lines), collapse = "\n")
}
# Fill of every header cell, "" where unset: rows of bands, then labels.
header_fills <- function(spec) {
  grid <- as_grid(spec)@metadata$chrome_style$header
  out <- vapply(as.list(grid), \(node) node@background, character(1L))
  matrix(out, nrow(grid), dimnames = list(NULL, colnames(grid)))
}
fill <- "#ABCDEF"

test_that("a header style reaches the cells it names and no others", {
  filled <- function(...) {
    x <- !is.na(header_fills(style(
      header_spec(),
      ...,
      part = "header",
      background = fill
    )))
    list(bands = names(which(x[1, ])), labels = names(which(x[2, ])))
  }
  expect_identical(filled(cols = "c"), list(bands = "c", labels = "c"))
  # Half of a spanner is not styled; all of it is.
  expect_identical(
    filled(cols = "a"),
    list(bands = character(), labels = "a")
  )
  expect_identical(
    filled(cols = c("a", "b")),
    list(bands = c("a", "b"), labels = c("a", "b"))
  )
  expect_identical(
    filled(rows = 1),
    list(bands = character(), labels = c("stat", "a", "b", "c"))
  )
  # The cells beside the spanners belong to the header, not to a spanner.
  expect_identical(
    filled(),
    list(bands = c("stat", "a", "b", "c"), labels = c("stat", "a", "b", "c"))
  )
})

test_that("a style for one header does not become the header's own style", {
  surface <- function(...) {
    spec <- style(header_spec(), ..., part = "header", color = fill)
    as_grid(spec)@metadata$chrome_style$surfaces$header@color
  }
  expect_identical(surface(cols = "c"), NA_character_)
  expect_identical(surface(rows = 1), NA_character_)
  expect_identical(surface(), fill)
})

test_that("a hidden column does not stop a spanner from being styled", {
  spec <- header_spec() |>
    define_cols(b, visible = FALSE) |>
    style(cols = a, part = "header", background = fill)
  expect_identical(header_fills(spec)[[1, "a"]], fill)
})

test_that("every writer paints one header cell for one styled label", {
  spec <- style(
    header_spec(),
    rows = 1,
    cols = c,
    part = "header",
    background = fill
  )
  # Each format's mark for a filled cell, counted once.
  marks <- c(
    html = "background-color: #ABCDEF",
    rtf = "\\clcbpat1",
    tex = "bg=tabularfillABCDEF",
    typ = 'fill: rgb("#ABCDEF")',
    docx = 'w:fill="ABCDEF"'
  )
  for (ext in names(marks)) {
    hits <- gregexpr(marks[[ext]], emit_text(spec, ext), fixed = TRUE)[[1L]]
    expect_identical(sum(hits > 0L), 1L, info = ext)
  }
})

test_that("a style aimed at one header beats the column's own alignment", {
  align <- function(..., col = NULL) {
    spec <- header_spec() |> style(..., part = "header", align = "right")
    cs <- as_grid(spec)@metadata$chrome_style
    tabular:::.header_label_align(cs, "a", col, "halign", "left")
  }
  own <- tabular:::.col_spec_class(align = "center")
  expect_identical(align(cols = "a", col = own), "right")
  expect_identical(align(col = own), "center")
  expect_identical(align(), "right")
  expect_identical(align(cols = "c"), "left")
})

test_that("one header cell can carry its own border", {
  spec <- style(
    header_spec(),
    rows = 1,
    cols = c,
    part = "header",
    border_left = brdr(width = 1.5, color = "#ABCDEF")
  )
  expect_match(
    emit_text(spec, "rtf"),
    "\\clbrdrl\\brdrs\\brdrw30",
    fixed = TRUE
  )
  expect_match(emit_text(spec, "typ"), "left: 1.5pt", fixed = TRUE)
  expect_match(
    emit_text(spec, "docx"),
    '<w:left [^>]*w:color="ABCDEF"',
    perl = TRUE
  )
  expect_match(emit_text(spec, "html"), "border-left: 1.5pt", fixed = TRUE)
})

test_that("a styled header survives the (N = x) labels of a subgroup", {
  df <- tibble::tribble(
    ~sex , ~stat , ~a  , ~b  ,
    "F"  , "n"   , "1" , "2" ,
    "M"  , "n"   , "3" , "4"
  )
  n <- tibble::tribble(
    ~sex , ~a , ~b ,
    "F"  , 5L , 6L ,
    "M"  , 7L , 8L
  )
  spec <- tabular(df) |>
    subgroup("sex", big_n = n) |>
    style(rows = 1, cols = a, part = "header", background = fill)
  out <- emit_text(spec, "rtf")
  hits <- gregexpr("\\clcbpat1", out, fixed = TRUE)[[1L]]
  expect_identical(sum(hits > 0L), 2L)
})

# ---- Padding of one body cell -------------------------------------------

test_that("padding one cell leaves its neighbours alone in every writer", {
  spec <- style(header_spec(), rows = 1, cols = c, padding = c(left = 21))
  # 21pt, or what it adds to the table's own 5.4pt in LaTeX.
  marks <- c(
    html = "padding-left: 21pt",
    rtf = "\\clpadt420",
    tex = "\\advance\\leftskip by 15.6bp",
    typ = "left: 21pt",
    docx = 'w:w="420"'
  )
  for (ext in names(marks)) {
    hits <- gregexpr(marks[[ext]], emit_text(spec, ext), fixed = TRUE)[[1L]]
    expect_identical(sum(hits > 0L), 1L, info = ext)
  }
})

test_that("a LaTeX fill covers the cell, a blank row and a group row", {
  df <- tibble::tribble(
    ~grp , ~stat  , ~a  ,
    "G1" , "n"    , "1" ,
    "G1" , "Mean" , "2" ,
    "G2" , "n"    , "3" ,
    "G2" , "Mean" , "4"
  )
  render <- function(rows) {
    tabular(df[rows, ]) |>
      row_groups(by = "grp") |>
      style(part = "group", background = fill) |>
      preset(stripe = fill) |>
      emit_text("tex")
  }
  tex <- render(1:4)
  expect_match(
    tex,
    "\\definecolor{tabularfillABCDEF}{HTML}{ABCDEF}",
    fixed = TRUE
  )
  expect_match(
    tex,
    "\\\\SetCell\\[c=2\\]\\{l,wd=[0-9.]+in,bg=tabularfillABCDEF\\} "
  )
  # Groups of one row have no heading, so a blank row parts them.
  expect_match(
    render(c(1, 3)),
    "\\SetCell{bg=tabularfillABCDEF}  & \\SetCell{bg=tabularfillABCDEF}",
    fixed = TRUE
  )
  expect_no_match(tex, "\\colorbox", fixed = TRUE)
})

# ---- Rules of single cells in LaTeX -------------------------------------

test_that("LaTeX draws the borders of a single cell", {
  own <- brdr(width = 1.5, color = "#ABCDEF")
  spec <- header_spec() |>
    style(rows = 1, cols = c, part = "header", border_left = own) |>
    style(rows = "Active", part = "spanner", border_bottom = own) |>
    style(rows = 2, cols = c(a, b), border_top = own, border_right = own)
  tex <- emit_text(spec, "tex")
  rule <- "{1.5pt, solid, fg=tabularruleABCDEF"
  expect_match(tex, "\\definecolor{tabularruleABCDEF}", fixed = TRUE)
  # Rows: 1 spanner, 2 labels, 3-4 body. Columns: stat, a, b, c.
  expect_match(tex, paste0("vline{4}={2}", rule, "}"), fixed = TRUE)
  expect_match(
    tex,
    paste0("hline{2}={2,3}", rule, ", leftpos=1"),
    fixed = TRUE
  )
  expect_match(tex, paste0("hline{4}={2,3}", rule, "}"), fixed = TRUE)
  expect_match(tex, paste0("vline{3}={4}", rule, "}"), fixed = TRUE)
  expect_match(tex, paste0("vline{4}={4}", rule, "}"), fixed = TRUE)
})

test_that("LaTeX repeats no table rule as a cell rule, and clears one", {
  rules <- function(spec) {
    tex <- emit_text(spec, "tex")
    regmatches(tex, gregexpr("[hv]line\\{\\d+\\}=\\{\\d+(,\\d+)*\\}", tex))[[
      1
    ]]
  }
  grid <- preset(header_spec(), rules = "grid")
  expect_identical(rules(grid), character())
  none <- style(grid, rows = 1, cols = a, border_right = "none")
  expect_identical(rules(none), character())
  expect_match(
    emit_text(
      style(
        header_spec(),
        rows = 1,
        cols = c,
        part = "header",
        border_bottom = "none"
      ),
      "tex"
    ),
    "hline{3}={4}{0pt",
    fixed = TRUE
  )
})

test_that("a ruled cell beside a blank row keeps that row", {
  df <- tibble::tribble(
    ~grp , ~a  ,
    "G1" , "1" ,
    "G2" , "2"
  )
  spec <- tabular(df) |> row_groups(by = "grp")
  gap <- ", solid, white}"
  expect_match(emit_text(spec, "tex"), gap, fixed = TRUE)
  ruled <- style(spec, rows = 2, cols = a, border_top = brdr())
  expect_no_match(emit_text(ruled, "tex"), gap, fixed = TRUE)
})

test_that("RTF rules keep the colour and the setting they were given", {
  own <- function(hex) brdr(width = 1.5, color = hex)
  spec <- header_spec() |>
    preset(
      rules = list(
        toprule = own("#110000"),
        spanrule = own("#220000"),
        midrule = own("#330000"),
        footnoterule = own("#440000")
      )
    ) |>
    style(part = "table", border_left = own("#550000")) |>
    footnote("Note")
  rtf <- emit_text(spec, "rtf")
  table <- regmatches(rtf, regexpr("colortbl[^}]*", rtf))
  reds <- regmatches(table, gregexpr("(?<=red)\\d+", table, perl = TRUE))[[
    1L
  ]]
  on <- function(side, hex) {
    n <- match(as.character(strtoi(substr(hex, 2, 3), 16L)), reds)
    expect_match(
      rtf,
      paste0(side, "\\brdrs\\brdrw30\\brdrcf", n),
      fixed = TRUE
    )
  }
  on("\\clbrdrt", "#110000")
  on("\\clbrdrb", "#220000")
  on("\\clbrdrb", "#330000")
  on("\\clbrdrt", "#440000")
  on("\\trbrdrl", "#550000")
})

# ---- Every text style on every part, in every writer ---------------------

all_parts <- list(
  body = list(rows = 1, cols = "a"),
  header = list(part = "header", rows = 1, cols = "b"),
  spanner = list(part = "spanner"),
  group = list(part = "group"),
  subgroup = list(part = "subgroup"),
  title = list(part = "title"),
  footnote = list(part = "footnote"),
  pagehead = list(part = "pagehead"),
  pagefoot = list(part = "pagefoot")
)
part_colors <- sprintf("#%02XCDEF", 16L * seq_along(all_parts))
# One spec with every part shown, `property` set on each part in turn.
style_all <- function(property, values = rep(list(TRUE), length(all_parts))) {
  spec <- tibble::tribble(
    ~sex , ~grp , ~stat  , ~a  , ~b  ,
    "F"  , "G1" , "n"    , "1" , "2" ,
    "F"  , "G1" , "Mean" , "3" , "4"
  ) |>
    tabular(titles = "Title", footnotes = "Note") |>
    spanners("Span" = c("a", "b")) |>
    row_groups(by = "grp") |>
    subgroup("sex") |>
    preset(pagehead = list(left = "Head"), pagefoot = list(left = "Foot"))
  for (k in seq_along(all_parts)) {
    if (is.na(values[[k]])) {
      next
    }
    args <- stats::setNames(list(values[[k]]), property)
    spec <- do.call(style, c(list(spec), all_parts[[k]], args))
  }
  spec
}

test_that("colour, highlight and fill reach every part in every writer", {
  rtf <- c(color = "cf", highlight = "chcbpat", background = "(cl)?cbpat")
  for (property in names(rtf)) {
    spec <- style_all(property, part_colors)
    for (ext in c("html", "tex", "typ", "docx")) {
      out <- emit_text(spec, ext)
      found <- vapply(
        sub("#", "", part_colors),
        \(hex) grepl(hex, out, fixed = TRUE),
        logical(1L)
      )
      expect_identical(
        part_colors[!found],
        character(),
        info = paste(property, ext)
      )
    }
    # RTF names a colour by its number, so count the numbers in use.
    out <- emit_text(spec, "rtf")
    used <- regmatches(
      out,
      gregexpr(paste0("\\\\", rtf[[property]], "\\d+"), out)
    )[[1L]]
    expect_gte(length(unique(used)), length(all_parts))
  }
})

test_that("italic, underline and strike reach every part in every writer", {
  marks <- list(
    italic = c(html = "font-style: italic", rtf = "\\i", tex = "\\textit{"),
    underline = c(html = "underline", rtf = "\\ul", tex = "\\underline{"),
    strike = c(html = "line-through", rtf = "\\strike", tex = "\\rlap{")
  )
  marks$italic[c("typ", "docx")] <- c('style: "italic"', "<w:i/>")
  marks$underline[c("typ", "docx")] <- c("#underline[", "<w:u ")
  marks$strike[c("typ", "docx", "md")] <- c("#strike[", "<w:strike/>", "~~")
  marks$italic[["md"]] <- "*"
  count <- function(out, mark) {
    sum(gregexpr(mark, out, fixed = TRUE)[[1L]] > 0L)
  }
  plain <- style_all("bold", rep(list(NA), length(all_parts)))
  for (property in names(marks)) {
    spec <- style_all(property)
    for (ext in names(marks[[property]])) {
      mark <- marks[[property]][[ext]]
      added <- count(emit_text(spec, ext), mark) -
        count(emit_text(plain, ext), mark)
      expect_gte(added, length(all_parts), label = paste(property, ext))
    }
  }
})

test_that("a group heading follows its own alignment", {
  parts <- !startsWith(names(all_parts), "page")
  spec <- style_all("align", ifelse(parts, "right", NA))
  expect_match(
    emit_text(spec, "rtf"),
    "\\\\qr[^\\\\]*\\{\\\\b G1",
    perl = TRUE
  )
  expect_match(
    emit_text(spec, "tex"),
    "\\\\SetCell\\[c=3\\]\\{r,wd=[0-9.]+in\\} \\\\textbf\\{G1\\}"
  )
  expect_match(emit_text(spec, "typ"), "align: right + top", fixed = TRUE)
  expect_match(emit_text(spec, "html"), "text-align: right", fixed = TRUE)
})

test_that("Word turns the bold of a title off", {
  spec <- style(header_spec(), part = "title", bold = FALSE)
  spec@titles <- "Title"
  expect_match(emit_text(spec, "docx"), '<w:b w:val="0"/>', fixed = TRUE)
})

test_that("Markdown keeps blanks outside the marks", {
  mark <- tabular:::.md_emphasize
  on <- style_node(bold = TRUE, italic = TRUE, strike = TRUE)
  expect_identical(
    mark("\u00a012&nbsp; ", on, FALSE),
    "\u00a0***~~12~~***&nbsp; "
  )
  expect_identical(mark("&nbsp;", on, FALSE), "&nbsp;")
  expect_identical(mark(NA_character_, on, FALSE), NA_character_)
  expect_identical(mark("a", style_node(), FALSE), "a")
  expect_identical(mark("a", NULL), "**a**")
})

test_that("group rows, headers and banners take borders in every writer", {
  # A subgroup banner has a line above and below only.
  sides <- list(
    header = c("top", "bottom", "left", "right"),
    group = c("top", "bottom", "left", "right"),
    subgroup = c("top", "bottom")
  )
  for (part in names(sides)) {
    spec <- style_all("bold", rep(list(NA), length(all_parts)))
    colors <- sprintf("#%02XBA98", 16L * seq_along(sides[[part]]))
    for (k in seq_along(colors)) {
      line <- list(brdr(width = 1.5, color = colors[[k]]))
      names(line) <- paste0("border_", sides[[part]][[k]])
      spec <- do.call(
        style,
        c(list(spec), all_parts[[part]], line)
      )
    }
    for (ext in c("html", "tex", "typ", "docx")) {
      out <- emit_text(spec, ext)
      found <- vapply(
        # LaTeX also defines each colour, which is not yet a line.
        sub("#", if (ext == "tex") "fg=tabularrule" else "", colors),
        \(mark) grepl(mark, out, fixed = TRUE),
        logical(1L)
      )
      expect_identical(
        sides[[part]][!found],
        character(),
        info = paste(part, ext)
      )
    }
    out <- emit_text(spec, "rtf")
    used <- regmatches(out, gregexpr("brdrcf\\d+", out))[[1L]]
    table <- strsplit(sub(".*\\\\colortbl;?([^}]*)}.*", "\\1", out), ";")[[
      1L
    ]]
    rgb <- vapply(
      colors,
      \(x) {
        v <- grDevices::col2rgb(x)
        sprintf("\\red%d\\green%d\\blue%d", v[1L], v[2L], v[3L])
      },
      character(1L)
    )
    index <- match(rgb, trimws(table))
    expect_false(anyNA(index), info = part)
    expect_true(all(paste0("brdrcf", index) %in% used), info = part)
  }
})

test_that("group rows, headers and banners take padding in every writer", {
  plain <- style_all("bold", rep(list(NA), length(all_parts)))
  # Twips in RTF and Word, points elsewhere. LaTeX adds to the 5.4pt margin,
  # and so does Typst for the banner, a block inside its cell.
  shown <- c(
    rtf = "\\\\clpadt740",
    docx = "<w:left w:w=\"740\"",
    typ = "inset: \\([^)]*left: 37pt",
    html = "padding-left: 37pt",
    tex = "leftskip by 31.6bp"
  )
  for (part in c("header", "spanner", "group", "subgroup")) {
    spec <- do.call(
      style,
      c(list(plain), all_parts[[part]], list(padding = c(left = 37)))
    )
    want <- shown
    if (part == "subgroup") {
      want[["typ"]] <- "inset: \\(left: 31.6pt"
    }
    for (ext in names(want)) {
      expect_match(emit_text(spec, ext), want[[ext]], info = paste(part, ext))
    }
  }
})

test_that("labels stay above their columns when the body is padded (#104)", {
  demo <- cdisc_saf_demo[1:4, c("variable", "stat_label", "placebo")]
  demo$sex <- "F"
  spec <- tabular(demo) |>
    define_cols(c(stat_label, placebo), align = "left") |>
    spanners(Arms = "placebo") |>
    row_groups("variable") |>
    subgroup("sex", label = "Sex: {sex}")
  # The side paddings of each row that holds the text, one set per text.
  words <- c("Sex: F", "Arms", "stat_label", "Age", "Median")
  wide <- style(spec, padding = c(left = 20, right = 30))

  f <- withr::local_tempfile(fileext = ".docx")
  sides <- function(spec) {
    emit(spec, f)
    xml <- paste(
      readLines(unz(f, "word/document.xml"), warn = FALSE),
      collapse = ""
    )
    cells <- strsplit(xml, "<w:tc>", fixed = TRUE)[[1L]]
    vapply(
      words,
      function(word) {
        cell <- grep(paste0(">", word), cells, value = TRUE)[[1L]]
        cell <- sub(".*<w:tcMar>", "", sub("</w:tcMar>.*", "", cell))
        found <- regmatches(cell, gregexpr("(left|right) w:w=\"\\d+", cell))[[
          1L
        ]]
        paste(gsub("\\D", "", found), collapse = " ")
      },
      ""
    )
  }
  expect_identical(unname(sides(spec)), rep("108 108", 5L))
  expect_identical(unname(sides(wide)), rep("400 600", 5L))
  own <- style(wide, part = "header", padding = c(left = 0))
  expect_identical(
    unname(sides(own)),
    c("400 600", "0 600", "0 600", "400 600", "400 600")
  )

  # In RTF `t` is the left side.
  rtf <- strsplit(emit_text(wide, "rtf"), "\\trowd", fixed = TRUE)[[1L]]
  html <- strsplit(emit_text(wide, "html"), "<tr", fixed = TRUE)[[1L]]
  for (word in words) {
    row <- grep(word, rtf, fixed = TRUE, value = TRUE)[[1L]]
    expect_match(row, "\\clpadt400\\clpadft3", fixed = TRUE, info = word)
    expect_match(row, "\\clpadr600\\clpadfr3", fixed = TRUE, info = word)
    row <- grep(paste0(">", word), html, value = TRUE)[[1L]]
    expect_match(row, "padding-left: 20pt", fixed = TRUE, info = word)
    expect_match(row, "padding-right: 30pt", fixed = TRUE, info = word)
  }

  # The PDF writers give the table's margin to every cell already.
  expect_match(emit_text(wide, "tex"), "leftsep=20bp", fixed = TRUE)
  expect_no_match(
    emit_text(wide, "tex"),
    "leftskip by -?[^ ]*bp.relax[^&]*Sex: F"
  )
  typ <- strsplit(emit_text(wide, "typ"), "\n", fixed = TRUE)[[1L]]
  banner <- grep("Sex: F", typ, fixed = TRUE, value = TRUE)
  expect_no_match(banner, "inset", fixed = TRUE)
})

test_that("a banner's own padding is all of its margin in every format (#104)", {
  spec <- tabular(cdisc_saf_demo[
    1:4,
    c("variable", "stat_label", "placebo")
  ]) |>
    subgroup("variable", label = "{variable}") |>
    style(padding = c(left = 20)) |>
    style(part = "subgroup", padding = c(left = 26))
  expect_match(emit_text(spec, "docx"), "<w:left w:w=\"520\"", fixed = TRUE)
  expect_match(emit_text(spec, "typ"), "inset: (left: 6pt)", fixed = TRUE)
  expect_match(emit_text(spec, "tex"), "leftskip by 6bp", fixed = TRUE)
})

test_that("column rules run through header and blank rows in every format", {
  spec <- tabular(data.frame(
    g = c("A", "B"),
    s = "n",
    a = "1",
    b = "2",
    c = "3"
  )) |>
    spanners(Active = c("a", "b")) |>
    row_groups(by = "g") |>
    preset(rules = list(colrule = brdr("hairline")))
  # Cells with a left rule, row by row: band, labels, A, n, blank, B, n.
  want <- c(2L, 3L, 0L, 3L, 3L, 0L, 3L)

  html <- strsplit(emit_text(spec, "html"), "\n")[[1L]]
  rows <- grep("^<tr", html, value = TRUE)
  expect_identical(
    lengths(regmatches(rows, gregexpr("border-left", rows))),
    want
  )
  expect_match(rows[[5L]], "tabular-blank-row", fixed = TRUE)

  typ <- strsplit(emit_text(spec, "typ"), "\n")[[1L]]
  rows <- grep("\\],$", typ, value = TRUE)
  expect_identical(
    lengths(regmatches(rows, gregexpr("left: 0.25pt", rows, fixed = TRUE))),
    want
  )

  f <- withr::local_tempfile(fileext = ".docx")
  emit(spec, f)
  xml <- readLines(unz(f, "word/document.xml"), warn = FALSE)
  rows <- strsplit(paste(xml, collapse = ""), "<w:tr>|<w:tr ")[[1L]][-1L]
  expect_identical(
    lengths(regmatches(rows, gregexpr("<w:left w:val=\"single\"", rows))),
    want
  )
})

test_that("a spanner style that cannot work says why", {
  spec <- tabular(data.frame(a = "1", b = "2", g = c("x", "y"))) |>
    spanners("Both" = c("a", "b"))
  bad <- function(pattern, ..., of = spec) {
    expect_error(
      as_grid(style(of, part = "spanner", bold = TRUE, ...)),
      pattern,
      class = "tabular_error_input"
    )
  }
  bad("rotate", rotate = 90)
  bad("Neither", rows = "Neither")
  # A column label is not a spanner.
  bad("\"a\"", rows = "a")
  bad("level 2", rows = 2)
  bad("Both", cols = a)
  bad("no spanner", cols = g)
  bad("no spanner", rows = "Both", of = tabular(data.frame(a = "1")))
  expect_error(
    style(spec, part = "spanner", rows = 0, bold = TRUE),
    class = "tabular_error_input"
  )
  expect_snapshot(error = TRUE, {
    as_grid(style(spec, part = "spanner", rows = "Neither", bold = TRUE))
    as_grid(style(spec, part = "spanner", rows = 2, bold = TRUE))
    as_grid(style(spec, part = "spanner", cols = g, bold = TRUE))
  })
})

test_that("each spanner can be reached by label, level or columns", {
  arms <- c("placebo", "drug_50", "drug_100", "Total")
  spec <- tabular(cdisc_saf_demo) |>
    spanners(
      "Study 1" = list("Active" = "placebo", "Control" = "drug_50"),
      "Study 2" = list("Active" = "drug_100", "Control" = "Total")
    )
  # The styled columns of the upper level, the lower level and the labels.
  hit <- function(..., of = spec) {
    x <- header_fills(style(of, part = "spanner", background = fill, ...))
    lapply(seq_len(nrow(x)), \(r) colnames(x)[!is.na(x[r, ])])
  }
  none <- character()
  expect_identical(hit(), list(arms, arms, none))
  expect_identical(hit(rows = "Study 1"), list(arms[1:2], none, none))
  expect_identical(
    hit(rows = c("Study 1", "Study 2")),
    list(arms, none, none)
  )
  # Level 1 is just above the column labels.
  expect_identical(hit(rows = 1), list(none, arms, none))
  expect_identical(hit(rows = 2), list(arms, none, none))
  # Two spanners share the label; `cols` picks one.
  expect_identical(hit(rows = "Active"), list(none, arms[c(1, 3)], none))
  expect_identical(
    hit(rows = "Active", cols = drug_100),
    list(none, arms[[3]], none)
  )
  expect_identical(hit(rows = 1, cols = Total), list(none, arms[[4]], none))
  expect_identical(
    hit(rows = 2, cols = c(drug_100, Total)),
    list(arms[3:4], none, none)
  )
  # A table without spanners has nothing to style, and that is no error.
  expect_identical(hit(of = tabular(cdisc_saf_demo)), list(none))
  # preset() has the same part.
  expect_identical(
    lapply(1:3, \(r) {
      x <- header_fills(preset(
        spec,
        colors = list(spanner = c(background = fill))
      ))
      colnames(x)[!is.na(x[r, ])]
    }),
    list(arms, arms, none)
  )
  # It is not the style of the header as a whole.
  expect_identical(
    as_grid(style(
      spec,
      part = "spanner",
      color = "red"
    ))@metadata$chrome_style$surfaces$header@color,
    NA_character_
  )
})

test_that("a style on one subgroup leaves the other banners alone", {
  html <- withr::local_tempfile(fileext = ".rtf")
  tabular(data.frame(g = c("x", "y"), a = "1")) |>
    subgroup("g") |>
    style(rows = g == "y", part = "subgroup", underline = TRUE) |>
    emit(html)
  lines <- readLines(html)
  banner <- function(text) grep(text, lines, fixed = TRUE, value = TRUE)
  expect_no_match(banner("g: x"), "\\ul", fixed = TRUE)
  expect_match(banner("g: y"), "\\ul", fixed = TRUE)
})

test_that("the column header has room above and below in every format", {
  spec <- tabular(
    data.frame(stat = "n", placebo = "86", drug_50 = "96"),
    footnotes = "Note."
  ) |>
    spanners(Treatment = c("placebo", "drug_50"))
  written <- function(spec, ext) {
    out <- withr::local_tempfile(fileext = paste0(".", ext))
    emit(spec, out)
    if (ext == "docx") {
      dir <- withr::local_tempdir()
      utils::unzip(out, "word/document.xml", exdir = dir)
      out <- file.path(dir, "word", "document.xml")
    }
    paste(readLines(out, warn = FALSE), collapse = "\n")
  }
  room <- c(
    rtf = "\\clpadl60\\clpadfl3",
    tex = "abovesep=3bp,belowsep=3bp",
    typ = "top: 3pt, bottom: 3.5pt",
    html = "padding-top: 3pt",
    docx = "<w:top w:w=\"60\" w:type=\"dxa\"/>"
  )
  plain <- style(spec, part = "header", padding = 0)
  for (ext in names(room)) {
    expect_match(written(spec, ext), room[[ext]], fixed = TRUE, label = ext)
    expect_no_match(
      written(plain, ext),
      room[[ext]],
      fixed = TRUE,
      label = ext
    )
  }
})

test_that("more cell padding in the preset gives the header more room", {
  spec <- tabular(data.frame(a = "1")) |> preset(cell_padding = c(8, 5))
  node <- .header_node(engine_chrome_borders(spec), "a")
  expect_identical(node@padding_top, 8)
  expect_identical(node@padding_bottom, 8)
})

test_that("a finished table keeps the header padding of its source", {
  # `new_tabular()` sets every look itself: no default is added.
  spec <- new_tabular(data.frame(a = "1"))
  node <- .header_node(engine_chrome_borders(spec), "a")
  expect_true(is.na(node@padding_top))
})

test_that("neighbouring spanners with the same label stay apart (#70)", {
  spec <- tabular(cdisc_saf_demo) |>
    spanners(
      "Study 1" = list("Active" = c("placebo", "drug_50")),
      "Study 2" = list("Active" = c("drug_100", "Total"))
    )
  meta <- as_grid(spec)@metadata
  runs <- tabular:::.header_runs(
    meta$headers,
    2L,
    c("placebo", "drug_50", "drug_100", "Total"),
    meta$chrome_style
  )
  expect_identical(vapply(runs, \(r) r$value, ""), c("Active", "Active"))
  expect_identical(vapply(runs, \(r) as.integer(r$length), 1L), c(2L, 2L))

  # The rule between columns also runs between the two, when they are the
  # first columns of the table.
  ruled <- define_cols(spec, c(variable, stat_label), visible = FALSE) |>
    preset(rules = list(colrule = brdr("thin")))
  grid <- as_grid(ruled)@metadata$chrome_style$header
  expect_identical(grid[[2L, "drug_100"]]@border_left_style, "solid")

  html <- withr::local_tempfile(fileext = ".html")
  emit(spec, html)
  expect_length(
    grep(
      ">Active</th>",
      strsplit(paste(readLines(html), collapse = ""), "<th")[[1L]]
    ),
    2L
  )
})
