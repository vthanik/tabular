# Demographics summary, Safety Population

Pre-summarised wide-format demographics suitable for direct passing into
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).
One row per displayed statistic. Three parameter blocks — a deliberately
minimal set covering both summary shapes:

## Usage

``` r
cdisc_saf_demo
```

## Format

A data frame with 11 rows and 6 columns:

- `variable`:

  Display-block label (`"Age (years)"`, `"Sex, n (%)"`,
  `"Race, n (%)"`). Driven by
  [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  to collapse repeat values at render.

- `stat_label`:

  Statistic or level label (`"n"`, `"Mean (SD)"`, `"Median"`, `"M"`,
  `"WHITE"`, ...).

- `placebo`:

  Placebo arm cell text.

- `drug_50`:

  Xanomeline Low Dose (50 mg) arm cell text.

- `drug_100`:

  Xanomeline High Dose (100 mg) arm cell text.

- `Total`:

  Pooled-across-arms cell text.

## Source

Derived in `data-raw/bundle-demo.R` from
[`pharmaverseadam::adsl`](https://pharmaverse.github.io/pharmaverseadam/reference/adsl.html)
filtered to `SAFFL == "Y"` and the three CDISCPILOT01 treatment arms.

## Details

- continuous: `Age (years)` — emitted as `n`, `Mean (SD)`, `Median`,
  `Q1, Q3`, `Min, Max`

- categorical: `Sex`, `Race` — each level rendered as `n (%)`

Shaped for the display-only contract: every cell is the final string
that will appear in the rendered table.

## See also

[cdisc_saf_demo_ard](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_demo_ard.md)
for the long-format ARD companion;
[cdisc_saf_n](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
for the matching BigN denominators.

## Examples

``` r
# 95% safety pattern: demographics table with BigN-embedded
# column labels and CDISC-canonical statistic order.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Demographics and Baseline Characteristics",
    "Safety Population"
  )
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
  define_cols(placebo:Total, align = "decimal", big_n = n)

#tabular-ed24dac136 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-ed24dac136 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-ed24dac136 p { line-height: inherit; }
#tabular-ed24dac136 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-ed24dac136 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-ed24dac136 .tabular-pad { margin: 0; line-height: 1; }
#tabular-ed24dac136 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-ed24dac136 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-ed24dac136 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-ed24dac136 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-ed24dac136 .tabular-table th, #tabular-ed24dac136 .tabular-table td { padding: 0 .6rem; }
#tabular-ed24dac136 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-ed24dac136 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-ed24dac136 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-ed24dac136 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-ed24dac136 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-ed24dac136 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-ed24dac136 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ed24dac136 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ed24dac136 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ed24dac136 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ed24dac136 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-ed24dac136 .tabular-table tbody tr td { border-top: none; }
#tabular-ed24dac136 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-ed24dac136 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-ed24dac136 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-ed24dac136 .tabular-subgroup-label { font-weight: 600; }
#tabular-ed24dac136 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-ed24dac136 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-ed24dac136 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-ed24dac136 .tabular-blank-row td { padding: 0; border: none; }
#tabular-ed24dac136 .tabular-value { white-space: nowrap; }
#tabular-ed24dac136 .text-left { text-align: left; }
#tabular-ed24dac136 .text-center { text-align: center; }
#tabular-ed24dac136 .text-right { text-align: right; }
#tabular-ed24dac136 .tabular-table thead th.text-left { text-align: left; }
#tabular-ed24dac136 .tabular-table thead th.text-center { text-align: center; }
#tabular-ed24dac136 .tabular-table thead th.text-right { text-align: right; }
#tabular-ed24dac136 .tabular-table td.text-left { text-align: left; }
#tabular-ed24dac136 .tabular-table td.text-center { text-align: center; }
#tabular-ed24dac136 .tabular-table td.text-right { text-align: right; }
#tabular-ed24dac136 .valign-top, #tabular-ed24dac136 .tabular-table td.valign-top, #tabular-ed24dac136 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-ed24dac136 .valign-middle, #tabular-ed24dac136 .tabular-table td.valign-middle, #tabular-ed24dac136 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-ed24dac136 .valign-bottom, #tabular-ed24dac136 .tabular-table td.valign-bottom, #tabular-ed24dac136 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-ed24dac136 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-ed24dac136 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-ed24dac136 .tabular-page-break-row { display: none; }
#tabular-ed24dac136 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-ed24dac136 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-ed24dac136 .tabular-page-header, #tabular-ed24dac136 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-ed24dac136 .tabular-page-header { margin-bottom: 1rem; }
#tabular-ed24dac136 .tabular-page-footer { margin-top: 1rem; }
#tabular-ed24dac136 .tabular-page-header-left, #tabular-ed24dac136 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-ed24dac136 .tabular-page-header-center, #tabular-ed24dac136 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-ed24dac136 .tabular-page-header-right, #tabular-ed24dac136 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-ed24dac136 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-ed24dac136 .tabular-table tr { page-break-inside: avoid; } #tabular-ed24dac136 .tabular-page-header, #tabular-ed24dac136 .tabular-page-footer { display: none; } #tabular-ed24dac136 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-ed24dac136 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-ed24dac136 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.1.1
Demographics and Baseline Characteristics
Safety Population
 



Parameter
```
