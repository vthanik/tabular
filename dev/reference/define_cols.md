# Set how columns look

Choose columns, then set their properties: label, alignment, width,
number format, visibility and more. Call `define_cols()` as often as you
like; a later call changes only the properties it names.

## Usage

``` r
define_cols(
  .spec,
  .cols,
  ...,
  label = NULL,
  align = NULL,
  width = NULL,
  format = NULL,
  visible = NULL,
  na_text = NULL,
  indent = NULL,
  big_n = NULL
)
```

## Arguments

- .spec:

  *The table to change.* `<tabular_spec>: required`.

- .cols:

  *Which columns.* `<columns>`: default all. Bare names, a range `a:d`,
  `c(a, b)`, `-a` for all but `a`, or a character vector. A column of
  the data wins over a variable of the same name.

  **Tip:** a selection you use often can sit in a variable:
  `arms <- c("placebo", "Total")`, then `define_cols(arms, ...)`. In a
  function of your own that takes bare names, pass them on with
  `{{ columns }}`.

- ...:

  *Leave this empty.* To choose several columns, wrap them in
  [`c()`](https://rdrr.io/r/base/c.html):
  `define_cols(spec, c(placebo, drug_50), align = "center")`. If you
  forget the [`c()`](https://rdrr.io/r/base/c.html), the extra column
  lands here and you get an error that shows the fix.

- label:

  *Text of the column header.* `<character>`. Use `\n` for a line break,
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  or
  [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  for formatting. A column without a label shows its name.

  **Restriction:** one plain label for several columns is an error; use
  a named vector.

- align:

  *Horizontal alignment of the cells and the header.* `<character>`. One
  of:

  - `"left"`, `"center"`, `"right"`

  - `"decimal"`: numbers line up on their decimal marks.

- width:

  *Column width.* `<character | numeric>`. `"auto"` measures the text
  (the default). A number is inches; a string has a unit (`"2.5cm"`) or
  is a share of the page (`"20%"`).

- format:

  *How values become text.* `<character | function>`. A
  [`sprintf()`](https://rdrr.io/r/base/sprintf.html) template such as
  `"%.1f"`, or a function that takes the whole column and returns text.
  Use a named list to give several columns their own function.

- visible:

  *Print the column?* `<logical>`. A hidden column can still sort,
  group, indent or pick rows.

- na_text:

  *Text for missing values.* `<character>`. Wins over
  `preset(na_text = )`.

- indent:

  *Indent of the cells.* `<numeric | character>`. A number of levels, or
  the name of a column that holds the level of each row. That column is
  hidden unless you set `visible = TRUE` on it.

  **Interaction:** rows under a
  [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  heading are already indented; `indent` on that column replaces that.

- big_n:

  *Number of subjects to print under the label.* `<numeric> | FALSE`. A
  vector named by column adds a line such as `N=86` to each of those
  headers. Leave it out for no such line; `FALSE` takes away one that an
  earlier call added.

  **Tip:** for `(N=86)`, set `preset(big_n_fmt = "(N={n})")`, or
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  for every table.

## Value

*A `tabular_spec`.* Pipe it into the next verb, or
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) it.

## Details

**One value or one per column.** A single value applies to every column
chosen. A named vector sets a value per column, with or without `.cols`:
`label = c(placebo = "Placebo", Total = "Total")`.

**Column order follows the data.** `define_cols()` never moves a column.
Reorder the data before
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).

## See also

**Around the columns:**
[`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
for spanning headers,
[`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
for group headings.

**Single cells:**
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md).

## Examples

``` r
# ---- Example 1: Demographics with N in the header ----
#
# The arm labels go in as one named vector, and `big_n` adds the "N="
# line from the numbers in `cdisc_saf_n`.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_demo,
  titles = c("Table 14.1.1", "Demographics", "Safety Population")
) |>
  define_cols(label = c(
    variable = "",
    stat_label = "",
    placebo = "Placebo",
    drug_50 = "Drug 50",
    drug_100 = "Drug 100"
  )) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  row_groups(by = "variable")

#tabular-b100a7e565 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-b100a7e565 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b100a7e565 p { line-height: inherit; }
#tabular-b100a7e565 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-b100a7e565 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-b100a7e565 .tabular-pad { margin: 0; line-height: 1; }
#tabular-b100a7e565 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-b100a7e565 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-b100a7e565 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-b100a7e565 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-b100a7e565 .tabular-table th, #tabular-b100a7e565 .tabular-table td { padding: 0 .6rem; }
#tabular-b100a7e565 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-b100a7e565 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-b100a7e565 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-b100a7e565 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-b100a7e565 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-b100a7e565 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-b100a7e565 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b100a7e565 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b100a7e565 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b100a7e565 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b100a7e565 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-b100a7e565 .tabular-table tbody tr td { border-top: none; }
#tabular-b100a7e565 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-b100a7e565 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-b100a7e565 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-b100a7e565 .tabular-subgroup-label { font-weight: 600; }
#tabular-b100a7e565 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-b100a7e565 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-b100a7e565 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-b100a7e565 .tabular-blank-row td { padding: 0; border: none; }
#tabular-b100a7e565 .tabular-value { white-space: nowrap; }
#tabular-b100a7e565 .text-left { text-align: left; }
#tabular-b100a7e565 .text-center { text-align: center; }
#tabular-b100a7e565 .text-right { text-align: right; }
#tabular-b100a7e565 .tabular-table thead th.text-left { text-align: left; }
#tabular-b100a7e565 .tabular-table thead th.text-center { text-align: center; }
#tabular-b100a7e565 .tabular-table thead th.text-right { text-align: right; }
#tabular-b100a7e565 .tabular-table td.text-left { text-align: left; }
#tabular-b100a7e565 .tabular-table td.text-center { text-align: center; }
#tabular-b100a7e565 .tabular-table td.text-right { text-align: right; }
#tabular-b100a7e565 .valign-top, #tabular-b100a7e565 .tabular-table td.valign-top, #tabular-b100a7e565 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-b100a7e565 .valign-middle, #tabular-b100a7e565 .tabular-table td.valign-middle, #tabular-b100a7e565 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-b100a7e565 .valign-bottom, #tabular-b100a7e565 .tabular-table td.valign-bottom, #tabular-b100a7e565 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-b100a7e565 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-b100a7e565 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-b100a7e565 .tabular-page-break-row { display: none; }
#tabular-b100a7e565 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-b100a7e565 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b100a7e565 .tabular-page-header, #tabular-b100a7e565 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-b100a7e565 .tabular-page-header { margin-bottom: 1rem; }
#tabular-b100a7e565 .tabular-page-footer { margin-top: 1rem; }
#tabular-b100a7e565 .tabular-page-header-left, #tabular-b100a7e565 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-b100a7e565 .tabular-page-header-center, #tabular-b100a7e565 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-b100a7e565 .tabular-page-header-right, #tabular-b100a7e565 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-b100a7e565 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-b100a7e565 .tabular-table tr { page-break-inside: avoid; } #tabular-b100a7e565 .tabular-page-header, #tabular-b100a7e565 .tabular-page-footer { display: none; } #tabular-b100a7e565 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-b100a7e565 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-b100a7e565 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.1.1
Demographics
Safety Population
 


```
