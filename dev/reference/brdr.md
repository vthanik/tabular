# Border-line specification

Build a small immutable record describing one border line — width,
style, and colour. A `brdr()` value is the stroke you hand to the
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
`rules` knob (one entry per rule name, e.g.
`rules = list(midrule = brdr(width = 0.75))`) or to
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)'s
border arguments (`style(part = "table", border = brdr())`). Successive
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
calls add up, so a one-off rule leaves the others alone.

## Usage

``` r
brdr(width = "thin", style = "solid", color = "ink")
```

## Arguments

- width:

  *Stroke width.*
  `<numeric(1) | character(1)>: default `"thin"`*. Either a numeric in points (>= 0) or one of the four named keywords (`"hairline"`, `"thin"`, `"medium"`, `"thick"\`).

- style:

  *Line style.*
  `<character(1)>: default `"solid"`*. One of `"solid"`, `"dashed"`, `"dotted"`, `"double"`, `"dashdot"`, `"none"\`.

- color:

  *Stroke colour.* `<character(1)>: default `"ink"“. The `"ink"` token
  (resolves to \`#212529\`), a hex (\`"#RRGGBB"\`), a CSS colour name,
  or \`"currentColor"\` to inherit the surrounding text colour.

## Value

*A `tabular_brdr` S3 object* — a length-3 named list suitable for
`preset(rules = list(<rule> = .))` or `style(border_* = .)`.

## Details

**Surface.** A single `tabular_brdr` value is a length-3 named list with
class `"tabular_brdr"`: `list(style, width, color)`. The shape is
identical to the bare triple
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)'s
per-side scalars accept, so the resolver in `R/borders.R` can ingest
either form transparently. Construct with `brdr()`.

**Width keywords.** `width` accepts either a numeric in points (typical
clinical values: 0.25, 0.5, 1, 1.5) or one of the four named keywords:

|              |        |
|--------------|--------|
| keyword      | points |
| `"hairline"` | 0.25   |
| `"thin"`     | 0.5    |
| `"medium"`   | 1      |
| `"thick"`    | 1.5    |

Keywords resolve to numeric points immediately; the constructed value
carries a numeric `width`. Numeric inputs pass through unchanged after a
non-negative check.

For `"double"`, `width` is that of each of the two lines, as in Word;
the gap between them is as wide. PDF files made with LaTeX draw a
vertical double rule as a single line.

**Style enum.** `style` is one of `"solid"` (default), `"dashed"`,
`"dotted"`, `"double"`, `"dashdot"`, `"none"`. `"none"` is the explicit
clear-this-rule sentinel: setting a rule to `brdr(style = "none")` (or
the bare string `"none"`) in
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)`(rules = list(...))`
suppresses the baseline rule that backend would otherwise draw.

**Color.** Hex (`"#212529"`), CSS colour name (`"black"`,
`"slategray"`), the `"ink"` token (default; resolves to the primary rule
ink `#212529`, decoupled from the surrounding text colour so a
recoloured header keeps a neutral rule), or `"currentColor"` (inherit
the surrounding text colour per backend convention — `w:color="auto"` in
DOCX, the document text colour in RTF, the CSS `currentColor` keyword in
HTML).

## See also

**Where to attach:**
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)'s
`rules` knob (one brdr() per rule name) and
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)'s
`border_*` arguments.

**Per-cell predicates:**
[`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
accepts the same per-side `border_<side>_{style,width,color}` triples
without going through `brdr()`.

**Resolver internals:**
[`tabular_classes`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
(`style_node`'s 12 border scalars).

## Examples

``` r
# ---- Example 1: A house-style rule set ----
#
# The `rules` knob takes one brdr() value per rule name. Here a
# thick column-label divider (midrule), a hairline dotted rule
# between body rows (rowrule), and the muted spanner rule dropped.
# Unlisted rules keep their booktabs defaults.
demo_n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
tabular(
  cdisc_saf_ae,
  titles = c(
    "Table 14.3.1",
    "Overall Summary of Adverse Events",
    "Safety Population"
  ),
  footnotes = "Subjects counted once per category."
) |>
  define_cols(
    label = c(
      stat_label = "Category",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(placebo:Total, big_n = demo_n) |>
  preset(
    rules = list(
      midrule = brdr(width = "thick"),
      rowrule = brdr(width = "hairline", style = "dotted"),
      spanrule = "none"
    )
  )

#tabular-b696a0dd3e { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-b696a0dd3e .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b696a0dd3e p { line-height: inherit; }
#tabular-b696a0dd3e .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-b696a0dd3e .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-b696a0dd3e .tabular-pad { margin: 0; line-height: 1; }
#tabular-b696a0dd3e .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-b696a0dd3e .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-b696a0dd3e .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-b696a0dd3e .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-b696a0dd3e .tabular-table th, #tabular-b696a0dd3e .tabular-table td { padding: 0 .6rem; }
#tabular-b696a0dd3e .tabular-table td { text-align: left; vertical-align: top; }
#tabular-b696a0dd3e .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-b696a0dd3e .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-b696a0dd3e .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-b696a0dd3e .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-b696a0dd3e .tabular-table thead tr:last-child th { border-bottom: 1.5pt solid #212529; }
#tabular-b696a0dd3e .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-b696a0dd3e .tabular-table tbody tr td { border-top: none; }
#tabular-b696a0dd3e .tabular-table thead th.tabular-band { text-align: center; }
#tabular-b696a0dd3e .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-b696a0dd3e .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-b696a0dd3e .tabular-subgroup-label { font-weight: 600; }
#tabular-b696a0dd3e .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-b696a0dd3e .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-b696a0dd3e .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-b696a0dd3e .tabular-blank-row td { padding: 0; border: none; }
#tabular-b696a0dd3e .tabular-value { white-space: nowrap; }
#tabular-b696a0dd3e .text-left { text-align: left; }
#tabular-b696a0dd3e .text-center { text-align: center; }
#tabular-b696a0dd3e .text-right { text-align: right; }
#tabular-b696a0dd3e .tabular-table thead th.text-left { text-align: left; }
#tabular-b696a0dd3e .tabular-table thead th.text-center { text-align: center; }
#tabular-b696a0dd3e .tabular-table thead th.text-right { text-align: right; }
#tabular-b696a0dd3e .tabular-table td.text-left { text-align: left; }
#tabular-b696a0dd3e .tabular-table td.text-center { text-align: center; }
#tabular-b696a0dd3e .tabular-table td.text-right { text-align: right; }
#tabular-b696a0dd3e .valign-top, #tabular-b696a0dd3e .tabular-table td.valign-top, #tabular-b696a0dd3e .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-b696a0dd3e .valign-middle, #tabular-b696a0dd3e .tabular-table td.valign-middle, #tabular-b696a0dd3e .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-b696a0dd3e .valign-bottom, #tabular-b696a0dd3e .tabular-table td.valign-bottom, #tabular-b696a0dd3e .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-b696a0dd3e .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-b696a0dd3e .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-b696a0dd3e .tabular-page-break-row { display: none; }
#tabular-b696a0dd3e { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-b696a0dd3e .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-b696a0dd3e .tabular-page-header, #tabular-b696a0dd3e .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-b696a0dd3e .tabular-page-header { margin-bottom: 1rem; }
#tabular-b696a0dd3e .tabular-page-footer { margin-top: 1rem; }
#tabular-b696a0dd3e .tabular-page-header-left, #tabular-b696a0dd3e .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-b696a0dd3e .tabular-page-header-center, #tabular-b696a0dd3e .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-b696a0dd3e .tabular-page-header-right, #tabular-b696a0dd3e .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-b696a0dd3e .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-b696a0dd3e .tabular-table tr { page-break-inside: avoid; } #tabular-b696a0dd3e .tabular-page-header, #tabular-b696a0dd3e .tabular-page-footer { display: none; } #tabular-b696a0dd3e .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-b696a0dd3e .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-b696a0dd3e .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.3.1
Overall Summary of Adverse Events
Safety Population
 



Category
```
