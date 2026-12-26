# Declare the row-grouping structure of the table

`row_groups()` names the **structural** columns whose runs of identical
values define the table's row hierarchy, ordered outer to inner. List
only the keys that drive the structure — the section headers and any
hidden break keys; the visible row-label column (e.g. the statistic
stub) stays an ordinary
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
column and is indented automatically. It is the row-structure
counterpart of
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md):
one declaration per table, replaced wholesale on a repeat call.

## Usage

``` r
row_groups(.spec, by, display = "section", skip = TRUE)
```

## Arguments

- .spec:

  *The `tabular_spec` to attach the grouping plan to.*
  `<tabular_spec>: required`.

- by:

  *Structural grouping key columns, ordered outer to inner.*
  `<character>: required`. Names at least one column of `data`;
  duplicates are rejected. List only the section-header and break-only
  keys, not the visible label column.

  **Interaction:** A
  [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)`(by = )`
  partition column may also be a grouping key; within each partition the
  key is constant and auto-hidden, so the combination composes.

- display:

  *How the keys' values render in the body.*
  `<character(1)>: default "section"`. One value, applied to every key:

  - `"section"` (default) — each unique value emits a section header row
    spanning the visible columns; the key column is hidden from the
    body. The canonical submission shape. A group of one row prints on a
    single line when the row's own label is the same as the group's, or
    empty.

  - `"collapse"` — the key column stays visible; repeated values are
    suppressed so only the first row of each run shows the label. The
    classic listing shape.

  - `"repeat"` — the key column stays visible and every row repeats the
    value. The export / QC shape, where every row must be
    self-describing.

  **Tip:** for a hidden break-only key, set
  `define_cols(visible = FALSE)` on it rather than a display mode.

- skip:

  *Which keys get a blank spacer row between their groups.*
  `<TRUE | FALSE | character>: default TRUE`. A logical flag or an
  explicit character set (the `readr::read_csv(col_names = )` pattern):

  - `TRUE` (default) — derive: a `"section"` key or a break-only
    (`visible = FALSE`) key breaks with a blank line; a visible
    `"collapse"` / `"repeat"` key runs continuous.

  - `FALSE` — no spacer rows anywhere.

  - `<character>` — exactly these `by` keys break, e.g. `skip = "param"`
    (blank line between params, none between visits). Every name must be
    in `by`; `character(0)` is equivalent to `FALSE`.

## Value

*`<tabular_spec>`.* A new spec with `@row_groups` replaced; pipe into
the remaining build verbs or
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Details

**One plan per table.** A second `row_groups()` call replaces the first
(the
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
contract); levels never accumulate across calls.

**Structural keys only.** Nesting is just listing the header keys:
`by = c("param", "visit")` renders `param` as the outer section header
and `visit` as the indented sub-header, and the first visible column
beneath (the label stub) is auto-indented one level per header. You do
not put the label column in `by`.

**Break-only keys use `visible = FALSE`.** A key you mark
`define_cols(visible = FALSE)` renders nothing and contributes only
group transitions — the blank spacer between blocks (`skip`) and the
decimal-alignment reset — exactly what a hidden sort/break key needs.
There is no separate display mode for it.

## See also

**Column display:**
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
for labels, alignment, and visibility of the key columns.

**Row order:**
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
— sort so each key's runs are contiguous before grouping.

**Pagination:**
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
— the grouping keys form the default panel stub; `keep_together`
protects runs across page breaks independently of grouping.

## Examples

``` r
# ---- Example 1: Demographics with section headers and a stat column ----
#
# The canonical demographics shape: `variable` is the one structural
# key. The defaults do all the work -- `display = "section"` renders
# one section header row per parameter (Age, Sex, ...) and hides the
# key column; `skip = TRUE` derives a blank spacer between sections.
# `stat_label` is NOT a grouping key -- it stays an ordinary column
# and is auto-indented one level under each section header.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_demo,
  titles = c("Table 14.1.1", "Demographics", "Safety Population")
) |>
  define_cols(
    label = c(
      variable = "Parameter",
      stat_label = "Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  row_groups(by = "variable")

#tabular-da87b3e0d4 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-da87b3e0d4 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-da87b3e0d4 p { line-height: inherit; }
#tabular-da87b3e0d4 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-da87b3e0d4 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-da87b3e0d4 .tabular-pad { margin: 0; line-height: 1; }
#tabular-da87b3e0d4 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-da87b3e0d4 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-da87b3e0d4 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-da87b3e0d4 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-da87b3e0d4 .tabular-table th, #tabular-da87b3e0d4 .tabular-table td { padding: 0 .6rem; }
#tabular-da87b3e0d4 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-da87b3e0d4 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-da87b3e0d4 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-da87b3e0d4 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-da87b3e0d4 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-da87b3e0d4 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-da87b3e0d4 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-da87b3e0d4 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-da87b3e0d4 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-da87b3e0d4 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-da87b3e0d4 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-da87b3e0d4 .tabular-table tbody tr td { border-top: none; }
#tabular-da87b3e0d4 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-da87b3e0d4 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-da87b3e0d4 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-da87b3e0d4 .tabular-subgroup-label { font-weight: 600; }
#tabular-da87b3e0d4 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-da87b3e0d4 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-da87b3e0d4 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-da87b3e0d4 .tabular-blank-row td { padding: 0; border: none; }
#tabular-da87b3e0d4 .tabular-value { white-space: nowrap; }
#tabular-da87b3e0d4 .text-left { text-align: left; }
#tabular-da87b3e0d4 .text-center { text-align: center; }
#tabular-da87b3e0d4 .text-right { text-align: right; }
#tabular-da87b3e0d4 .tabular-table thead th.text-left { text-align: left; }
#tabular-da87b3e0d4 .tabular-table thead th.text-center { text-align: center; }
#tabular-da87b3e0d4 .tabular-table thead th.text-right { text-align: right; }
#tabular-da87b3e0d4 .tabular-table td.text-left { text-align: left; }
#tabular-da87b3e0d4 .tabular-table td.text-center { text-align: center; }
#tabular-da87b3e0d4 .tabular-table td.text-right { text-align: right; }
#tabular-da87b3e0d4 .valign-top, #tabular-da87b3e0d4 .tabular-table td.valign-top, #tabular-da87b3e0d4 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-da87b3e0d4 .valign-middle, #tabular-da87b3e0d4 .tabular-table td.valign-middle, #tabular-da87b3e0d4 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-da87b3e0d4 .valign-bottom, #tabular-da87b3e0d4 .tabular-table td.valign-bottom, #tabular-da87b3e0d4 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-da87b3e0d4 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-da87b3e0d4 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-da87b3e0d4 .tabular-page-break-row { display: none; }
#tabular-da87b3e0d4 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-da87b3e0d4 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-da87b3e0d4 .tabular-page-header, #tabular-da87b3e0d4 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-da87b3e0d4 .tabular-page-header { margin-bottom: 1rem; }
#tabular-da87b3e0d4 .tabular-page-footer { margin-top: 1rem; }
#tabular-da87b3e0d4 .tabular-page-header-left, #tabular-da87b3e0d4 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-da87b3e0d4 .tabular-page-header-center, #tabular-da87b3e0d4 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-da87b3e0d4 .tabular-page-header-right, #tabular-da87b3e0d4 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-da87b3e0d4 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-da87b3e0d4 .tabular-table tr { page-break-inside: avoid; } #tabular-da87b3e0d4 .tabular-page-header, #tabular-da87b3e0d4 .tabular-page-footer { display: none; } #tabular-da87b3e0d4 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-da87b3e0d4 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-da87b3e0d4 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.1.1
Demographics
Safety Population
 



Statistic
```
