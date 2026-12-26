# Vital-signs summary

Pre-summarised vital-signs stats. Four parameters (SYSBP, DIABP, PULSE,
TEMP) at four visits (Baseline, Week 8, Week 16, End of Treatment), each
producing four statistic rows (`n`, `Mean (SD)`, `Median`, `Min, Max`).
The 4 x 4 x 4 grid makes this dataset a natural fit for
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
examples — 64 rows comfortably exceed a single page under typical
clinical row-per-page settings.

## Usage

``` r
cdisc_saf_vital
```

## Format

A data frame with 64 rows and 7 columns:

- `paramcd`:

  CDISC parameter code (`SYSBP` / `DIABP` / `PULSE` / `TEMP`). Repeats
  across visit and statistic; use
  [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  to collapse.

- `param`:

  Decoded parameter name.

- `visit`:

  Analysis visit label (`"Baseline"` / `"Week 8"` / `"Week 16"` /
  `"End of Treatment"`).

- `stat_label`:

  Statistic label.

- `placebo`, `drug_50`, `drug_100`:

  Per-arm cell text.

## Source

Derived in `data-raw/bundle-demo.R` from
[`pharmaverseadam::advs`](https://pharmaverse.github.io/pharmaverseadam/reference/advs.html).

## See also

[cdisc_saf_n](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
for BigN denominators.

## Examples

``` r
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
tabular(
  cdisc_saf_vital,
  titles = c(
    "Table 14.4.1",
    "Vital Signs Summary at Baseline and End of Treatment",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      param = "Parameter",
      visit = "Visit",
      stat_label = "Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(paramcd, visible = FALSE) |>
  define_cols(placebo:drug_100, align = "decimal", big_n = n[names(n) != "Total"])

#tabular-0fe378e4d1 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-0fe378e4d1 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-0fe378e4d1 p { line-height: inherit; }
#tabular-0fe378e4d1 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-0fe378e4d1 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-0fe378e4d1 .tabular-pad { margin: 0; line-height: 1; }
#tabular-0fe378e4d1 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-0fe378e4d1 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-0fe378e4d1 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-0fe378e4d1 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-0fe378e4d1 .tabular-table th, #tabular-0fe378e4d1 .tabular-table td { padding: 0 .6rem; }
#tabular-0fe378e4d1 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-0fe378e4d1 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-0fe378e4d1 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-0fe378e4d1 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-0fe378e4d1 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-0fe378e4d1 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-0fe378e4d1 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-0fe378e4d1 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-0fe378e4d1 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-0fe378e4d1 .tabular-table tbody tr td { border-top: none; }
#tabular-0fe378e4d1 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-0fe378e4d1 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-0fe378e4d1 .tabular-subgroup-label { font-weight: 600; }
#tabular-0fe378e4d1 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-0fe378e4d1 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-0fe378e4d1 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-0fe378e4d1 .tabular-blank-row td { padding: 0; border: none; }
#tabular-0fe378e4d1 .tabular-value { white-space: nowrap; }
#tabular-0fe378e4d1 .text-left { text-align: left; }
#tabular-0fe378e4d1 .text-center { text-align: center; }
#tabular-0fe378e4d1 .text-right { text-align: right; }
#tabular-0fe378e4d1 .tabular-table thead th.text-left { text-align: left; }
#tabular-0fe378e4d1 .tabular-table thead th.text-center { text-align: center; }
#tabular-0fe378e4d1 .tabular-table thead th.text-right { text-align: right; }
#tabular-0fe378e4d1 .tabular-table td.text-left { text-align: left; }
#tabular-0fe378e4d1 .tabular-table td.text-center { text-align: center; }
#tabular-0fe378e4d1 .tabular-table td.text-right { text-align: right; }
#tabular-0fe378e4d1 .valign-top, #tabular-0fe378e4d1 .tabular-table td.valign-top, #tabular-0fe378e4d1 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-0fe378e4d1 .valign-middle, #tabular-0fe378e4d1 .tabular-table td.valign-middle, #tabular-0fe378e4d1 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-0fe378e4d1 .valign-bottom, #tabular-0fe378e4d1 .tabular-table td.valign-bottom, #tabular-0fe378e4d1 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-0fe378e4d1 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-0fe378e4d1 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-0fe378e4d1 .tabular-page-break-row { display: none; }
#tabular-0fe378e4d1 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-0fe378e4d1 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-0fe378e4d1 .tabular-page-header, #tabular-0fe378e4d1 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-0fe378e4d1 .tabular-page-header { margin-bottom: 1rem; }
#tabular-0fe378e4d1 .tabular-page-footer { margin-top: 1rem; }
#tabular-0fe378e4d1 .tabular-page-header-left, #tabular-0fe378e4d1 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-0fe378e4d1 .tabular-page-header-center, #tabular-0fe378e4d1 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-0fe378e4d1 .tabular-page-header-right, #tabular-0fe378e4d1 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-0fe378e4d1 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-0fe378e4d1 .tabular-table tr { page-break-inside: avoid; } #tabular-0fe378e4d1 .tabular-page-header, #tabular-0fe378e4d1 .tabular-page-footer { display: none; } #tabular-0fe378e4d1 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-0fe378e4d1 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-0fe378e4d1 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.4.1
Vital Signs Summary at Baseline and End of Treatment
Safety Population
 



Parameter
```
