# Add a footnote and mark what it belongs to

Write the note once and say what it explains. The marker is assigned
when the table is rendered, placed as a superscript, and repeated in
front of the note under the table, so the two always agree.

## Usage

``` r
footnote(.spec, text, rows, cols, part = NULL, symbol = NULL)
```

## Arguments

- .spec:

  *The table to annotate.* `<tabular_spec>: required`.

- text:

  *The note.* `<character(1)> | text_md() | text_html(): required`.

- rows:

  *Which rows to mark.* `<condition | integer>`. A condition on the data
  or row numbers of the input data, as in
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md).
  With `part = "spanner"`, the label of a spanner or its level, where 1
  is just above the column labels. With `part = "title"`, line numbers;
  the last line by default.

- cols:

  *Which columns to mark.* `<tidy selection>`. Bare names, `a:b`,
  `c(a, b)`, `-a` or a character vector.

- part:

  *What to mark when it is not a cell or a column header.*
  `<character(1)> | NULL: default NULL`. One of `"body"`, `"header"`,
  `"spanner"`, `"group"`, `"subgroup"`, `"title"`.

- symbol:

  *A marker of your own.* `<character(1)> | NULL`. The automatic markers
  skip it.

## Value

*The updated table.* Continue with
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
or [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Details

**What gets the mark.**

|  |  |
|----|----|
| You give | What is marked |
| only `text` | nothing: a plain line under the table |
| `cols` | the column header |
| `rows` | the first visible column of those rows |
| `rows` and `cols` | those cells |
| `part` | a header or spanner, a group heading, a subgroup banner, a title |

`cols` alone means the header here, while in
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md) it
means the body cells: a note about a column is written on its header.

**Markers.** Letters by default, in reading order;
`preset( footnote_markers = )` switches to numbers or symbols. Two notes
with the same text share one marker and one line.

**Order under the table.** Plain lines come first, marked notes follow.

## See also

**Plain lines for the whole table:** the `footnotes` argument of
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).

**Choosing rows and columns:**
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md).

**Inline markup:**
[`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md),
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md).

## Examples

``` r
# ---- Example 1: A note on a column header and a plain line ----
#
# `cols` alone marks the header of the Total column. The second note
# has no target, so it is printed without a marker.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
ae <- tabular(cdisc_saf_aesocpt, titles = "Adverse Events") |>
  define_cols(
    label = c(
      term = "SOC / PT",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(term, indent = "indent_level") |>
  define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
  define_cols(placebo:Total, big_n = n, align = "decimal")
ae |>
  footnote("All subjects who took study drug.", cols = Total) |>
  footnote("Subjects are counted once per term.")

#tabular-2f437271e6 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-2f437271e6 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-2f437271e6 p { line-height: inherit; }
#tabular-2f437271e6 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-2f437271e6 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-2f437271e6 .tabular-pad { margin: 0; line-height: 1; }
#tabular-2f437271e6 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-2f437271e6 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-2f437271e6 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-2f437271e6 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-2f437271e6 .tabular-table th, #tabular-2f437271e6 .tabular-table td { padding: 0 .6rem; }
#tabular-2f437271e6 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-2f437271e6 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-2f437271e6 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-2f437271e6 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-2f437271e6 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-2f437271e6 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-2f437271e6 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-2f437271e6 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-2f437271e6 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-2f437271e6 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-2f437271e6 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-2f437271e6 .tabular-table tbody tr td { border-top: none; }
#tabular-2f437271e6 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-2f437271e6 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-2f437271e6 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-2f437271e6 .tabular-subgroup-label { font-weight: 600; }
#tabular-2f437271e6 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-2f437271e6 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-2f437271e6 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-2f437271e6 .tabular-blank-row td { padding: 0; border: none; }
#tabular-2f437271e6 .tabular-value { white-space: nowrap; }
#tabular-2f437271e6 .text-left { text-align: left; }
#tabular-2f437271e6 .text-center { text-align: center; }
#tabular-2f437271e6 .text-right { text-align: right; }
#tabular-2f437271e6 .tabular-table thead th.text-left { text-align: left; }
#tabular-2f437271e6 .tabular-table thead th.text-center { text-align: center; }
#tabular-2f437271e6 .tabular-table thead th.text-right { text-align: right; }
#tabular-2f437271e6 .tabular-table td.text-left { text-align: left; }
#tabular-2f437271e6 .tabular-table td.text-center { text-align: center; }
#tabular-2f437271e6 .tabular-table td.text-right { text-align: right; }
#tabular-2f437271e6 .valign-top, #tabular-2f437271e6 .tabular-table td.valign-top, #tabular-2f437271e6 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-2f437271e6 .valign-middle, #tabular-2f437271e6 .tabular-table td.valign-middle, #tabular-2f437271e6 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-2f437271e6 .valign-bottom, #tabular-2f437271e6 .tabular-table td.valign-bottom, #tabular-2f437271e6 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-2f437271e6 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-2f437271e6 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-2f437271e6 .tabular-page-break-row { display: none; }
#tabular-2f437271e6 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-2f437271e6 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-2f437271e6 .tabular-page-header, #tabular-2f437271e6 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-2f437271e6 .tabular-page-header { margin-bottom: 1rem; }
#tabular-2f437271e6 .tabular-page-footer { margin-top: 1rem; }
#tabular-2f437271e6 .tabular-page-header-left, #tabular-2f437271e6 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-2f437271e6 .tabular-page-header-center, #tabular-2f437271e6 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-2f437271e6 .tabular-page-header-right, #tabular-2f437271e6 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-2f437271e6 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-2f437271e6 .tabular-table tr { page-break-inside: avoid; } #tabular-2f437271e6 .tabular-page-header, #tabular-2f437271e6 .tabular-page-footer { display: none; } #tabular-2f437271e6 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-2f437271e6 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-2f437271e6 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Adverse Events
 



SOC / PT
```
