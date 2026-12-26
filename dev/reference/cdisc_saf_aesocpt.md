# Adverse events by System Organ Class and Preferred Term

Pre-summarised AE-by-SOC/PT table. Interleaved row order: overall "any
TEAE" row first, then per-SOC blocks where each SOC row is followed by
its preferred-term detail rows. Top 10 SOCs and top 5 PTs per SOC are
kept; `row_type` marks the role of each row and `indent_level` carries
the canonical depth (0 for overall and SOC, 1 for PT) so the downstream
pipeline drives the SOC -\> PT indent via
`define_cols(indent = "indent_level")` without reconstructing it in
every script. The richer SOC × PT slice exercises
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
and the engine's horizontal-panel splitter end-to-end on a realistic
submission shell.

## Usage

``` r
cdisc_saf_aesocpt
```

## Format

A data frame with 61 rows and 10 columns:

- `soc`:

  System Organ Class label. Repeats across the SOC's PT rows; hide via
  `define_cols(visible = FALSE)` once `term` carries the same SOC text
  on SOC rows.

- `term`:

  The row's display text. Equal to `soc` on the overall and SOC-summary
  rows; equal to the preferred-term name on PT detail rows. Promoted to
  the primary display column — pair with `indent = "indent_level"` to
  drive the SOC -\> PT indent.

- `row_type`:

  One of `"overall"`, `"soc"`, `"pt"`. Partition marker; hide via
  `define_cols(visible = FALSE)`.

- `indent_level`:

  Integer depth (0 on overall and SOC rows, 1 on PT rows). Consumed by
  `define_cols(indent = "indent_level")` on the `term` column; the
  engine auto-hides this column at resolve time.

- `n_total`:

  Integer. The row's own subject count — overall TEAE count on the
  overall row, the SOC's count on each SOC row, the PT's count on each
  PT row. Inner sort key.

- `soc_n`:

  Integer. The parent SOC's count, broadcast to every row in that SOC's
  cluster (SOC row + its PT children) so a descending sort on `soc_n`
  keeps PTs grouped under their parent. On the overall row, equal to the
  overall TEAE count. Outer sort key.

- `placebo`:

  Placebo arm cell text (`"n (pct)"`).

- `drug_50`, `drug_100`:

  Drug arms cell text.

- `Total`:

  Pooled-across-arms cell text.

## Source

Derived in `data-raw/bundle-demo.R` from
[`pharmaverseadam::adae`](https://pharmaverse.github.io/pharmaverseadam/reference/adae.html).
Filtered to the top 10 SOCs by total incidence and the top 5 PTs per
SOC. Body rows are pre-sorted with the cards-style two-level rule
(`arrange(desc(soc_n), soc, desc(n_total))`) so the canonical render
order is already baked in; the render-time
`sort_rows(by = c("soc_n", "n_total"), descending = c(TRUE, TRUE))`
reproduces it via stable sort.

## See also

[cdisc_saf_aesocpt_ard](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_aesocpt_ard.md)
for the hierarchical long ARD;
[cdisc_saf_n](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
for BigN denominators.

## Examples

``` r
# 95% safety pattern: SOC/PT table where `term` carries SOC text
# on SOC rows and PT text on PT rows, indented by `indent_level`.
# `soc` / `row_type` / `n_total` / `soc_n` ride along as hidden
# partition + sort keys. `sort_rows(soc_n, n_total)` clusters PTs
# under their parent SOC and orders both levels by descending count.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_aesocpt,
  titles = c(
    "Table 14.3.1",
    "Adverse Events by SOC and Preferred Term",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      term = "SOC / PT",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(term, align = "left", indent = "indent_level") |>
  define_cols(c(soc, row_type, n_total, soc_n), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  sort_rows(
    by = c("soc_n", "n_total"),
    descending = c(TRUE, TRUE)
  )

#tabular-ee50fa5386 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-ee50fa5386 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-ee50fa5386 p { line-height: inherit; }
#tabular-ee50fa5386 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-ee50fa5386 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-ee50fa5386 .tabular-pad { margin: 0; line-height: 1; }
#tabular-ee50fa5386 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-ee50fa5386 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-ee50fa5386 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-ee50fa5386 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-ee50fa5386 .tabular-table th, #tabular-ee50fa5386 .tabular-table td { padding: 0 .6rem; }
#tabular-ee50fa5386 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-ee50fa5386 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-ee50fa5386 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-ee50fa5386 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-ee50fa5386 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-ee50fa5386 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-ee50fa5386 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ee50fa5386 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ee50fa5386 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ee50fa5386 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-ee50fa5386 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-ee50fa5386 .tabular-table tbody tr td { border-top: none; }
#tabular-ee50fa5386 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-ee50fa5386 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-ee50fa5386 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-ee50fa5386 .tabular-subgroup-label { font-weight: 600; }
#tabular-ee50fa5386 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-ee50fa5386 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-ee50fa5386 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-ee50fa5386 .tabular-blank-row td { padding: 0; border: none; }
#tabular-ee50fa5386 .tabular-value { white-space: nowrap; }
#tabular-ee50fa5386 .text-left { text-align: left; }
#tabular-ee50fa5386 .text-center { text-align: center; }
#tabular-ee50fa5386 .text-right { text-align: right; }
#tabular-ee50fa5386 .tabular-table thead th.text-left { text-align: left; }
#tabular-ee50fa5386 .tabular-table thead th.text-center { text-align: center; }
#tabular-ee50fa5386 .tabular-table thead th.text-right { text-align: right; }
#tabular-ee50fa5386 .tabular-table td.text-left { text-align: left; }
#tabular-ee50fa5386 .tabular-table td.text-center { text-align: center; }
#tabular-ee50fa5386 .tabular-table td.text-right { text-align: right; }
#tabular-ee50fa5386 .valign-top, #tabular-ee50fa5386 .tabular-table td.valign-top, #tabular-ee50fa5386 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-ee50fa5386 .valign-middle, #tabular-ee50fa5386 .tabular-table td.valign-middle, #tabular-ee50fa5386 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-ee50fa5386 .valign-bottom, #tabular-ee50fa5386 .tabular-table td.valign-bottom, #tabular-ee50fa5386 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-ee50fa5386 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-ee50fa5386 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-ee50fa5386 .tabular-page-break-row { display: none; }
#tabular-ee50fa5386 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-ee50fa5386 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-ee50fa5386 .tabular-page-header, #tabular-ee50fa5386 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-ee50fa5386 .tabular-page-header { margin-bottom: 1rem; }
#tabular-ee50fa5386 .tabular-page-footer { margin-top: 1rem; }
#tabular-ee50fa5386 .tabular-page-header-left, #tabular-ee50fa5386 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-ee50fa5386 .tabular-page-header-center, #tabular-ee50fa5386 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-ee50fa5386 .tabular-page-header-right, #tabular-ee50fa5386 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-ee50fa5386 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-ee50fa5386 .tabular-table tr { page-break-inside: avoid; } #tabular-ee50fa5386 .tabular-page-header, #tabular-ee50fa5386 .tabular-page-footer { display: none; } #tabular-ee50fa5386 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-ee50fa5386 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-ee50fa5386 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.3.1
Adverse Events by SOC and Preferred Term
Safety Population
 



SOC / PT
```
