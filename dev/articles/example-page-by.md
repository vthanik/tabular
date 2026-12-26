# Example: one page for each group

[`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
starts a new page for each value of a column and prints that value above
the header. `big_n` gives each page its own number of subjects.

``` r

library(tabular)

n_by_sex <- tibble::tribble(
  ~sex , ~placebo , ~drug_50 , ~drug_100 , ~Total ,
  "F"  ,       53 ,       55 ,        35 ,    143 ,
  "M"  ,       33 ,       41 ,        37 ,    111
)

tbl <- tabular(
  subset(
    cdisc_saf_subgroup,
    paramcd == "SYSBP" & visit %in% c("Baseline", "Week 8")
  ),
  titles = c(
    "Table 14.3.7",
    "Systolic Blood Pressure by Sex",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      stat_label = "Visit\n  Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(c(sex_n, paramcd, param), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal") |>
  row_groups(by = "visit") |>
  subgroup(by = "sex", label = "Sex: {sex}", big_n = n_by_sex)
tbl
```

[TABLE]

 

Table 14.3.7

Systolic Blood Pressure by Sex

Safety Population

 

## On the page

![The printed page of this
example](example-page-by_files/figure-html/page-1.png)

![The printed page of this
example](example-page-by_files/figure-html/page-2.png)

``` r

emit(tbl, "page-by.rtf") # or .pdf, .docx, .html
```
