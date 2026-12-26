# Example: vital signs by visit

Vital signs repeat the same statistics for each parameter and visit. Two
group columns give two levels of headings.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tbl <- tabular(
  cdisc_saf_vital,
  titles = c("Table 14.3.6", "Vital Signs by Visit", "Safety Population")
) |>
  define_cols(
    label = c(
      stat_label = "Vital Test\n  Visit\n    Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(paramcd, visible = FALSE) |>
  define_cols(
    placebo:drug_100,
    align = "decimal",
    big_n = n[names(n) != "Total"]
  ) |>
  row_groups(by = c("param", "visit")) |>
  paginate(keep_together = "visit")
tbl
```

[TABLE]

 

Table 14.3.6

Vital Signs by Visit

Safety Population

 

## On the page

![The printed page of this
example](example-vital-signs_files/figure-html/page-1.png)

![The printed page of this
example](example-vital-signs_files/figure-html/page-2.png)

``` r

emit(tbl, "vital-signs.rtf") # or .pdf, .docx, .html
```
