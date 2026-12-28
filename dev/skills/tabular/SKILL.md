---
name: tabular
description: >
  Render clinical submission tables, listings, and figures to RTF, HTML,
  DOCX, PDF (LaTeX or Typst engine), LaTeX, Typst, and Markdown from R.
  Use when writing R code that uses the tabular package.
license: MIT
compatibility: Requires R >=4.3.
---

# tabular

Render tables, listings, and figures for clinical submissions, natively to
RTF, HTML, DOCX, PDF, LaTeX, Typst, and Markdown from a single immutable
spec, with no Java, SAS, or Office dependency. PDF compiles through the
typst engine (bundled with Quarto ≥ 1.4), or through LaTeX on machines
without it.

## Installation

```r
install.packages("tabular")
# development version:
# pak::pak("vthanik/tabular")
```

## Mental model

tabular is **display-only**: it never aggregates, filters, weights, or computes
statistics. You bring a **pre-summarised, wide data frame** (one input row = one
display row) and pipe a `tabular()` object through verbs; each verb returns a
new immutable spec. Nothing renders until `emit()`, which picks the backend from
the file extension (`.rtf` `.html` `.docx` `.tex` `.typ` `.pdf` `.md`) or an
explicit `format=`. A `.pdf` target uses the typst engine first and falls
back to LaTeX; force one with `format = "typst"` or `format = "latex"`. Every
PDF save prints a message that names the engine.
`emit(list(table1, table2, figure1), "all.rtf")` saves several items in one
file: each keeps its own orientation, and page numbers run through the file.

```r
library(tabular)
data(cdisc_saf_demo, package = "tabular")

tabular(cdisc_saf_demo, titles = c("Table 14-2.01", "Demographics", "ITT")) |>
  define_cols(label = c(variable = "", stat_label = "")) |>
  row_groups(by = "variable") |>
  emit("table.rtf")
```

## API overview

### Table creation

Wrap a pre-summarised wide data frame, a cards ARD, a plot, or an image into a
spec.

- `tabular`: Wrap a wide data frame into a `tabular_spec`
- `pivot_ard`: Pivot a long ARD / tidy frame into the wide display shape (`shorten_zero = TRUE` prints `0` for `0 (0.0%)`, `half_up = TRUE` rounds as SAS does). `statistic` keys `continuous`/`summary` and `categorical`/`tabulate` are interchangeable; `aux` adds a comparison column, also from `cards::diff_ard_hierarchical()`
- `figure`: Wrap a ggplot, base plot, drawing function, or image into a `figure_spec`

### Column specification

Describe each column's role, label, width, alignment, and visibility.

- `define_cols`: Choose columns (`a`, `a:d`, `c(a, b)`, `-a`, or a character vector), then set `label`, `align`, `width`, `format`, `visible`, `na_text`, `indent` or `big_n`. One value goes to every chosen column; a named vector sets one per column
- `row_groups`: Declare the table-level row grouping (`by` keys outer to inner; scalar `display` = `"section"` / `"collapse"` / `"repeat"`; `skip` = TRUE / FALSE / a subset of `by`)

### Column headers

Build multi-level column spanners above the data columns.

- `spanners`: Add spanning headers over several columns; a nested list adds levels

### Row ordering and grouping

Order rows on a (usually hidden) key and split the body into banner sections.

- `sort_rows`: Order display rows by one or more columns
- `subgroup`: Split the body into banner-led subgroup sections

### Pagination

Split a long table across pages for the paged backends (RTF, DOCX, PDF).

- `paginate`: Configure page splitting, repeated chrome, and continuation markers; `keep_together = "soc", orphan_floor = Inf` breaks pages only between groups

### Styling and themes

Cosmetic control. `preset()` is pipe-scoped; `set_preset()` is session-scoped
(the ggplot2 `theme()` / `theme_set()` split).

- `style`: Choose `rows` (condition or row numbers of the input data), `cols` and `part` (`"body"` by default, or `"header"`, `"spanner"`, `"group"`, `"subgroup"`, `"title"`, `"footnote"`, `"pagehead"`, `"pagefoot"`, `"table"`), then set named properties such as `bold`, `color`, `background`, `align`, `padding`, `border_top`. Several parts get one look with `part = c("title", "footnote")`, with `cols` but not `rows`. `part = "header"` is the whole header, spanners included, with `rows = 1` only the column labels. For a spanner use `part = "spanner"` with `rows = "Active"` or a level (1 = just above the column labels); `cols` tells spanners with the same label apart
- `preset`: Set cosmetic defaults on a spec (`alignment`, `rules`, `fonts`, `colors`, `padding`, `decimal_mark`, `big_n_fmt`, ...). `big_n_fmt = "(N={n})"` sets how every header N prints; `define_cols(big_n = FALSE)` takes N off
- `set_preset`: Set session-wide cosmetic defaults; returns the previous ones, so `set_preset(old)` restores them
- `brdr`: Build a border / rule line spec

### Inline text and footnotes

- `text_md`: Interpret label text as Markdown
- `text_html`: Interpret label text as HTML
- `footnote`: Add a note and mark what it is about: `cols` alone marks the column header, `rows` the first visible column, both mark cells, `part` marks a spanner, group heading, subgroup banner or title; text alone is a plain line

### Rendering and export

- `emit`: Render the spec to a file (backend chosen by extension or `format=`)
- `as_grid`: Resolve a spec to its finalized `tabular_grid` (the pre-backend IR)

### For package authors

- `new_tabular`: Build a table from cells that are already formatted (text pieces, merged cells, images, one style table); only `preset()`, `paginate()`, `footnote()`, `as_grid()` and `emit()` work on it

### Toolchain and font diagnostics

- `check_setup`: Report whether this computer can make PDFs (Typst, LaTeX) and which fonts it has; pass a table to check the fonts of that table

### Checking input

- `is_tabular_spec`: Test whether an object is a table built with `tabular()`

### Built-in datasets

Pre-summarised CDISC demo frames used throughout the examples. Use these instead
of inventing toy data.

- `cdisc_saf_demo`, `cdisc_saf_n`: demographics summary + BigN counts
- `cdisc_saf_ae`, `cdisc_saf_aesocpt`: adverse events overall / by SOC and PT
- `cdisc_saf_vital`, `cdisc_saf_subgroup`: vitals by visit, subgroup split
- `cdisc_eff_resp`, `cdisc_eff_n`, `cdisc_eff_estimates`: efficacy response, BigN, estimates
- `cdisc_saf_demo_ard`, `cdisc_saf_aesocpt_ard`: cards ARD variants for `pivot_ard()`

## Conventions (don't fight these)

- **Sort on a hidden numeric key, never display text** — `"217 (85.4)"` sorts
  lexically; derive an integer key, hide it with `define_cols(visible = FALSE)`,
  then `sort_rows(by = key)`.
- **BigN goes in `define_cols(big_n = n)`**, a vector named by column, never in the
  label text.
- **Text is used as typed.** Titles, notes and labels are not templates: build
  them with `paste0()`. A single `{` or `}` is an error; double it to print one.
  Only `subgroup(label = )`, `figure(meta = )` and the page bands fill in
  `{name}`. The page bands know `{page}`, `{npages}`, `{program}`,
  `{program_path}` and `{datetime}`; `big_n_fmt` takes `{n}`.
- **`row_groups()` sections auto-indent their child rows** — don't
  also add `define_cols(indent = )` on the stub (double indent).
- **Titles and footnotes are multi-line** — pass a `character()` of any length.
- **Colour cells by their own value with `style(cells = )`**, a function of one
  column: `style(cells = is.na, cols = base:wk24, background = "grey90")`. Use
  `rows` for a condition on the whole row.
- **In a Quarto chunk or a Jupyter cell, end on the table, without `emit()`.** It
  shows as HTML on web pages and in notebooks, and as a real table with
  `format: docx` and `format: typst`. `format: pdf` (LaTeX) gives a plain
  table, so use `format: typst` for a PDF.
- Cosmetic knobs of `preset()` are named lists keyed by the parts of `style()`,
  as in `fonts = list(title = c(size = 12))`; `alignment` keys are
  `title_align`, `header_valign` and so on.

## Resources

- [Full documentation](https://vthanik.github.io/tabular/)
- [llms.txt](https://vthanik.github.io/tabular/llms.txt) — Indexed reference for LLMs
- [llms-full.txt](https://vthanik.github.io/tabular/llms-full.txt) — Full documentation for LLMs
