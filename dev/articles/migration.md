# Moving to the new functions

Version 0.4.0 has fewer functions than 0.3.2, and most of them are
shorter to type. Scripts written for 0.3.2 do not run unchanged. This
page lists each old call with the one that replaces it.

Most old calls stop with an error, so you will notice them. A few
changes give different output without one. Read [those
first](#what-changes-without-an-error).

A few words used below:

- **Spec**: the object
  [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
  returns and the other functions change.
- **Part**: an area of the table, such as `"body"`, `"header"` or
  `"title"`.
- **Selection**: the rows and columns a call works on.

## What changes without an error

1.  Zero counts keep their percentage. `0 (0.0)` used to print as `0`.
    Pass `shorten_zero = TRUE` to
    [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
    for the short form.
2.  PDF files are made with Typst first, and with LaTeX if Typst is
    missing. Page breaks can move by a row. Pass `format = "latex"` to
    [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
    to keep the old engine.
3.  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
    no longer changes a table you have already built. Call it before
    [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md).
4.  `style(rows = 2)` means row 2 of your data. It used to mean row 2 of
    every subgroup.
5.  A group of one row prints its heading and the row under it. They
    still share one line when both have the same text, or when the row
    has none.
6.  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
    changes only what it names. It used to drop the other settings of
    the session.

## Columns

Choose the columns first, then name what you want to set. `col_spec()`
is gone.

Instead of:

``` r

tabular(cdisc_saf_demo) |>
  cols(
    variable = col_spec(visible = FALSE),
    stat_label = col_spec(label = "Statistic"),
    placebo = col_spec(label = "Placebo\nN={n['placebo']}", align = "decimal"),
    drug_50 = col_spec(label = "Drug 50\nN={n['drug_50']}", align = "decimal"),
    drug_100 = col_spec(label = "Drug 100\nN={n['drug_100']}", align = "decimal"),
    Total = col_spec(label = "Total\nN={n['Total']}", align = "decimal")
  )
```

Type:

``` r

n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

demographics <- tabular(cdisc_saf_demo, titles = "Demographics") |>
  define_cols(variable, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  define_cols(
    label = c(
      stat_label = "Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  )
demographics
```

[TABLE]

 

Demographics

 

| Instead of | Type |
|----|----|
| `cols(a = col_spec(label = "A"))` | `define_cols(a, label = "A")` |
| `cols(a = col_spec(label = "A"), b = col_spec(label = "B"))` | `define_cols(label = c(a = "A", b = "B"))` |
| `cols_apply(spec, c("a", "b"), col_spec(align = "right"))` | `define_cols(spec, c(a, b), align = "right")` |
| `cols(.hide = c("a", "b"))` | `define_cols(c(a, b), visible = FALSE)` |
| `cols(.default = col_spec(align = "center"))` | `define_cols(a:z, align = "center")`, from the first column to the last |
| `col_spec(label = "Placebo\nN={n['placebo']}")` | `define_cols(placebo, label = "Placebo", big_n = n["placebo"])` |
| `col_spec(valign = "top")` | `style(cols = a, valign = "top")` |

## Styles

`rows`, `cols` and `part` choose the cells. The `cells_*()` helpers are
gone.

Instead of:

``` r

demographics |>
  style(bold = TRUE, .at = cells_body(where = stat_label == "n")) |>
  style(color = "navy", .at = cells_headers())
```

Type:

``` r

demographics |>
  style(rows = stat_label == "n", bold = TRUE) |>
  style(part = "header", color = "navy")
```

[TABLE]

 

Demographics

 

| Instead of | Type |
|----|----|
| `.at = cells_body(i = 1, j = "a")` | `rows = 1, cols = a` |
| `.at = cells_body(where = a > 5)` | `rows = a > 5` |
| `.at = cells_headers()` | `part = "header"`; for spanners only, `part = "spanner"` |
| `.at = cells_title()` | `part = "title"` |
| `.at = cells_footnotes()` | `part = "footnote"` |
| `.at = cells_group_headers()` | `part = "group"` |
| `.at = cells_subgroup_labels()` | `part = "subgroup"` |
| `.at = cells_table()` | `part = "table"` |
| `.at = cells_pagehead()` | `part = "pagehead"` |
| `.at = cells_pagefoot()` | `part = "pagefoot"` |
| `halign = "center"` | `align = "center"` |
| `padding_left = 4` | `padding = c(left = 4)` |
| `pretext = "("`, `posttext = ")"` | add the text to your data first, with [`paste0()`](https://rdrr.io/r/base/paste.html) |
| `border_top_style = "solid", border_top_color = "red"` | `border_top = brdr(color = "red")` |

## Footnotes

Say what the note is about with `rows`, `cols` and `part`.

``` r

demographics |>
  footnote("Counted once per patient.") |>
  footnote("Dose reduced after week 4.", cols = drug_100)
```

[TABLE]

Counted once per patient.

a Dose reduced after week 4.

 

Demographics

 

The first note marks nothing: it is a plain line under the table. The
second marks the column header. `rows` alone marks the first visible
column, and `rows` with `cols` marks those cells. Notes with the same
text share one mark, so there is no `id` any more.

## Names that changed

| Instead of | Type |
|----|----|
| `cols()` | [`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md) |
| `headers()` | [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md) |
| `pivot_across()` | [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md) |
| `md()`, `html()` | [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md), [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md) |
| `group_rows()` | [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md) |
| `get_preset()` | `old <- set_preset(...)` returns the previous settings |
| `preset_minimal()` | `preset(rules = )` for the lines, `style(part = "header", bold = FALSE)` for the weight |
| `style_template()` | a function of your own that calls [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md) and [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md) |
| `check_fonts()`, `check_latex()`, `check_typst()` | [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md) |
| `is_tabular_grid()` and the other `is_*()` functions | [`inherits()`](https://rdrr.io/r/base/class.html); [`is_tabular_spec()`](https://vthanik.github.io/tabular/dev/reference/is_tabular_spec.md) stays |
| `figure(halign = )` | `figure(align = )` |
| column `label` in adverse event data | column `term` |

## Text with braces

Titles, labels and notes print as you type them. R code inside braces is
no longer run, so `"N={n['placebo']}"` is an error instead of a printed
mistake.

- For counts in the header, use `define_cols(big_n = n)`. It prints
  `N=86`.
- To print `(N=86)`, add `preset(big_n_fmt = "(N={n})")`, or put it in
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  for every table.
- For no counts, leave `big_n` out. To take one away again, use
  `define_cols(Total, big_n = FALSE)`.
- For other text, build it first: `paste0("Cutoff: ", cutoff)`.
- To print a brace, double it: `"{{x}}"`.

[name](https://github.com/christopherkenny/name) still works in
`subgroup(label = )`, `figure(meta = )` and page headers and footers.

## Check a converted script

1.  Save the table with 0.3.2 before you update.
2.  Convert the script and save the table again under another name.
3.  Compare the two in Word, page by page. Look at zero counts first.
