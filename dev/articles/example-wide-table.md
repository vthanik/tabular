# Example: wide table over several pages

When the columns do not fit on one page, `paginate(panels = 2)` puts
half of them on the next page and repeats the row labels.

``` r

library(tabular)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c("Table 14.1.1", "Demographics", "Safety Population")
) |>
  define_cols(
    label = c(
      stat_label = "Parameter\n  Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal") |>
  row_groups(by = "variable") |>
  paginate(
    panels = 2,
    repeat_cols = c("variable", "stat_label"),
    continuation = "(continued)"
  )
tbl
```

[TABLE]

 

Table 14.1.1

Demographics

Safety Population

 

The preview above is one web page, so it keeps all columns together. The
grey tags show which columns go on which printed page.

## On the page

![The printed page of this
example](example-wide-table_files/figure-html/page-1.png)

![The printed page of this
example](example-wide-table_files/figure-html/page-2.png)

``` r

emit(tbl, "wide-table.rtf") # or .pdf, .docx, .html
```
