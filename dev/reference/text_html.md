# Mark a string as HTML for inline formatting

Wrap a length-1 character vector so
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md),
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md),
and similar string slots interpret it as a constrained HTML subset at
render time. Use when CommonMark cannot express the formatting (custom
CSS via `<span style="...">`, raw destination codes via
`<span data-rtf="...">`).

## Usage

``` r
text_html(text)
```

## Arguments

- text:

  *The HTML fragment.* `<character(1)>: required`. Length-1 character
  vector. `NA` is rejected.

## Value

*A length-1 character vector classed `c("from_html", "character")`.*
Pass it directly into any string-bearing slot
([`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
titles / footnotes,
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
label,
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
text); the resolve engine calls `.parse_inline()` internally and
backends walk the resulting `inline_ast`.

## Details

**Recognised tag whitelist.** `<p>`, `<br>` / `<br/>`, `<strong>`,
`<b>`, `<em>`, `<i>`, `<sup>`, `<sub>`, `<code>`, `<a href>`,
`<span style>`. Tags outside this set drop their wrapper and keep their
text content (no arbitrary HTML attack surface).

**Span styles.** `<span style="color: red; font-weight: bold">x</span>`
parses the style attribute into a named character vector
(`c(color = "red", "font-weight" = "bold")`). Backends translate CSS
keys to destination-specific markup (RTF `\cf`, LaTeX `\textcolor`, DOCX
`<w:color>`, HTML inline style).

**Backend-specific raw codes.** A span with `data-rtf`, `data-latex`,
`data-html`, or `data-docx` attributes carries per-backend raw markup.
The matching backend emits its data value verbatim and ignores the
others; non-matching backends render the span's text content as plain.
Use for cases the AST cannot express portably.

## See also

**Sibling helper:**
[`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
— Markdown wrapper for the common case.

**String slots that consume the wrapper:**
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
(`titles`, `footnotes`),
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
(`label`),
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
(`text`).

**Entry / terminal verbs:**
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md),
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md),
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md).

## Examples

``` r
# ---- Example 1: Colour-styled span in a title ----
#
# Demographics table title with the population subset shaded
# red. The HTML wrapper carries an inline CSS style; backends
# translate (RTF: \cf, LaTeX: \textcolor, HTML: inline style).
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Demographics",
    text_html(sprintf(
      "Safety Pop <span style='color:red'>(N=%d)</span>",
      n["Total"]
    ))
  )
)

#tabular-af466fe81b { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-af466fe81b .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-af466fe81b p { line-height: inherit; }
#tabular-af466fe81b .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-af466fe81b .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-af466fe81b .tabular-pad { margin: 0; line-height: 1; }
#tabular-af466fe81b .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-af466fe81b .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-af466fe81b .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-af466fe81b .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-af466fe81b .tabular-table th, #tabular-af466fe81b .tabular-table td { padding: 0 .6rem; }
#tabular-af466fe81b .tabular-table td { text-align: left; vertical-align: top; }
#tabular-af466fe81b .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-af466fe81b .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-af466fe81b .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-af466fe81b .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-af466fe81b .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-af466fe81b .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-af466fe81b .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-af466fe81b .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-af466fe81b .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-af466fe81b .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-af466fe81b .tabular-table tbody tr td { border-top: none; }
#tabular-af466fe81b .tabular-table thead th.tabular-band { text-align: center; }
#tabular-af466fe81b .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-af466fe81b .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-af466fe81b .tabular-subgroup-label { font-weight: 600; }
#tabular-af466fe81b .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-af466fe81b .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-af466fe81b .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-af466fe81b .tabular-blank-row td { padding: 0; border: none; }
#tabular-af466fe81b .tabular-value { white-space: nowrap; }
#tabular-af466fe81b .text-left { text-align: left; }
#tabular-af466fe81b .text-center { text-align: center; }
#tabular-af466fe81b .text-right { text-align: right; }
#tabular-af466fe81b .tabular-table thead th.text-left { text-align: left; }
#tabular-af466fe81b .tabular-table thead th.text-center { text-align: center; }
#tabular-af466fe81b .tabular-table thead th.text-right { text-align: right; }
#tabular-af466fe81b .tabular-table td.text-left { text-align: left; }
#tabular-af466fe81b .tabular-table td.text-center { text-align: center; }
#tabular-af466fe81b .tabular-table td.text-right { text-align: right; }
#tabular-af466fe81b .valign-top, #tabular-af466fe81b .tabular-table td.valign-top, #tabular-af466fe81b .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-af466fe81b .valign-middle, #tabular-af466fe81b .tabular-table td.valign-middle, #tabular-af466fe81b .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-af466fe81b .valign-bottom, #tabular-af466fe81b .tabular-table td.valign-bottom, #tabular-af466fe81b .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-af466fe81b .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-af466fe81b .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-af466fe81b .tabular-page-break-row { display: none; }
#tabular-af466fe81b { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-af466fe81b .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-af466fe81b .tabular-page-header, #tabular-af466fe81b .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-af466fe81b .tabular-page-header { margin-bottom: 1rem; }
#tabular-af466fe81b .tabular-page-footer { margin-top: 1rem; }
#tabular-af466fe81b .tabular-page-header-left, #tabular-af466fe81b .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-af466fe81b .tabular-page-header-center, #tabular-af466fe81b .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-af466fe81b .tabular-page-header-right, #tabular-af466fe81b .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-af466fe81b .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-af466fe81b .tabular-table tr { page-break-inside: avoid; } #tabular-af466fe81b .tabular-page-header, #tabular-af466fe81b .tabular-page-footer { display: none; } #tabular-af466fe81b .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-af466fe81b .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-af466fe81b .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.1.1
Demographics
Safety Pop (N=254)
 



variable
```
