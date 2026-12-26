# Example: subject disposition

A disposition table counts who finished the study and why the others
stopped. The numbers are made up for this example.

``` r

library(tabular)

disposition <- tibble::tribble(
  ~row                    , ~level , ~placebo    , ~drug_50    , ~drug_100   ,
  "Randomised"            ,      0 , "86"        , "96"        , "72"        ,
  "Completed the study"   ,      0 , "58 (67.4)" , "25 (26.0)" , "27 (37.5)" ,
  "Discontinued"          ,      0 , "28 (32.6)" , "71 (74.0)" , "45 (62.5)" ,
  "Adverse event"         ,      1 , "8 (9.3)"   , "44 (45.8)" , "36 (50.0)" ,
  "Withdrawal by subject" ,      1 , "9 (10.5)"  , "10 (10.4)" , "8 (11.1)"  ,
  "Lost to follow-up"     ,      1 , "1 (1.2)"   , "1 (1.0)"   , "0"         ,
  "Other"                 ,      1 , "10 (11.6)" , "16 (16.7)" , "1 (1.4)"
)

tbl <- tabular(
  disposition,
  titles = c("Table 14.1.2", "Subject Disposition", "All Randomised Subjects")
) |>
  define_cols(
    label = c(
      row = "Status\n  Reason",
      placebo = "Placebo\nn (%)",
      drug_50 = "Drug 50\nn (%)",
      drug_100 = "Drug 100\nn (%)"
    )
  ) |>
  define_cols(row, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:drug_100, align = "decimal")
tbl
```

[TABLE]

 

Table 14.1.2

Subject Disposition

All Randomised Subjects

 

`indent = "level"` reads how far to indent each row from the `level`
column, which is then hidden.

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-disposition_files/figure-html/page-1.png'

![The printed page of this
example](example-disposition_files/figure-html/page-1.png)

``` r

emit(tbl, "disposition.rtf") # or .pdf, .docx, .html
```
