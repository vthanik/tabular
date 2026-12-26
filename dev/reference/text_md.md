# Mark a string as Markdown for inline formatting

Wrap a length-1 character vector so
[`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md),
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md),
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md),
and similar string slots interpret it as CommonMark Markdown at render
time. Supports the GitHub-flavoured plus Pandoc-style superscript
(`^sup^`) and subscript (`~sub~`) extensions; raw HTML inside Markdown
passes through to the constrained tag set documented under
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md).

## Usage

``` r
text_md(text)
```

## Arguments

- text:

  *The Markdown string.* `<character(1)>: required`. Length-1 character
  vector. `NA` is rejected; the empty string `""` renders as no content.

## Value

*A length-1 character vector classed `c("from_markdown", "character")`.*
Pass it directly into any string-bearing slot
([`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
titles / footnotes,
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
label,
[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
text); the resolve engine calls `.parse_inline()` internally and
backends walk the resulting `inline_ast`.

## Details

**Convention adopted from gt.** Marking strings with `text_md()` and
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
mirrors the well-tested gt convention. Plain (unwrapped) strings render
as plain text — a stray `**` will NOT silently bold the surrounding
span. Wrap explicitly to opt in.

**Recognised Markdown.** `**bold**`, `*italic*`, `` `code` ``,
`[link text](url)`, hard line break (two trailing spaces + `\n` or
`\\` + `\n`), Pandoc `^sup^` and `~sub~`. Single embedded `\n` (a "soft
break" in CommonMark) renders as a space in HTML; tabular preserves it
as a line break for clinical-table use where multi-line cells / titles
are routine.

**HTML pass-through.** Raw HTML in Markdown (e.g.
`text_md("Drug A <span style='color:red'>warning</span>")`) is parsed as
HTML using the same tag whitelist as
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md).
Tags outside the whitelist drop their wrapper and keep their text
content.

**Composition with plain strings.** `text_md()` and
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
wrap the input with an internal control-character prefix that survives
[`c()`](https://rdrr.io/r/base/c.html) concatenation, so you can freely
mix plain and marked strings in a single character vector:
`c("Table 14.3.1", text_md("**Drug A**"), "third")`. Backends strip the
marker before rendering; users never see it.

## See also

**Sibling helper:**
[`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
— same wrapper pattern for raw HTML when Markdown cannot express the
formatting.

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
# ---- Example 1: Italic title qualifier with Pandoc footnote marker ----
#
# AE-by-SOC/PT table. Title lines are bold by default, so the third
# line italicises "Safety Population" via `text_md("*...*")` for a visible
# contrast; the first footnote carries a Pandoc-style superscript
# marker `^a^` that the backends render as a true superscript.
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(
  cdisc_saf_aesocpt,
  titles = c(
    "Table 14.3.1",
    "Adverse Events by System Organ Class and Preferred Term",
    text_md("*Safety Population*")
  ),
  footnotes = c(
    text_md("^a^ Subjects counted once per SOC and once per PT.")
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
  define_cols(term, indent = "indent_level") |>
  define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n)

#tabular-7a1efcde62 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-7a1efcde62 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-7a1efcde62 p { line-height: inherit; }
#tabular-7a1efcde62 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-7a1efcde62 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-7a1efcde62 .tabular-pad { margin: 0; line-height: 1; }
#tabular-7a1efcde62 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-7a1efcde62 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-7a1efcde62 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-7a1efcde62 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-7a1efcde62 .tabular-table th, #tabular-7a1efcde62 .tabular-table td { padding: 0 .6rem; }
#tabular-7a1efcde62 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-7a1efcde62 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-7a1efcde62 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-7a1efcde62 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-7a1efcde62 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-7a1efcde62 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-7a1efcde62 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-7a1efcde62 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-7a1efcde62 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-7a1efcde62 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-7a1efcde62 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-7a1efcde62 .tabular-table tbody tr td { border-top: none; }
#tabular-7a1efcde62 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-7a1efcde62 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-7a1efcde62 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-7a1efcde62 .tabular-subgroup-label { font-weight: 600; }
#tabular-7a1efcde62 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-7a1efcde62 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-7a1efcde62 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-7a1efcde62 .tabular-blank-row td { padding: 0; border: none; }
#tabular-7a1efcde62 .tabular-value { white-space: nowrap; }
#tabular-7a1efcde62 .text-left { text-align: left; }
#tabular-7a1efcde62 .text-center { text-align: center; }
#tabular-7a1efcde62 .text-right { text-align: right; }
#tabular-7a1efcde62 .tabular-table thead th.text-left { text-align: left; }
#tabular-7a1efcde62 .tabular-table thead th.text-center { text-align: center; }
#tabular-7a1efcde62 .tabular-table thead th.text-right { text-align: right; }
#tabular-7a1efcde62 .tabular-table td.text-left { text-align: left; }
#tabular-7a1efcde62 .tabular-table td.text-center { text-align: center; }
#tabular-7a1efcde62 .tabular-table td.text-right { text-align: right; }
#tabular-7a1efcde62 .valign-top, #tabular-7a1efcde62 .tabular-table td.valign-top, #tabular-7a1efcde62 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-7a1efcde62 .valign-middle, #tabular-7a1efcde62 .tabular-table td.valign-middle, #tabular-7a1efcde62 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-7a1efcde62 .valign-bottom, #tabular-7a1efcde62 .tabular-table td.valign-bottom, #tabular-7a1efcde62 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-7a1efcde62 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-7a1efcde62 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-7a1efcde62 .tabular-page-break-row { display: none; }
#tabular-7a1efcde62 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-7a1efcde62 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-7a1efcde62 .tabular-page-header, #tabular-7a1efcde62 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-7a1efcde62 .tabular-page-header { margin-bottom: 1rem; }
#tabular-7a1efcde62 .tabular-page-footer { margin-top: 1rem; }
#tabular-7a1efcde62 .tabular-page-header-left, #tabular-7a1efcde62 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-7a1efcde62 .tabular-page-header-center, #tabular-7a1efcde62 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-7a1efcde62 .tabular-page-header-right, #tabular-7a1efcde62 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-7a1efcde62 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-7a1efcde62 .tabular-table tr { page-break-inside: avoid; } #tabular-7a1efcde62 .tabular-page-header, #tabular-7a1efcde62 .tabular-page-footer { display: none; } #tabular-7a1efcde62 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-7a1efcde62 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-7a1efcde62 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.3.1
Adverse Events by System Organ Class and Preferred Term
Safety Population
 



SOC / PT
```
