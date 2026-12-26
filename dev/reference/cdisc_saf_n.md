# Safety-population BigN per arm

Per-arm subject counts (BigN) for the safety population, plus a `Total`
row. Turn it into a named vector and pass that to
`define_cols(big_n = )` to print the counts in the column headers.

## Usage

``` r
cdisc_saf_n
```

## Format

A data frame with 4 rows and 3 columns:

- `arm`:

  Raw pharmaverseadam arm label (`"Placebo"`, `"Xanomeline Low Dose"`,
  `"Xanomeline High Dose"`, `"Total"`). Matches `group1_level` in the
  `_card` ARDs (so the pivot output's column names match a
  `setNames(cdisc_saf_n$n, cdisc_saf_n$arm)` lookup).

- `arm_short`:

  Renamed label (`"placebo"`, `"drug_50"`, `"drug_100"`, `"Total"`).
  Matches the column names of `cdisc_saf_demo`, `cdisc_saf_ae`,
  `cdisc_saf_aesocpt`, and `cdisc_saf_vital`.

- `n`:

  Integer subject count.

## Source

Derived in `data-raw/bundle-demo.R` from
[`pharmaverseadam::adsl`](https://pharmaverse.github.io/pharmaverseadam/reference/adsl.html)
filtered to `SAFFL == "Y"` and the three CDISCPILOT01 arms.

## Details

Two arm-naming columns are shipped side by side so the same table can
serve both the `_card` ARDs (raw pharmaverseadam labels in
`group1_level`) and the renamed wide datasets (snake-cased arm column
names).

## See also

[cdisc_eff_n](https://vthanik.github.io/tabular/dev/reference/cdisc_eff_n.md)
for the efficacy-population counterpart.

## Examples

``` r
# Use cdisc_saf_n$arm_short when joining into the wide datasets
# (cdisc_saf_demo, cdisc_saf_ae, cdisc_saf_aesocpt, cdisc_saf_vital).
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
tabular(cdisc_saf_demo) |> define_cols(placebo:Total, big_n = n)

#tabular-4551551f80 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-4551551f80 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-4551551f80 p { line-height: inherit; }
#tabular-4551551f80 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-4551551f80 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-4551551f80 .tabular-pad { margin: 0; line-height: 1; }
#tabular-4551551f80 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-4551551f80 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-4551551f80 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-4551551f80 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-4551551f80 .tabular-table th, #tabular-4551551f80 .tabular-table td { padding: 0 .6rem; }
#tabular-4551551f80 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-4551551f80 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-4551551f80 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-4551551f80 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-4551551f80 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-4551551f80 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-4551551f80 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-4551551f80 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-4551551f80 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-4551551f80 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-4551551f80 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-4551551f80 .tabular-table tbody tr td { border-top: none; }
#tabular-4551551f80 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-4551551f80 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-4551551f80 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-4551551f80 .tabular-subgroup-label { font-weight: 600; }
#tabular-4551551f80 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-4551551f80 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-4551551f80 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-4551551f80 .tabular-blank-row td { padding: 0; border: none; }
#tabular-4551551f80 .tabular-value { white-space: nowrap; }
#tabular-4551551f80 .text-left { text-align: left; }
#tabular-4551551f80 .text-center { text-align: center; }
#tabular-4551551f80 .text-right { text-align: right; }
#tabular-4551551f80 .tabular-table thead th.text-left { text-align: left; }
#tabular-4551551f80 .tabular-table thead th.text-center { text-align: center; }
#tabular-4551551f80 .tabular-table thead th.text-right { text-align: right; }
#tabular-4551551f80 .tabular-table td.text-left { text-align: left; }
#tabular-4551551f80 .tabular-table td.text-center { text-align: center; }
#tabular-4551551f80 .tabular-table td.text-right { text-align: right; }
#tabular-4551551f80 .valign-top, #tabular-4551551f80 .tabular-table td.valign-top, #tabular-4551551f80 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-4551551f80 .valign-middle, #tabular-4551551f80 .tabular-table td.valign-middle, #tabular-4551551f80 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-4551551f80 .valign-bottom, #tabular-4551551f80 .tabular-table td.valign-bottom, #tabular-4551551f80 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-4551551f80 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-4551551f80 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-4551551f80 .tabular-page-break-row { display: none; }
#tabular-4551551f80 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-4551551f80 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-4551551f80 .tabular-page-header, #tabular-4551551f80 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-4551551f80 .tabular-page-header { margin-bottom: 1rem; }
#tabular-4551551f80 .tabular-page-footer { margin-top: 1rem; }
#tabular-4551551f80 .tabular-page-header-left, #tabular-4551551f80 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-4551551f80 .tabular-page-header-center, #tabular-4551551f80 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-4551551f80 .tabular-page-header-right, #tabular-4551551f80 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-4551551f80 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-4551551f80 .tabular-table tr { page-break-inside: avoid; } #tabular-4551551f80 .tabular-page-header, #tabular-4551551f80 .tabular-page-footer { display: none; } #tabular-4551551f80 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-4551551f80 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-4551551f80 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }




variable
```
