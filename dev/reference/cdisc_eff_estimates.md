# Treatment-effect estimates by model

Four competing efficacy models with their treatment-effect point
estimate, 95% confidence-interval bounds, and nominal p-value. Shaped as
a numeric-cell table (one row per model) rather than the usual
pre-formatted character cells, so it exercises the
`define_cols(format = ...)` + `define_cols(na_text = ...)` cascade. One
row (`MMRM`) carries `NA` CI bounds to demonstrate `na_text`.

## Usage

``` r
cdisc_eff_estimates
```

## Format

A data frame with 4 rows and 5 columns:

- `model`:

  Model name (`"ANCOVA"`, `"MMRM"`, `"Cox PH"`,
  `"Bootstrap (1000 reps)"`).

- `estimate`:

  Numeric point estimate.

- `lower_ci`, `upper_ci`:

  Numeric 95% CI bounds. The MMRM row has `NA` bounds.

- `p_value`:

  Nominal p-value (numeric).

## Source

Synthetic estimates following the
`_archive/.../arframe-examples/tables/tte-summary.qmd` and
`efficacy-bor.qmd` shapes. Not derived from any patient-level data —
illustrative values only.

## See also

[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
for the formatting cascade these values exercise.

## Examples

``` r
# Numeric-cell efficacy table — format = "%.2f" pins precision,
# na_text = "--" renders the MMRM row's NA bounds as dashes.
tabular(cdisc_eff_estimates, titles = "Treatment-effect estimates by model") |>
  define_cols(
    label = c(
      model = "Model",
      estimate = "Estimate",
      lower_ci = "Lower\n95% CI",
      upper_ci = "Upper\n95% CI",
      p_value = "p-value"
    )
  ) |>
  define_cols(estimate:upper_ci, format = "%.2f", na_text = "--") |>
  define_cols(p_value, format = "%.4f") |>
  define_cols(-model, align = "decimal")

#tabular-b97546890a { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-b97546890a .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b97546890a p { line-height: inherit; }
#tabular-b97546890a .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-b97546890a .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-b97546890a .tabular-pad { margin: 0; line-height: 1; }
#tabular-b97546890a .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-b97546890a .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-b97546890a .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-b97546890a .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-b97546890a .tabular-table th, #tabular-b97546890a .tabular-table td { padding: 0 .6rem; }
#tabular-b97546890a .tabular-table td { text-align: left; vertical-align: top; }
#tabular-b97546890a .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-b97546890a .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-b97546890a .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-b97546890a .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b97546890a .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b97546890a .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b97546890a .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-b97546890a .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-b97546890a .tabular-table tbody tr td { border-top: none; }
#tabular-b97546890a .tabular-table thead th.tabular-band { text-align: center; }
#tabular-b97546890a .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-b97546890a .tabular-subgroup-label { font-weight: 600; }
#tabular-b97546890a .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-b97546890a .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-b97546890a .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-b97546890a .tabular-blank-row td { padding: 0; border: none; }
#tabular-b97546890a .tabular-value { white-space: nowrap; }
#tabular-b97546890a .text-left { text-align: left; }
#tabular-b97546890a .text-center { text-align: center; }
#tabular-b97546890a .text-right { text-align: right; }
#tabular-b97546890a .tabular-table thead th.text-left { text-align: left; }
#tabular-b97546890a .tabular-table thead th.text-center { text-align: center; }
#tabular-b97546890a .tabular-table thead th.text-right { text-align: right; }
#tabular-b97546890a .tabular-table td.text-left { text-align: left; }
#tabular-b97546890a .tabular-table td.text-center { text-align: center; }
#tabular-b97546890a .tabular-table td.text-right { text-align: right; }
#tabular-b97546890a .valign-top, #tabular-b97546890a .tabular-table td.valign-top, #tabular-b97546890a .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-b97546890a .valign-middle, #tabular-b97546890a .tabular-table td.valign-middle, #tabular-b97546890a .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-b97546890a .valign-bottom, #tabular-b97546890a .tabular-table td.valign-bottom, #tabular-b97546890a .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-b97546890a .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-b97546890a .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-b97546890a .tabular-page-break-row { display: none; }
#tabular-b97546890a { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-b97546890a .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b97546890a .tabular-page-header, #tabular-b97546890a .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-b97546890a .tabular-page-header { margin-bottom: 1rem; }
#tabular-b97546890a .tabular-page-footer { margin-top: 1rem; }
#tabular-b97546890a .tabular-page-header-left, #tabular-b97546890a .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-b97546890a .tabular-page-header-center, #tabular-b97546890a .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-b97546890a .tabular-page-header-right, #tabular-b97546890a .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-b97546890a .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-b97546890a .tabular-table tr { page-break-inside: avoid; } #tabular-b97546890a .tabular-page-header, #tabular-b97546890a .tabular-page-footer { display: none; } #tabular-b97546890a .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-b97546890a .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-b97546890a .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Treatment-effect estimates by model
 



Model
```
