# Efficacy-population BigN per arm

Per-arm subject counts (BigN) for the efficacy population used by
`cdisc_eff_resp` / `eff_resp_card` — subjects with a `BOR` record in
[`pharmaverseadam::adrs_onco`](https://pharmaverse.github.io/pharmaverseadam/reference/adrs_onco.html).
Same two-column naming convention as `cdisc_saf_n`; the totals differ
from `cdisc_saf_n` because not every safety-pop subject contributes a
best-overall-response record.

## Usage

``` r
cdisc_eff_n
```

## Format

A data frame with 4 rows and 3 columns; same schema as
[cdisc_saf_n](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
(`arm`, `arm_short`, `n`).

## Source

Derived in `data-raw/bundle-demo.R` from the per-arm BOR denominator
computed inside the `cdisc_eff_resp` pipeline.

## See also

[cdisc_saf_n](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
for the safety-population counterpart.

## Examples

``` r
# Efficacy BigN joined into column headers.
ne <- stats::setNames(cdisc_eff_n$n, cdisc_eff_n$arm_short)
tabular(cdisc_eff_resp[c("stat_label", "placebo", "drug_50", "drug_100")]) |>
  define_cols(placebo:drug_100, big_n = ne[names(ne) != "Total"])

#tabular-fe9f02bf82 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-fe9f02bf82 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-fe9f02bf82 p { line-height: inherit; }
#tabular-fe9f02bf82 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-fe9f02bf82 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-fe9f02bf82 .tabular-pad { margin: 0; line-height: 1; }
#tabular-fe9f02bf82 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-fe9f02bf82 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-fe9f02bf82 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-fe9f02bf82 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-fe9f02bf82 .tabular-table th, #tabular-fe9f02bf82 .tabular-table td { padding: 0 .6rem; }
#tabular-fe9f02bf82 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-fe9f02bf82 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-fe9f02bf82 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-fe9f02bf82 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-fe9f02bf82 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-fe9f02bf82 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-fe9f02bf82 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-fe9f02bf82 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-fe9f02bf82 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-fe9f02bf82 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-fe9f02bf82 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-fe9f02bf82 .tabular-table tbody tr td { border-top: none; }
#tabular-fe9f02bf82 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-fe9f02bf82 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-fe9f02bf82 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-fe9f02bf82 .tabular-subgroup-label { font-weight: 600; }
#tabular-fe9f02bf82 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-fe9f02bf82 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-fe9f02bf82 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-fe9f02bf82 .tabular-blank-row td { padding: 0; border: none; }
#tabular-fe9f02bf82 .tabular-value { white-space: nowrap; }
#tabular-fe9f02bf82 .text-left { text-align: left; }
#tabular-fe9f02bf82 .text-center { text-align: center; }
#tabular-fe9f02bf82 .text-right { text-align: right; }
#tabular-fe9f02bf82 .tabular-table thead th.text-left { text-align: left; }
#tabular-fe9f02bf82 .tabular-table thead th.text-center { text-align: center; }
#tabular-fe9f02bf82 .tabular-table thead th.text-right { text-align: right; }
#tabular-fe9f02bf82 .tabular-table td.text-left { text-align: left; }
#tabular-fe9f02bf82 .tabular-table td.text-center { text-align: center; }
#tabular-fe9f02bf82 .tabular-table td.text-right { text-align: right; }
#tabular-fe9f02bf82 .valign-top, #tabular-fe9f02bf82 .tabular-table td.valign-top, #tabular-fe9f02bf82 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-fe9f02bf82 .valign-middle, #tabular-fe9f02bf82 .tabular-table td.valign-middle, #tabular-fe9f02bf82 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-fe9f02bf82 .valign-bottom, #tabular-fe9f02bf82 .tabular-table td.valign-bottom, #tabular-fe9f02bf82 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-fe9f02bf82 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-fe9f02bf82 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-fe9f02bf82 .tabular-page-break-row { display: none; }
#tabular-fe9f02bf82 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-fe9f02bf82 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-fe9f02bf82 .tabular-page-header, #tabular-fe9f02bf82 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-fe9f02bf82 .tabular-page-header { margin-bottom: 1rem; }
#tabular-fe9f02bf82 .tabular-page-footer { margin-top: 1rem; }
#tabular-fe9f02bf82 .tabular-page-header-left, #tabular-fe9f02bf82 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-fe9f02bf82 .tabular-page-header-center, #tabular-fe9f02bf82 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-fe9f02bf82 .tabular-page-header-right, #tabular-fe9f02bf82 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-fe9f02bf82 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-fe9f02bf82 .tabular-table tr { page-break-inside: avoid; } #tabular-fe9f02bf82 .tabular-page-header, #tabular-fe9f02bf82 .tabular-page-footer { display: none; } #tabular-fe9f02bf82 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-fe9f02bf82 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-fe9f02bf82 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }




stat_label
```
