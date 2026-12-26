# Example: deaths

A death summary gives the total first, then the causes. The numbers come
from the public CDISC pilot study.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

deaths <- tibble::tribble(
  ~row                    , ~level , ~placebo  , ~drug_50  , ~drug_100 , ~Total    ,
  "Subjects who died"     ,      0 , "2 (2.3)" , "1 (1.0)" , "0"       , "3 (1.2)" ,
  "During treatment"      ,      0 , "2 (2.3)" , "1 (1.0)" , "0"       , "3 (1.2)" ,
  "Completed suicide"     ,      1 , "1 (1.2)" , "0"       , "0"       , "1 (0.4)" ,
  "Myocardial infarction" ,      1 , "1 (1.2)" , "0"       , "0"       , "1 (0.4)" ,
  "Sudden death"          ,      1 , "0"       , "1 (1.0)" , "0"       , "1 (0.4)" ,
  "After treatment"       ,      0 , "0"       , "0"       , "0"       , "0"
)

tbl <- tabular(
  deaths,
  titles = c("Table 14.3.6", "Summary of Deaths", "Safety Population")
) |>
  define_cols(
    label = c(
      row = "Category\n  Cause of death",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(row, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n, width = 0.9)
tbl
```

[TABLE]

 

Table 14.3.6

Summary of Deaths

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-deaths_files/figure-html/page-1.png'

![The printed page of this
example](example-deaths_files/figure-html/page-1.png)

``` r

emit(tbl, "deaths.rtf") # or .pdf, .docx, .html
```
