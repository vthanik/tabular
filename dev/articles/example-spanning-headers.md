# Example: spanning headers

[`headers()`](https://vthanik.github.io/tabular/dev/reference/headers.md)
puts a label above several columns. A list inside it adds a second
level.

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
      drug_50 = "50 mg",
      drug_100 = "100 mg"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal") |>
  headers(
    "Treatment" = list(
      "placebo",
      "Active drug" = c("drug_50", "drug_100")
    )
  ) |>
  row_groups(by = "variable")
tbl
```

[TABLE]

 

Table 14.1.1

Demographics

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-spanning-headers_files/figure-html/page-1.png'

![The printed page of this
example](example-spanning-headers_files/figure-html/page-1.png)

``` r

emit(tbl, "spanning-headers.rtf") # or .pdf, .docx, .html
```
