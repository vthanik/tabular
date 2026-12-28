# Output & qualification: backends, requirements, and the CDISC pilot

This article is about *rendering and proving* — choosing a backend,
meeting its system requirements, and the cross-backend validation. It
does not cover building or styling a table (see the other articles).

## `emit()` and `as_grid()`

[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
writes a file, dispatching on the extension:

``` r

emit(spec, "table.rtf") # RTF
emit(spec, "table.html") # HTML
emit(spec, "table.docx") # Word
emit(spec, "table.tex") # LaTeX source
emit(spec, "table.typ") # Typst source
emit(spec, "table.pdf") # PDF (Typst engine, or LaTeX without a typst)
emit(spec, "table.md") # Markdown
```

A `.pdf` target compiles through one of **two engines**. With no
`format =`,
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) uses
a typst binary (standalone `typst`, or the copy bundled inside Quarto ≥
1.4) when it finds one, and otherwise a usable TeX. With neither, the
call stops before it starts and names both remedies. Every PDF save
prints which engine it used, because the two can break pages at slightly
different rows. When a file must come out the same on another computer,
name the engine with `format = "typst"` or `format = "latex"`:

``` r

emit(spec, "table.pdf", format = "latex") # force the TeX compile
emit(spec, "table.pdf", format = "typst") # force typst — no TeX needed
```

It returns the written path invisibly, so the emit is chainable into
scripted batch runs. One spec, any backend:

``` r

data(cdisc_saf_demo, package = "tabular")
spec <- tabular(cdisc_saf_demo, titles = "Demographics") |>
  define_cols(label = c(variable = "", stat_label = "")) |>
  row_groups(by = "variable")

path <- emit(spec, tempfile(fileext = ".rtf"))
file.exists(path)
#> [1] TRUE
```

To put several tables and figures in one file, give
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) a
list. Each item starts a new page and keeps its own orientation, fonts
and running header, and `{page}` and `{npages}` count through the whole
file:

``` r

emit(list(demographics, adverse_events, survival_plot), "section_14.rtf")
```

HTML and Markdown have no pages, so there the items stack in order.

`as_grid(spec)` resolves the fully-laid-out grid **without** writing a
file — useful for testing or programmatic inspection. The grid carries
the resolved pages plus a metadata block (pagination counts, resolved
column names, the effective preset):

``` r

grid <- as_grid(spec)
length(grid@pages)
#> [1] 1
grid@metadata$col_names
#> [1] "variable"   "stat_label" "placebo"    "drug_50"    "drug_100"  
#> [6] "Total"
```

## Backend capability matrix

One spec renders to every backend, but the page-oriented features
differ:

| Capability | RTF | HTML | DOCX | PDF/LaTeX | PDF/Typst | MD |
|----|:--:|:--:|:--:|:--:|:--:|:--:|
| Vertical pagination | ✓ | n/a¹ | ✓ | ✓ | ✓ | n/a |
| Horizontal panels (`panels=`) | ✓ | n/a¹ | ✓ | ✓ | ✓ | n/a |
| Per-page running header/footer | ✓ | – | ✓ | ✓ | ✓ | – |
| [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md) per-page BigN | ✓ | row² | ✓ | ✓ | ✓ | row² |
| Continuation marker | panels only | – | – | ✓ | panels only | – |
| Keep-together / orphan control | ✓ | n/a¹ | ✓ | ✓ | ✓ | n/a |
| Decimal alignment (NBSP) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| System dependency | none | none | none | TeX install | typst³ | none |

¹ HTML/MD are one continuous document; the browser repeats `<thead>` on
print.

² On HTML/MD the per-page N renders as a row under each subgroup banner
instead of in the repeating header.

³ The standalone `typst` binary, or the copy bundled inside Quarto ≥ 1.4
— so machines with RStudio / Posit Workbench typically need nothing. The
`.tex` and `.typ` *source* backends have no system dependency at all;
only the compile to PDF does.

## Tables inside a document or notebook

You do not need
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
there. End the chunk or cell with the table.

| Where | What you get |
|----|----|
| Quarto or R Markdown web page, Jupyter notebook with the R kernel | The table as HTML |
| Quarto document for Word (`format: docx`) or Typst (`format: typst`) | A real table of that format, with fonts, colours, borders and indents |
| Quarto document for PDF through LaTeX (`format: pdf`) | A plain table: words, bold text and columns only |

For a PDF from Quarto, choose `format: typst`. The table is laid out for
an upright page with 1 inch margins. If it is wider, its text gets
smaller, down to 8 pt, and then wraps. The page header and footer of the
table are left out, because the document has its own. Figures, and
tables with pictures in cells, are not converted for Word and Typst yet:
they print as Markdown there.

## System requirements

**RTF, HTML, DOCX, LaTeX source, Typst source, Markdown need nothing
beyond the R package.** Only the compile to PDF has a system dependency,
and either engine satisfies it:

- **LaTeX engine.** The two packages missing from common TeX
  distributions (`tabularray`, `ninecolors`) ship *with* `tabular` and
  are staged next to the generated `.tex` whenever the local TeX cannot
  resolve them, so a locked-down server (Domino, Posit Workbench) needs
  no `tlmgr install`.
- **Typst engine.** No TeX at all:
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  runs the standalone `typst` binary, or Quarto’s bundled copy
  (`quarto typst`). Fonts are typst’s one quiet failure mode — a missing
  family substitutes silently — so
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  warns when a family you explicitly named cannot be found, and
  [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
  names the face PDFs actually render in.

Check readiness and, on a fresh machine, install an engine once:

``` r

check_setup() # Typst, LaTeX and fonts: what is here, what is missing
tinytex::install_tinytex(bundle = "TinyTeX") # one-time, fresh machines only
# or install Quarto (https://quarto.org), which bundles the typst engine
```

> **OS-managed TeX Live (RHEL/dnf, Debian/apt):** `tlmgr` is locked and
> refuses to install (“will likely destroy the … TeXLive install”). Do
> **not** force it with `--ignore-warning`. Usually nothing is needed
> anyway — the bundled copies cover the gap; if
> [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
> still reports a missing package, install a user-space TinyTeX you
> control: `tinytex::install_tinytex(bundle = "TinyTeX")`, then restart
> R. On images whose TeX Live is frozen on a pre-2023 kernel (too old
> for `tabularray`),
> [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
> skips LaTeX automatically and compiles through typst instead.

For decimal alignment in paper backends, metric-compatible fonts matter
— check with `check_setup(spec)`.

## Troubleshooting

- **A relative DOCX path works.** `emit(spec, "out/x.docx")` resolves
  the path against your working directory like every other backend (the
  output path is absolutised before the OOXML zip is staged). No
  [`normalizePath()`](https://rdrr.io/r/base/normalizePath.html) dance
  is needed.
- **If a PDF build appears to hang,** it is the LaTeX engine stopping at
  an interactive error prompt — fix the underlying LaTeX dependency (run
  [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)),
  or sidestep TeX entirely with
  `emit(spec, "out.pdf", format = "typst")`; render RTF/HTML to keep
  working in the meantime.
- **If a typst-compiled PDF renders in an unexpected font,** run
  [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
  — it names the first available family of the chain, i.e. the face
  typst actually uses. Missing *later* members of the built-in fallback
  chain are normal cross-OS variance and are not warned about; only a
  family you explicitly named triggers the
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  warning.

## Cross-backend qualification (CDISC pilot)

The package ships a qualification (`inst/qualification/`) that rebuilds
representative CDISC-pilot tables (demographics, populations, AE
overview, AE by SOC/PT) from the public PHUSE Test Data Factory ADaM and
renders **each to every backend**, checking three things per cell: it
emits without error, the file is structurally valid, and an
**independent count computed from the ADaM appears in the rendered text
of that backend** (cross-backend content parity). The four pilot tables
across all four file backends give a 16/16 PASS matrix:

| Table                  | RTF  | HTML | DOCX | PDF¹ |
|------------------------|:----:|:----:|:----:|:----:|
| 14-2.01 Demographics   | PASS | PASS | PASS | PASS |
| 14-1.01 Populations    | PASS | PASS | PASS | PASS |
| 14-3.01 TEAE overview  | PASS | PASS | PASS | PASS |
| 14-3.04 TEAE by SOC/PT | PASS | PASS | PASS | PASS |

¹ The PDF column is verified **manually in a local environment** with a
LaTeX engine
([`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md))
and `pdftotext` for the text-parity check. It is **not run in continuous
integration**, which carries no TeX install; CI exercises the RTF, HTML,
and DOCX backends.

The runnable script (`inst/qualification/qualify_tabular_cdisc.R`) and
how to fetch the data are in the qualification README in that same
`inst/qualification/` folder; it is the most direct evidence that one
`tabular` spec produces consistent, correct output across all backends.
