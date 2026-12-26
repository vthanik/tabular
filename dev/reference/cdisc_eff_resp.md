# Best Overall Response and Response Rates

Pre-summarised efficacy table. Per-arm counts of best overall response
(BOR) per CDISC category, plus derived ORR, CBR, and DCR rate rows each
followed by an exact (Clopper-Pearson) 95% CI row. Four sections (Best
Overall Response, Objective Response Rate, Clinical Benefit Rate,
Disease Control Rate) are encoded via the `groupid` + `group_label` pair
so a single `row_groups(by = "group_label")` synthesises one bold
section band per groupid block; the body rows render below each band,
auto-indented one level by the `"section"` display itself (the stub
needs no `indent` — the section supplies it).

## Usage

``` r
cdisc_eff_resp
```

## Format

A data frame with 13 rows and 7 columns:

- `stat_label`:

  Row label (`"CR"`, `"PR"`, `"SD"`, `"NON-CR/NON-PD"`, `"PD"`, `"NE"`,
  `"MISSING"`, `"ORR (CR + PR)"`, `"95% CI (Clopper-Pearson)"`,
  `"CBR (CR + PR + SD)"`, `"95% CI (Clopper-Pearson)"`,
  `"DCR (CR + PR + SD + NON-CR/NON-PD)"`, `"95% CI (Clopper-Pearson)"`).

- `row_type`:

  `"category"` for BOR categorical rows, `"derived"` for ORR / CBR / DCR
  rate rows, `"ci"` for the paired confidence-interval rows. Hide via
  `define_cols(visible = FALSE)`.

- `placebo`, `drug_50`, `drug_100`:

  Per-arm cell text (`"n (pct)"` on rate rows, `"(lower, upper)"` on CI
  rows).

- `groupid`:

  Integer section id (1 = Best Overall Response, 2 = Objective Response
  Rate, 3 = Clinical Benefit Rate, 4 = Disease Control Rate). Hide via
  `define_cols(visible = FALSE)`; used as the section sort / partition
  key.

- `group_label`:

  Character section label, repeating across every row of its groupid
  block ("Best Overall Response" x7, "Objective Response Rate" x2, ...).
  Drives the engine's
  [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  section-header synthesis.

## Source

Derived in `data-raw/bundle-demo.R` from
[`pharmaverseadam::adrs_onco`](https://pharmaverse.github.io/pharmaverseadam/reference/adrs_onco.html)
filtered to `PARAMCD == "BOR"`.

## See also

[cdisc_eff_n](https://vthanik.github.io/tabular/dev/reference/cdisc_eff_n.md)
for BigN denominators.

## Examples

``` r
# 95% efficacy pattern: four bold section bands (Best Overall
# Response / Objective Response Rate / Clinical Benefit Rate /
# Disease Control Rate), each followed by indented stat rows. The
# source already ships in the right display order, so no sort step
# is needed; `group_label` repeats across every row of its section
# so the engine's `section` mode emits exactly one band per
# section.
ne <- stats::setNames(cdisc_eff_n$n, cdisc_eff_n$arm_short)
tabular(
  cdisc_eff_resp,
  titles = c(
    "Table 14.2.1",
    "Best Overall Response and Response Rates",
    "Efficacy Evaluable Population"
  )
) |>
  define_cols(
    label = c(
      stat_label = "Response",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(c(groupid, row_type), visible = FALSE) |>
  define_cols(placebo:drug_100, align = "decimal", big_n = ne[names(ne) != "Total"]) |>
  row_groups(by = "group_label")

#tabular-3f529fa8f2 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-3f529fa8f2 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-3f529fa8f2 p { line-height: inherit; }
#tabular-3f529fa8f2 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-3f529fa8f2 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-3f529fa8f2 .tabular-pad { margin: 0; line-height: 1; }
#tabular-3f529fa8f2 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-3f529fa8f2 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-3f529fa8f2 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-3f529fa8f2 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-3f529fa8f2 .tabular-table th, #tabular-3f529fa8f2 .tabular-table td { padding: 0 .6rem; }
#tabular-3f529fa8f2 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-3f529fa8f2 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-3f529fa8f2 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-3f529fa8f2 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-3f529fa8f2 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-3f529fa8f2 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-3f529fa8f2 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-3f529fa8f2 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-3f529fa8f2 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-3f529fa8f2 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-3f529fa8f2 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-3f529fa8f2 .tabular-table tbody tr td { border-top: none; }
#tabular-3f529fa8f2 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-3f529fa8f2 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-3f529fa8f2 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-3f529fa8f2 .tabular-subgroup-label { font-weight: 600; }
#tabular-3f529fa8f2 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-3f529fa8f2 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-3f529fa8f2 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-3f529fa8f2 .tabular-blank-row td { padding: 0; border: none; }
#tabular-3f529fa8f2 .tabular-value { white-space: nowrap; }
#tabular-3f529fa8f2 .text-left { text-align: left; }
#tabular-3f529fa8f2 .text-center { text-align: center; }
#tabular-3f529fa8f2 .text-right { text-align: right; }
#tabular-3f529fa8f2 .tabular-table thead th.text-left { text-align: left; }
#tabular-3f529fa8f2 .tabular-table thead th.text-center { text-align: center; }
#tabular-3f529fa8f2 .tabular-table thead th.text-right { text-align: right; }
#tabular-3f529fa8f2 .tabular-table td.text-left { text-align: left; }
#tabular-3f529fa8f2 .tabular-table td.text-center { text-align: center; }
#tabular-3f529fa8f2 .tabular-table td.text-right { text-align: right; }
#tabular-3f529fa8f2 .valign-top, #tabular-3f529fa8f2 .tabular-table td.valign-top, #tabular-3f529fa8f2 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-3f529fa8f2 .valign-middle, #tabular-3f529fa8f2 .tabular-table td.valign-middle, #tabular-3f529fa8f2 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-3f529fa8f2 .valign-bottom, #tabular-3f529fa8f2 .tabular-table td.valign-bottom, #tabular-3f529fa8f2 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-3f529fa8f2 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-3f529fa8f2 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-3f529fa8f2 .tabular-page-break-row { display: none; }
#tabular-3f529fa8f2 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-3f529fa8f2 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-3f529fa8f2 .tabular-page-header, #tabular-3f529fa8f2 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-3f529fa8f2 .tabular-page-header { margin-bottom: 1rem; }
#tabular-3f529fa8f2 .tabular-page-footer { margin-top: 1rem; }
#tabular-3f529fa8f2 .tabular-page-header-left, #tabular-3f529fa8f2 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-3f529fa8f2 .tabular-page-header-center, #tabular-3f529fa8f2 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-3f529fa8f2 .tabular-page-header-right, #tabular-3f529fa8f2 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-3f529fa8f2 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-3f529fa8f2 .tabular-table tr { page-break-inside: avoid; } #tabular-3f529fa8f2 .tabular-page-header, #tabular-3f529fa8f2 .tabular-page-footer { display: none; } #tabular-3f529fa8f2 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-3f529fa8f2 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-3f529fa8f2 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.2.1
Best Overall Response and Response Rates
Efficacy Evaluable Population
 



Response
```
