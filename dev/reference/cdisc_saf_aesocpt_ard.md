# Cards hierarchical ARD for AEs by SOC and PT

Long-format companion to `cdisc_saf_aesocpt`. Produced by
[`cards::ard_stack_hierarchical()`](https://pharmaverse.github.io/cards/reference/ard_stack_hierarchical.html)
over `(AEBODSYS, AEDECOD)` with adsl-level denominators, sorted by
descending overall incidence via
[`cards::sort_ard_hierarchical()`](https://pharmaverse.github.io/cards/reference/sort_ard_hierarchical.html).
Limited to the same top-10 SOC, top-5 PT subset as `cdisc_saf_aesocpt`
so the two datasets describe the same slice of the data.

## Usage

``` r
cdisc_saf_aesocpt_ard
```

## Format

A `card`-classed tibble. Carries a hierarchical "overall" row (cards'
internal `..ard_hierarchical_overall..` marker) that
[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
relabels to `"Overall"` (overridable via its `label` argument) and emits
as the table's top `row_type = "overall"` row.

## Source

Derived in `data-raw/bundle-demo.R` via
[`cards::ard_stack_hierarchical()`](https://pharmaverse.github.io/cards/reference/ard_stack_hierarchical.html)
over
[`pharmaverseadam::adae`](https://pharmaverse.github.io/pharmaverseadam/reference/adae.html)
filtered to the top SOC / PT subset.

## Details

This is the package's canonical **hierarchical ARD** demo (two grouping
variables nested SOC -\> PT). Its flat counterpart is
[cdisc_saf_demo_ard](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_demo_ard.md);
together they cover both shapes
[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
must handle.

## See also

[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
for the long-to-wide bridge;
[cdisc_saf_aesocpt](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_aesocpt.md)
for the wide companion.

## Examples

``` r
# Hierarchical ARD pivot. pivot_across() recognises the
# ard_stack_hierarchical shape and emits soc / term / row_type.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
cdisc_saf_aesocpt_ard |>
  pivot_across(statistic = "{n} ({p}%)") |>
  tabular(
    titles = c(
      "Table 14.3.1",
      "Adverse Events by SOC and PT",
      "Safety Population"
    )
  ) |>
  define_cols(term, label = "SOC / PT", align = "left") |>
  define_cols(c(soc, row_type), visible = FALSE) |>
  define_cols(
    c(Placebo, `Xanomeline Low Dose`, `Xanomeline High Dose`),
    align = "decimal"
  )

#tabular-addad5fa08 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-addad5fa08 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-addad5fa08 p { line-height: inherit; }
#tabular-addad5fa08 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: .2rem 0; }
#tabular-addad5fa08 .tabular-caption { margin: 0; padding: 0; }
#tabular-addad5fa08 .tabular-pad { margin: 0; line-height: 1; }
#tabular-addad5fa08 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-addad5fa08 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-addad5fa08 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-addad5fa08 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-addad5fa08 .tabular-table th, #tabular-addad5fa08 .tabular-table td { padding: .18rem .6rem; }
#tabular-addad5fa08 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-addad5fa08 .tabular-table thead th { font-weight: 600; text-align: center; vertical-align: bottom; }
#tabular-addad5fa08 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-addad5fa08 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-addad5fa08 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-addad5fa08 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-addad5fa08 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-addad5fa08 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-addad5fa08 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-addad5fa08 .tabular-table tbody tr td { border-top: none; }
#tabular-addad5fa08 .tabular-band { text-align: center; }
#tabular-addad5fa08 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-addad5fa08 .tabular-subgroup-label { font-weight: 600; }
#tabular-addad5fa08 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-addad5fa08 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-addad5fa08 .tabular-group-header td { font-weight: 600; text-align: left; padding-top: .55rem; }
#tabular-addad5fa08 .tabular-blank-row td { padding: 0; border: none; height: 1em; line-height: 1em; }
#tabular-addad5fa08 .text-left { text-align: left; }
#tabular-addad5fa08 .text-center { text-align: center; }
#tabular-addad5fa08 .text-right { text-align: right; }
#tabular-addad5fa08 .tabular-table thead th.text-left { text-align: left; }
#tabular-addad5fa08 .tabular-table thead th.text-center { text-align: center; }
#tabular-addad5fa08 .tabular-table thead th.text-right { text-align: right; }
#tabular-addad5fa08 .tabular-table td.text-left { text-align: left; }
#tabular-addad5fa08 .tabular-table td.text-center { text-align: center; }
#tabular-addad5fa08 .tabular-table td.text-right { text-align: right; }
#tabular-addad5fa08 .valign-top, #tabular-addad5fa08 .tabular-table td.valign-top, #tabular-addad5fa08 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-addad5fa08 .valign-middle, #tabular-addad5fa08 .tabular-table td.valign-middle, #tabular-addad5fa08 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-addad5fa08 .valign-bottom, #tabular-addad5fa08 .tabular-table td.valign-bottom, #tabular-addad5fa08 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-addad5fa08 .tabular-footnote { font-size: 10pt; color: #495057; margin: .25rem 0; }
#tabular-addad5fa08 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-addad5fa08 .tabular-page-break-row { display: none; }
#tabular-addad5fa08 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-addad5fa08 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-addad5fa08 .tabular-page-header, #tabular-addad5fa08 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-addad5fa08 .tabular-page-header { margin-bottom: 1rem; }
#tabular-addad5fa08 .tabular-page-footer { margin-top: 1rem; }
#tabular-addad5fa08 .tabular-page-header-left, #tabular-addad5fa08 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-addad5fa08 .tabular-page-header-center, #tabular-addad5fa08 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-addad5fa08 .tabular-page-header-right, #tabular-addad5fa08 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-addad5fa08 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-addad5fa08 .tabular-table tr { page-break-inside: avoid; } #tabular-addad5fa08 .tabular-page-header, #tabular-addad5fa08 .tabular-page-footer { display: none; } #tabular-addad5fa08 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-addad5fa08 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-addad5fa08 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.3.1
Adverse Events by SOC and PT
Safety Population
 



SOC / PT
```
