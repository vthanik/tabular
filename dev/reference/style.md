# Style the cells, headers and text of a table

Pick rows and columns, then name the properties to set. Without `rows`
and `cols` the whole part changes. `part` reaches the headers, titles,
notes and page bands in the same way.

## Usage

``` r
style(
  .spec,
  rows,
  cols,
  cells = NULL,
  part = "body",
  bold = NULL,
  italic = NULL,
  underline = NULL,
  strike = NULL,
  color = NULL,
  background = NULL,
  highlight = NULL,
  font_family = NULL,
  font_size = NULL,
  align = NULL,
  valign = NULL,
  padding = NULL,
  border = NULL,
  border_top = NULL,
  border_right = NULL,
  border_bottom = NULL,
  border_left = NULL,
  rotate = NULL,
  wrap = NULL,
  line_height = NULL,
  row_height = NULL,
  blank_above = NULL,
  blank_below = NULL
)
```

## Arguments

- .spec:

  *The table or figure to style.*
  `<tabular_spec | figure_spec>: required`.

- rows:

  *Which rows.* `<condition | integer>: default all`. In the body, a
  condition on the data (`row_type == "soc"`) or row numbers of the
  input data. The numbers and the condition stay with their rows after
  sorting and inside subgroups, and the condition can use hidden
  columns. A missing result counts as `FALSE`. See the table above for
  the other parts.

- cols:

  *Which columns.* `<tidy selection>: default all`. Bare names, `a:b`,
  `c(a, b)`, `-a` or a character vector.

- cells:

  *Which cells, by their own value.* `<function>: default all`. The
  function gets one column at a time and gives `TRUE` for each cell to
  style, as `is.na` or `\(x) x < 0` do. It runs on the columns in
  `cols`, or on every column. Body cells only.

  **Interaction:** with `rows` as well, a cell must match both.
  **Note:** on a text column `x < 0` compares letters, so name the
  number columns in `cols`.

- part:

  *Which part of the table.* `<character>: default "body"`. One of
  `"body"`, `"header"`, `"spanner"`, `"group"`, `"subgroup"`, `"title"`,
  `"footnote"`, `"pagehead"`, `"pagefoot"`, `"table"`. `"header"`
  includes the spanners. Several parts, such as
  `c("title", "footnote")`, get the same look; `cols` then goes to each
  of them, and `rows` cannot be used.

- bold, italic, underline, strike:

  *Weight and lines of the text.* `<logical(1)>`. `FALSE` takes the
  property away again.

- color, background, highlight:

  *Colour of the text, of the cell, and behind the text only.*
  `<character(1)>`. A hex code or a CSS name.

- font_family, font_size:

  *Font and its size in points.* `<character(1)>`, `<numeric(1)>`.

- align:

  *Horizontal alignment.* `<character(1)>`. `"left"`, `"center"` or
  `"right"`; body cells also take `"justify"` and `"decimal"`.

- valign:

  *Vertical alignment.* `<character(1)>`. `"top"`, `"middle"` or
  `"bottom"`.

- padding:

  *Space inside the cell in points.* `<numeric>`. One number for all
  four sides, or a named vector such as `c(top = 2, left = 6)`.

- border, border_top, border_right, border_bottom, border_left:

  *Lines around the cell.* `<brdr | "none">`. `border` sets all four
  sides; a named side wins over it.

- rotate:

  *Direction of the text.* `<numeric(1)>`. `90` reads upwards, `270`
  downwards, `0` is normal.

- wrap:

  *Whether long text may break into lines.* `<logical(1)>`.

- line_height, row_height:

  *Line height as a multiple of normal, and the least height of the row
  in points.* `<numeric(1)>`.

- blank_above, blank_below:

  *Blank lines around the block.* `<integer(1)>`.

## Value

*The updated spec.* Continue with
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
or [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Details

**Later calls win, property by property.** `style(bold = TRUE)` followed
by `style(rows = 2, bold = FALSE)` leaves row 2 in normal weight and
keeps every other property of the first call.

**Conditions.** `rows` takes any R condition on the data. Join several
with `&` (and) or `|` (or); a comma does not work.

|  |  |
|----|----|
| You want | Write |
| one of several values | `stat_label %in% c("n", "Median")` |
| none of them | `!(stat_label %in% c("n", "Median"))` |
| text that starts with | `startsWith(term, "CARD")` |
| text that contains | `grepl("pain", term, ignore.case = TRUE)` |
| between two numbers | `n_total >= 10 & n_total <= 50` |
| not missing | `!is.na(term)` |
| values from a variable | `stat_label %in% keep` |
| a column whose name is in a variable | `.data[[name]] == "n"` |

`rows` styles the same rows in every column of `cols`. To colour each
cell by its own value, give `cells` a function:
`style(cells = is.na, ...)`.

A column of the data wins over a variable of the same name, so give your
variable another name, or write `.env$name` for it.

**Parts and what they accept.** Anything else is an error, so no style
is lost without a word.

|  |  |  |  |
|----|----|----|----|
| `part` | `rows` | `cols` | Properties besides text |
| `"body"` | condition or row numbers | columns | all except `blank_*` |
| `"header"` | all of the header, or 1 = only the column labels | columns | `align`, `valign`, `padding`, borders, `rotate` (labels only) |
| `"spanner"` | labels, or levels: 1 = just above the column labels | columns | `align`, `valign`, `padding`, borders |
| `"group"` | condition on the first row of the group | the [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md) key | `align`, `padding`, borders |
| `"subgroup"` | condition on the first row of the subgroup |  | `align`, `padding`, `border_top`, `border_bottom` |
| `"title"` | line numbers |  | `align`, `border_top`, `border_bottom`, `blank_above`, `blank_below` |
| `"footnote"` | line numbers, marked notes included |  | `align`, `border_top`, `border_bottom`, `blank_above` |
| `"pagehead"` |  | `left`, `center`, `right` | `border_bottom` |
| `"pagefoot"` |  | `left`, `center`, `right` | `border_top` |
| `"table"` |  |  | borders only, on the outer edges |

The text properties are `bold`, `italic`, `underline`, `strike`,
`color`, `background`, `highlight`, `font_family` and `font_size`. Every
part but `"table"` takes them. Rules between all rows or all columns are
set with `preset(rules = )`.

**Spanners.** `part = "spanner"` reaches the labels of
[`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md).
`rows = "Active"` is the spanner with that label, and
`rows = c("Active", "Control")` are two of them. When two spanners share
a label, `cols` picks one: `rows = "Active", cols = c(b1, b2)`. A
spanner is styled only when every visible column under it is selected; a
warning lists those that are half selected. For a different look per
spanner, call `style()` once for each.

**Figures.** A
[`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
takes the parts `"title"`, `"footnote"`, `"pagehead"` and `"pagefoot"`.

## See also

**Border values:**
[`brdr()`](https://vthanik.github.io/tabular/dev/reference/brdr.md).

**The look of the whole table or session:**
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md),
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md).

**Column properties:**
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md).

## Examples

``` r
# ---- Example 1: Adverse events with a visible hierarchy ----
#
# The condition reads `row_type`, a hidden column, so the system organ
# class rows turn bold and the overall row gets a light fill.
tabular(
  cdisc_saf_aesocpt,
  titles = "Adverse Events by System Organ Class and Preferred Term"
) |>
  define_cols(
    label = c(
      term = "Category",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(term, indent = "indent_level") |>
  define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal") |>
  style(rows = row_type == "soc", bold = TRUE) |>
  style(rows = row_type == "overall", background = "#f0f0f0")

#tabular-38f3b31535 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-38f3b31535 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-38f3b31535 p { line-height: inherit; }
#tabular-38f3b31535 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-38f3b31535 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-38f3b31535 .tabular-pad { margin: 0; line-height: 1; }
#tabular-38f3b31535 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-38f3b31535 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-38f3b31535 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-38f3b31535 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-38f3b31535 .tabular-table th, #tabular-38f3b31535 .tabular-table td { padding: 0 .6rem; }
#tabular-38f3b31535 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-38f3b31535 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-38f3b31535 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-38f3b31535 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-38f3b31535 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-38f3b31535 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-38f3b31535 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-38f3b31535 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-38f3b31535 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-38f3b31535 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-38f3b31535 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-38f3b31535 .tabular-table tbody tr td { border-top: none; }
#tabular-38f3b31535 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-38f3b31535 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-38f3b31535 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-38f3b31535 .tabular-subgroup-label { font-weight: 600; }
#tabular-38f3b31535 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-38f3b31535 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-38f3b31535 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-38f3b31535 .tabular-blank-row td { padding: 0; border: none; }
#tabular-38f3b31535 .tabular-value { white-space: nowrap; }
#tabular-38f3b31535 .text-left { text-align: left; }
#tabular-38f3b31535 .text-center { text-align: center; }
#tabular-38f3b31535 .text-right { text-align: right; }
#tabular-38f3b31535 .tabular-table thead th.text-left { text-align: left; }
#tabular-38f3b31535 .tabular-table thead th.text-center { text-align: center; }
#tabular-38f3b31535 .tabular-table thead th.text-right { text-align: right; }
#tabular-38f3b31535 .tabular-table td.text-left { text-align: left; }
#tabular-38f3b31535 .tabular-table td.text-center { text-align: center; }
#tabular-38f3b31535 .tabular-table td.text-right { text-align: right; }
#tabular-38f3b31535 .valign-top, #tabular-38f3b31535 .tabular-table td.valign-top, #tabular-38f3b31535 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-38f3b31535 .valign-middle, #tabular-38f3b31535 .tabular-table td.valign-middle, #tabular-38f3b31535 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-38f3b31535 .valign-bottom, #tabular-38f3b31535 .tabular-table td.valign-bottom, #tabular-38f3b31535 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-38f3b31535 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-38f3b31535 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-38f3b31535 .tabular-page-break-row { display: none; }
#tabular-38f3b31535 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-38f3b31535 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-38f3b31535 .tabular-page-header, #tabular-38f3b31535 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-38f3b31535 .tabular-page-header { margin-bottom: 1rem; }
#tabular-38f3b31535 .tabular-page-footer { margin-top: 1rem; }
#tabular-38f3b31535 .tabular-page-header-left, #tabular-38f3b31535 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-38f3b31535 .tabular-page-header-center, #tabular-38f3b31535 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-38f3b31535 .tabular-page-header-right, #tabular-38f3b31535 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-38f3b31535 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-38f3b31535 .tabular-table tr { page-break-inside: avoid; } #tabular-38f3b31535 .tabular-page-header, #tabular-38f3b31535 .tabular-page-footer { display: none; } #tabular-38f3b31535 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-38f3b31535 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-38f3b31535 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Adverse Events by System Organ Class and Preferred Term
 



Category
```
