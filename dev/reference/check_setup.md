# Check that this computer can make PDFs, and with which fonts

Looks for the two programs that make PDFs, Typst and LaTeX, and for the
fonts a table asks for, and prints what is missing and how to get it.
Run it on a new computer, or when a PDF fails or comes out in another
font than you expect. It installs nothing.

## Usage

``` r
check_setup(.spec = NULL, quiet = FALSE)
```

## Arguments

- .spec:

  *The table or figure to check the fonts of.*
  `<tabular_spec | figure_spec> | NULL: default NULL`. When `NULL`, the
  fonts of the session preset are checked, see
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md).

- quiet:

  *Return the result without printing it.*
  `<logical(1)>: default FALSE`.

## Value

*A list of three data frames, invisibly.* `fonts` has the columns
`format`, `font` and `installed`, or is `NULL` when the systemfonts
package is not installed. `typst` has `font` and `available`, with the
attributes `typst_version` and `typst_command`. `latex` has `package`,
`installed` and `bundled`, with the attribute `texlive_year`.

## Details

**One PDF engine is enough.**
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) uses
Typst first and LaTeX when Typst is missing. RTF, DOCX, HTML and
Markdown need neither.

**Fonts.** A file holds the names of its fonts, and Word or the browser
looks them up on the reader's computer. Each `font_family` is a list of
names to try in order, so a font missing from this computer matters only
if the ones before it are missing too. Typst replaces a missing font
without an error, so the report names the font its PDFs really use.

**Typst.** The `typst` program on the `PATH` is used, or else the copy
that comes with Quarto.

**LaTeX.** It must be from TeX Live 2023 or later. A TinyTeX in its
standard folder goes before the `PATH`, as it does in
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md). The
package brings its own copies of `tabularray` and `ninecolors`, marked
`bundled copy used`. When `tlmgr` is locked, as on many servers, do not
force it: install your own TinyTeX with
[`tinytex::install_tinytex()`](https://rdrr.io/pkg/tinytex/man/install_tinytex.html)`(bundle = "TinyTeX")`
or, where the CTAN servers are blocked, `quarto install tinytex`. If an
install hangs, name one server first with
[`tinytex::tlmgr_repo()`](https://rdrr.io/pkg/tinytex/man/tlmgr.html)`("auto")`.

**Marks in the report:** `v` found, `x` missing, `o` a general name such
as `mono` that always works, `?` could not be found out.

## See also

**Uses the engines:**
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

**Sets the fonts:**
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md),
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md).

## Examples

``` r
# ---- Example 1: What can this computer make? ----
#
# Without a table, the check covers the PDF engines and the fonts every
# new table starts with. It never stops with an error.
check_setup()
#> 
#> ── Fonts for `font_family = mono` 
#> html
#> v Courier New
#> x Courier (not on this machine)
#> x Nimbus Mono PS (not on this machine)
#> x Liberation Mono (not on this machine)
#> o monospace (generic, always available)
#> latex
#> v Courier New
#> x Courier (not on this machine)
#> x Nimbus Mono PS (not on this machine)
#> x Liberation Mono (not on this machine)
#> x TeX Gyre Cursor (not on this machine)
#> x Latin Modern Mono (not on this machine)
#> rtf
#> v Courier New
#> x Courier (not on this machine)
#> x Nimbus Mono PS (not on this machine)
#> x Liberation Mono (not on this machine)
#> 
#> ── Typst toolchain for PDF output 
#> v quarto typst 0.14.2
#> v font Courier New
#> v font Courier
#> x font Nimbus Mono PS
#> x font Liberation Mono
#> v font DejaVu Sans Mono
#> ✔ Typst is ready; PDFs render in "Courier New" (the first available family of the chain).
#> 
#> ── LaTeX packages for PDF output 
#> v TeX Live 2026
#> v tabularray
#> v ninecolors
#> v xcolor
#> v graphics
#> v siunitx
#> v geometry
#> v hyperref
#> v iftex
#> v base
#> v fancyhdr
#> v lastpage
#> v fontspec
#> v tex-gyre
#> v psnfss
#> ✔ All required LaTeX packages are available.

# ---- Example 2: The fonts of one table ----
#
# A table that asks for a font by name may look different on another
# computer. Check the table before you send it, and read the result in a
# script with `quiet = TRUE`.
demo <- tabular(
  cdisc_saf_demo,
  titles = c("Table 14.1.1", "Demographics"),
  footnotes = "Percentages are based on N per treatment group."
) |>
  define_cols(label = c(variable = "Characteristic", stat_label = "Statistic")) |>
  preset(font_family = c("Inter", "Arial", "sans"))
found <- check_setup(demo, quiet = TRUE)
found$typst
#>              font available
#> 1           Inter     FALSE
#> 2           Arial      TRUE
#> 3       Helvetica      TRUE
#> 4     Nimbus Sans     FALSE
#> 5 Liberation Sans     FALSE
```
