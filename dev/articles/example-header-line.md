# Example: one line under the column headers

Some companies print a table with a single line, under the column
headers. There is no line above the headers and none at the end of the
table. A blank line separates the table from its footnotes.

Two settings of
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
do this:

- `rules` takes off the line above the headers (`toprule`) and the line
  at the end of the table (`bottomrule`). The line under the headers
  (`midrule`) stays.
- `spacing` puts one blank line above the footnotes.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Summary of Demographic Characteristics"
  ),
  footnotes = c(
    "Note: Percentages are based on the number of subjects in each arm.",
    "Note: SD = standard deviation."
  )
) |>
  define_cols(
    label = c(
      stat_label = "",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  row_groups("variable") |>
  preset(
    rules = list(toprule = "none", bottomrule = "none"),
    spacing = list(footnote = c(above = 1))
  )
tbl
```

[TABLE]

 

Note: Percentages are based on the number of subjects in each arm.

Note: SD = standard deviation.

 

Table 14.1.1

Summary of Demographic Characteristics

 

## The same look for every table

[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
takes the same settings and uses them for all tables you make after it.
This one also prints N as `(N=86)`, takes the bold off, and adds the
page header and the program name. The first line of `pagehead` is the
one closest to the table.

``` r

set_preset(
  rules = list(toprule = "none", bottomrule = "none"),
  spacing = list(footnote = c(above = 1)),
  big_n_fmt = "(N={n})",
  fonts = list(
    title = c(weight = "normal"),
    header = c(weight = "normal"),
    group = c(weight = "normal")
  ),
  pagehead = list(
    left = c("Population: Safety", "Protocol: ABC-123"),
    right = c("Data as of: 01JAN2026", "Page {page} of {npages}")
  ),
  pagefoot = list(left = "{program} {datetime}")
)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Summary of Demographic Characteristics"
  ),
  footnotes = c(
    "Note: Percentages are based on the number of subjects in each arm.",
    "Note: SD = standard deviation."
  )
) |>
  define_cols(
    label = c(
      stat_label = "",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  spanners("Active treatment" = c("drug_50", "drug_100")) |>
  row_groups("variable")
tbl
```

Protocol: ABC-123  
Population: Safety

Page 1 of 1  
Data as of: 01JAN2026

[TABLE]

 

Note: Percentages are based on the number of subjects in each arm.

Note: SD = standard deviation.

 

Table 14.1.1

Summary of Demographic Characteristics

 

rmd.R 28DEC2026 18:32:09

A label over several columns keeps its own short line. To take that off
too, add `spanrule = "none"` to `rules`.

## On the page

![The printed page of this
example](example-header-line_files/figure-html/page-1.png)

``` r

emit(tbl, "demographics.rtf") # or .pdf, .docx, .html
```
