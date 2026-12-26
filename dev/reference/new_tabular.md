# Build a table from finished cells, for package authors

Turn cells that another package has already formatted into a table that
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) can
save. Text, styles and merged cells go in as they are: nothing is
parsed, computed or restyled. To make a table from a data frame, use
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).

## Usage

``` r
new_tabular(
  body,
  header = NULL,
  titles = NULL,
  footnotes = NULL,
  styles = NULL,
  width = NULL,
  keep = NULL,
  font_family = NULL,
  font_size = NULL,
  page = list()
)
```

## Arguments

- body:

  *The rows of the table.* `<matrix | data.frame | list>: required`. One
  column of text per table column; column names are optional.

- header:

  *The rows above the body.* `<matrix | list> | NULL`. The last row
  holds the column labels. `NULL` prints no header.

- titles, footnotes:

  *Lines above and below the table.* `<character | list> | NULL`.

- styles:

  *One row per distinct look.* `<data.frame> | NULL`.

- width:

  *Column widths in inches.* `<numeric> | NULL`. `NA`, or `NULL` for all
  columns, fits the text.

- keep:

  *Rows that stay on one page with the next row.* `<logical> | NULL`.
  One value per body row.

- font_family, font_size:

  *Font of all text without its own.* `<character> | NULL` and
  `<numeric(1)> | NULL`.

- page:

  *Page settings of the source table.* `<list>`. Any of `orientation`,
  `paper_size`, `margins`, `pagehead` and `pagefoot`, as in
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md).

## Value

*A `tabular_spec`.* Pass it to
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Details

**Parts.** `body`, `header`, `titles` and `footnotes` are each either
the text alone or a list with up to three entries of the same shape:

- `text`: a character matrix (`body`, `header`) or vector (`titles`,
  `footnotes`). Use a list, or a matrix made from a list, where some
  texts have several pieces.

- `style`: row numbers of `styles`, `NA` for none.

- `merge`: whole numbers, `NA` for none. Neighbouring cells with the
  same number print as one cell, with the text and style of the first.
  Only `body` and `header` can merge cells.

**Text.** A string prints exactly as written, so `**`, `<b>` and `{x}`
have no meaning. `"\n"` starts a new line. A text with several looks is
a list of pieces, each a list with

- `text`, and optionally `style` (a row number of `styles`), `script`
  (`"super"` or `"sub"`) and `link` (a web or mail address, or `#` and a
  place in the file); or

- `image`: the path of a PNG or JPEG file, or its bytes as a raw vector,
  and optionally `width` and `height` in inches and `alt`, a
  description.

**Styles.** `styles` has one row per distinct look and a column for each
property it uses, named as in
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md):
`bold`, `italic`, `underline`, `strike`, `color`, `background`,
`highlight`, `font_family`, `font_size`, `align`, `valign`, `rotate`,
`wrap`, `line_height`, `row_height`, `blank_above` and `blank_below`.
Padding is `padding_top`, `padding_right`, `padding_bottom` and
`padding_left` in points. A border is `border_top_style`,
`border_top_width` and `border_top_color`, and the same for the other
sides. `decimal = TRUE` lines numbers up on their decimal mark; `align`
then places the numbers as a block. `NA` leaves a property unset. A
piece of text uses the first five, `highlight` and the font.

**The table's own look wins.** The session style from
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
and the default rules of
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
are not used. Page settings are taken one by one: from `page`, else from
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md),
else the default. `spec@imported$from_session` names those that came
from the session.

**What works next.**
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md),
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md),
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
and [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
take the result. The other verbs work on data and give an error.

## See also

**From a data frame:**
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).

**Works on the result:**
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md),
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md),
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md),
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md).

## Examples

``` r
# ---- Example 1: Demographics with a spanner and a red cell ----
#
# The cells are ready to print. `styles` holds three looks, and each cell
# names the one it uses. The two cells numbered 1 print as one spanner.
looks <- data.frame(
  bold = c(TRUE, NA, NA),
  color = c(NA, NA, "red"),
  align = c("center", "center", "center"),
  border_bottom_style = c("solid", NA, NA)
)
new_tabular(
  body = list(
    text = rbind(
      c("Age, mean (SD)", "75.2 (8.6)", "73.8 (7.9)"),
      c("Female, n (%)", "53 (61.6)", "35 (41.7)")
    ),
    style = rbind(c(NA, 2, 2), c(NA, 2, 3))
  ),
  header = list(
    text = rbind(
      c("", "Treatment", ""),
      c("", "Placebo", "Drug 50")
    ),
    style = matrix(1, 2, 3),
    merge = rbind(c(NA, 1, 1), NA)
  ),
  titles = "Table 14.1.1 Demographics",
  styles = looks
)

#tabular-48086fa1b7 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-48086fa1b7 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-48086fa1b7 p { line-height: inherit; }
#tabular-48086fa1b7 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-48086fa1b7 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-48086fa1b7 .tabular-pad { margin: 0; line-height: 1; }
#tabular-48086fa1b7 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-48086fa1b7 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-48086fa1b7 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-48086fa1b7 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-48086fa1b7 .tabular-table th, #tabular-48086fa1b7 .tabular-table td { padding: 0 .6rem; }
#tabular-48086fa1b7 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-48086fa1b7 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-48086fa1b7 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-48086fa1b7 .tabular-table tbody tr td { border-top: none; }
#tabular-48086fa1b7 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-48086fa1b7 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-48086fa1b7 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-48086fa1b7 .tabular-subgroup-label { font-weight: 600; }
#tabular-48086fa1b7 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-48086fa1b7 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-48086fa1b7 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-48086fa1b7 .tabular-blank-row td { padding: 0; border: none; }
#tabular-48086fa1b7 .tabular-value { white-space: nowrap; }
#tabular-48086fa1b7 .text-left { text-align: left; }
#tabular-48086fa1b7 .text-center { text-align: center; }
#tabular-48086fa1b7 .text-right { text-align: right; }
#tabular-48086fa1b7 .tabular-table thead th.text-left { text-align: left; }
#tabular-48086fa1b7 .tabular-table thead th.text-center { text-align: center; }
#tabular-48086fa1b7 .tabular-table thead th.text-right { text-align: right; }
#tabular-48086fa1b7 .tabular-table td.text-left { text-align: left; }
#tabular-48086fa1b7 .tabular-table td.text-center { text-align: center; }
#tabular-48086fa1b7 .tabular-table td.text-right { text-align: right; }
#tabular-48086fa1b7 .valign-top, #tabular-48086fa1b7 .tabular-table td.valign-top, #tabular-48086fa1b7 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-48086fa1b7 .valign-middle, #tabular-48086fa1b7 .tabular-table td.valign-middle, #tabular-48086fa1b7 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-48086fa1b7 .valign-bottom, #tabular-48086fa1b7 .tabular-table td.valign-bottom, #tabular-48086fa1b7 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-48086fa1b7 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-48086fa1b7 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-48086fa1b7 .tabular-page-break-row { display: none; }
#tabular-48086fa1b7 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-48086fa1b7 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-48086fa1b7 .tabular-page-header, #tabular-48086fa1b7 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-48086fa1b7 .tabular-page-header { margin-bottom: 1rem; }
#tabular-48086fa1b7 .tabular-page-footer { margin-top: 1rem; }
#tabular-48086fa1b7 .tabular-page-header-left, #tabular-48086fa1b7 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-48086fa1b7 .tabular-page-header-center, #tabular-48086fa1b7 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-48086fa1b7 .tabular-page-header-right, #tabular-48086fa1b7 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-48086fa1b7 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-48086fa1b7 .tabular-table tr { page-break-inside: avoid; } #tabular-48086fa1b7 .tabular-page-header, #tabular-48086fa1b7 .tabular-page-footer { display: none; } #tabular-48086fa1b7 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-48086fa1b7 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-48086fa1b7 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

Table 14.1.1 Demographics



```
