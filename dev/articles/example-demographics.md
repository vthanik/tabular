# Example: demographics

A demographics table has one block for each characteristic and one
column for each arm. The numbers under the arm names are the subjects in
the population.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Demographic and Baseline Characteristics",
    "Safety Population"
  ),
  footnotes = "Percentages are based on the number of subjects in each arm."
) |>
  define_cols(
    label = c(
      stat_label = "Parameter\n  Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  row_groups(by = "variable")
tbl
```

[TABLE]

Percentages are based on the number of subjects in each arm.

 

Table 14.1.1

Demographic and Baseline Characteristics

Safety Population

 

[`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
turns the `variable` column into headings and indents the rows below
them.

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-demographics_files/figure-html/page-1.png'

![The printed page of this
example](example-demographics_files/figure-html/page-1.png)

``` r

emit(tbl, "demographics.rtf") # or .pdf, .docx, .html
```
