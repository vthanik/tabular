# Cards ARD for demographics (flat ARD companion)

The same demographics summary as `cdisc_saf_demo`, but in the long
Analysis Results Data (ARD) format produced by
[`cards::ard_stack()`](https://pharmaverse.github.io/cards/reference/ard_stack.html).
One row per (treatment arm, variable, statistic). Shipped as a teaching
dataset that shows the upstream shape users typically have when they
start from `cards`. Convert it to the wide form
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
accepts via
[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
— tabular itself does **not** consume the long ARD format, since
pre-summarised wide data is the package boundary.

## Usage

``` r
cdisc_saf_demo_ard
```

## Format

A `card`-classed tibble with columns `group1`, `group1_level`,
`variable`, `variable_level`, `context`, `stat_name`, `stat_label`,
`stat`. `group1 == "TRT01A"` and `group1_level` carries the original
pharmaverseadam arm labels (`"Placebo"`, `"Xanomeline Low Dose"`,
`"Xanomeline High Dose"`). `cards::ard_stack(.overall = TRUE)` adds
overall rows with `group1_level = NA`;
[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
renders those into a `Total` column.

## Source

Derived in `data-raw/bundle-demo.R` via
`cards::ard_stack(.by = "TRT01A", .overall = TRUE)` over
[`pharmaverseadam::adsl`](https://pharmaverse.github.io/pharmaverseadam/reference/adsl.html).

## Details

Continuous variables: `AGE`, `WEIGHT`, `HEIGHT`, `BMI` (each emitting
`N`, `mean`, `sd`, `median`, `p25`, `p75`, `min`, `max`). Categorical
variables: `AGEGR1`, `SEX`, `RACE`, `ETHNIC`, `BMI_CAT` (each emitting
`n`, `N`, `p`).

This is the package's canonical **flat ARD** demo. Its hierarchical
counterpart is
[cdisc_saf_aesocpt_ard](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_aesocpt_ard.md);
together they cover both shapes
[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
must handle.

## See also

[`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
for the long-to-wide bridge;
[cdisc_saf_demo](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_demo.md)
for the wide companion.

## Examples

``` r
# 95% demographics pattern: cards ARD -> wide -> rendered table.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
cdisc_saf_demo_ard |>
  pivot_across(
    statistic = list(
      continuous  = "{mean} ({sd})",
      categorical = "{n} ({p}%)"
    ),
    label = c(AGE = "Age (years)", SEX = "Sex", RACE = "Race")
  ) |>
  tabular(
    titles = c(
      "Table 14.1.1",
      "Demographics",
      "Safety Population"
    )
  )

#tabular-f55aedf2c4 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-f55aedf2c4 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-f55aedf2c4 p { line-height: inherit; }
#tabular-f55aedf2c4 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-f55aedf2c4 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-f55aedf2c4 .tabular-pad { margin: 0; line-height: 1; }
#tabular-f55aedf2c4 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-f55aedf2c4 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-f55aedf2c4 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-f55aedf2c4 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-f55aedf2c4 .tabular-table th, #tabular-f55aedf2c4 .tabular-table td { padding: 0 .6rem; }
#tabular-f55aedf2c4 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-f55aedf2c4 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-f55aedf2c4 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-f55aedf2c4 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-f55aedf2c4 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-f55aedf2c4 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-f55aedf2c4 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-f55aedf2c4 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-f55aedf2c4 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-f55aedf2c4 .tabular-table tbody tr td { border-top: none; }
#tabular-f55aedf2c4 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-f55aedf2c4 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-f55aedf2c4 .tabular-subgroup-label { font-weight: 600; }
#tabular-f55aedf2c4 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-f55aedf2c4 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-f55aedf2c4 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-f55aedf2c4 .tabular-blank-row td { padding: 0; border: none; }
#tabular-f55aedf2c4 .tabular-value { white-space: nowrap; }
#tabular-f55aedf2c4 .text-left { text-align: left; }
#tabular-f55aedf2c4 .text-center { text-align: center; }
#tabular-f55aedf2c4 .text-right { text-align: right; }
#tabular-f55aedf2c4 .tabular-table thead th.text-left { text-align: left; }
#tabular-f55aedf2c4 .tabular-table thead th.text-center { text-align: center; }
#tabular-f55aedf2c4 .tabular-table thead th.text-right { text-align: right; }
#tabular-f55aedf2c4 .tabular-table td.text-left { text-align: left; }
#tabular-f55aedf2c4 .tabular-table td.text-center { text-align: center; }
#tabular-f55aedf2c4 .tabular-table td.text-right { text-align: right; }
#tabular-f55aedf2c4 .valign-top, #tabular-f55aedf2c4 .tabular-table td.valign-top, #tabular-f55aedf2c4 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-f55aedf2c4 .valign-middle, #tabular-f55aedf2c4 .tabular-table td.valign-middle, #tabular-f55aedf2c4 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-f55aedf2c4 .valign-bottom, #tabular-f55aedf2c4 .tabular-table td.valign-bottom, #tabular-f55aedf2c4 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-f55aedf2c4 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-f55aedf2c4 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-f55aedf2c4 .tabular-page-break-row { display: none; }
#tabular-f55aedf2c4 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-f55aedf2c4 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-f55aedf2c4 .tabular-page-header, #tabular-f55aedf2c4 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-f55aedf2c4 .tabular-page-header { margin-bottom: 1rem; }
#tabular-f55aedf2c4 .tabular-page-footer { margin-top: 1rem; }
#tabular-f55aedf2c4 .tabular-page-header-left, #tabular-f55aedf2c4 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-f55aedf2c4 .tabular-page-header-center, #tabular-f55aedf2c4 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-f55aedf2c4 .tabular-page-header-right, #tabular-f55aedf2c4 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-f55aedf2c4 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-f55aedf2c4 .tabular-table tr { page-break-inside: avoid; } #tabular-f55aedf2c4 .tabular-page-header, #tabular-f55aedf2c4 .tabular-page-footer { display: none; } #tabular-f55aedf2c4 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-f55aedf2c4 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-f55aedf2c4 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.1.1
Demographics
Safety Population
 



variable
```
