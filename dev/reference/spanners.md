# Add spanning headers (spanners) above the column labels

A spanner is a label over several columns, a spanning header in SAS
terms. The column labels themselves come from
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md).
Each named argument is one spanner, also called a band; the value is
either a character vector of column names (leaf band) or a named list of
further bands (inner band). Nesting depth is arbitrary — the engine
renders one band row per depth level, with each cell spanning the
columns of its leaves.

## Usage

``` r
spanners(.spec, ...)
```

## Arguments

- .spec:

  *The `tabular_spec` to attach the header tree to.*
  `<tabular_spec>: required`. Dot-prefixed so R's partial argument
  matching cannot accidentally bind a short user-supplied band label in
  `...` to the spec slot.

- ...:

  *Named header bands.* Each name is the band label (must be non-blank);
  each value is either:

  - a **character vector** of data-column names — leaf band, or

  - a **named list** whose entries follow the same recursive pattern —
    inner band.

  Inside a nested-list value, an unnamed character-vector entry declares
  a passthrough leaf (see the Passthrough section below).

  **Restriction:** Every column referenced must exist in `.spec@data`. A
  column may appear under at most one leaf. Names must be unique within
  one `spanners()` call. **Tip:** Pass `spanners()` with no arguments to
  clear the tree. **Tip:** For a label held in a variable, write
  `!!my_label := c("a", "b")`.

## Value

*The updated `tabular_spec`.* Continue chaining with
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md),
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md).

## Details

**Replace, not stack.** A second `spanners()` call REPLACES the prior
tree — header structure is a single spec, not a stackable list. Call
with no arguments to clear the tree.

**Strict label rule.** Every declared band label must carry visible text
— empty strings, NA, and whitespace-only labels are rejected at every
nesting level. This is stricter than
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md),
which DOES accept empty labels (a row-label column with no header text
is a legitimate clinical case). A silently-blank band would be a layout
artefact.

**Uncovered columns render naked.** Columns not referenced under any
band render with their column label only — no extra band row above them.
This is the canonical pattern for row-label columns (`variable`, `soc`,
`stat_label`).

**Multi-line band labels.** Embed `\n` in a band label for a two-line
band cell (arm name on row 1, BigN on row 2).

**Styling and notes.** `style(part = "spanner")` and
`footnote(part = "spanner")` reach one spanner by its label, a level by
its number (1 is just above the column labels), or the spanners over the
columns in `cols`.

**Spanner underline trim (backend limitation).** Each spanner's
underline is trimmed at both ends, booktabs `\cmidrule(lr)` style, so
adjacent spanners are separated by a visible gap rather than merging
into one continuous line. PDF / LaTeX (tabularray `leftpos`/`rightpos`)
and HTML (an inset rule) render the trim natively. RTF and DOCX cannot
inset a cell border horizontally, so there the spanner underline spans
the full band width (adjacent spanner rules abut). This is a known,
documented limitation of the OOXML / RTF cell-border model, not a bug.

## Passthrough leaves inside a nested band

Inside a nested-list value, a child entry may be **unnamed** — the entry
is then a character vector of column names that sit directly under the
parent with no intermediate band at this depth. Use this when one column
under a band has no sub-grouping while its siblings do. The strict-label
rule still applies to every declared band; an unnamed passthrough is NOT
a band with a missing label — it is "no band declared at this depth for
this column."

## See also

**Companion verb:**
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
sets per-column labels — the leaf-row header text that sits below the
band rows this verb builds.

**Sibling build verbs:**
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md),
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md),
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md).

**Entry / terminal verbs:**
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md),
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md),
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md).

**Inline label formatting:**
[`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md),
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md).

## Examples

``` r
# ---- Example 1: Single "Treatment Group" band over four arms ----
#
# AE-by-SOC/PT table with one flat band labelled "Treatment Group"
# spanning the four arm columns and the Total column. The
# row-label column (`soc`) sits to the left of the band with no
# header covering it — the canonical clinical layout.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_aesocpt,
  titles = c(
    "Table 14.3.1",
    "Adverse Events by System Organ Class and Preferred Term",
    "Safety Population"
  ),
  footnotes = "Subjects are counted once per SOC and once per PT."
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
  define_cols(term, indent = "indent_level") |>
  define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
  define_cols(placebo:Total, big_n = n) |>
  spanners(
    "Treatment Group" = c("placebo", "drug_50", "drug_100", "Total")
  ) |>
  sort_rows(by = c("soc_n", "n_total"), descending = c(TRUE, TRUE))

#tabular-851bb9d418 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-851bb9d418 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-851bb9d418 p { line-height: inherit; }
#tabular-851bb9d418 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-851bb9d418 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-851bb9d418 .tabular-pad { margin: 0; line-height: 1; }
#tabular-851bb9d418 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-851bb9d418 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-851bb9d418 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-851bb9d418 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-851bb9d418 .tabular-table th, #tabular-851bb9d418 .tabular-table td { padding: 0 .6rem; }
#tabular-851bb9d418 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-851bb9d418 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-851bb9d418 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-851bb9d418 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-851bb9d418 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-851bb9d418 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-851bb9d418 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-851bb9d418 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-851bb9d418 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-851bb9d418 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-851bb9d418 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-851bb9d418 .tabular-table tbody tr td { border-top: none; }
#tabular-851bb9d418 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-851bb9d418 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-851bb9d418 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-851bb9d418 .tabular-subgroup-label { font-weight: 600; }
#tabular-851bb9d418 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-851bb9d418 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-851bb9d418 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-851bb9d418 .tabular-blank-row td { padding: 0; border: none; }
#tabular-851bb9d418 .tabular-value { white-space: nowrap; }
#tabular-851bb9d418 .text-left { text-align: left; }
#tabular-851bb9d418 .text-center { text-align: center; }
#tabular-851bb9d418 .text-right { text-align: right; }
#tabular-851bb9d418 .tabular-table thead th.text-left { text-align: left; }
#tabular-851bb9d418 .tabular-table thead th.text-center { text-align: center; }
#tabular-851bb9d418 .tabular-table thead th.text-right { text-align: right; }
#tabular-851bb9d418 .tabular-table td.text-left { text-align: left; }
#tabular-851bb9d418 .tabular-table td.text-center { text-align: center; }
#tabular-851bb9d418 .tabular-table td.text-right { text-align: right; }
#tabular-851bb9d418 .valign-top, #tabular-851bb9d418 .tabular-table td.valign-top, #tabular-851bb9d418 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-851bb9d418 .valign-middle, #tabular-851bb9d418 .tabular-table td.valign-middle, #tabular-851bb9d418 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-851bb9d418 .valign-bottom, #tabular-851bb9d418 .tabular-table td.valign-bottom, #tabular-851bb9d418 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-851bb9d418 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-851bb9d418 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-851bb9d418 .tabular-page-break-row { display: none; }
#tabular-851bb9d418 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-851bb9d418 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-851bb9d418 .tabular-page-header, #tabular-851bb9d418 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-851bb9d418 .tabular-page-header { margin-bottom: 1rem; }
#tabular-851bb9d418 .tabular-page-footer { margin-top: 1rem; }
#tabular-851bb9d418 .tabular-page-header-left, #tabular-851bb9d418 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-851bb9d418 .tabular-page-header-center, #tabular-851bb9d418 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-851bb9d418 .tabular-page-header-right, #tabular-851bb9d418 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-851bb9d418 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-851bb9d418 .tabular-table tr { page-break-inside: avoid; } #tabular-851bb9d418 .tabular-page-header, #tabular-851bb9d418 .tabular-page-footer { display: none; } #tabular-851bb9d418 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-851bb9d418 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-851bb9d418 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.3.1
Adverse Events by System Organ Class and Preferred Term
Safety Population
 



```
