# Example: analysis populations

A populations table shows how many subjects are in each analysis set,
and why the others are not. The numbers are made up for this example.

``` r

library(tabular)

populations <- tibble::tribble(
  ~row                       , ~level , ~placebo    , ~drug_50    , ~drug_100   , ~Total       ,
  "Randomised"               ,      0 , "90"        , "98"        , "92"        , "280"        ,
  "Safety population"        ,      0 , "88 (97.8)" , "96 (98.0)" , "91 (98.9)" , "275 (98.2)" ,
  "Not treated"              ,      1 , "2 (2.2)"   , "2 (2.0)"   , "1 (1.1)"   , "5 (1.8)"    ,
  "Full analysis set"        ,      0 , "86 (95.6)" , "93 (94.9)" , "89 (96.7)" , "268 (95.7)" ,
  "No result after baseline" ,      1 , "4 (4.4)"   , "5 (5.1)"   , "3 (3.3)"   , "12 (4.3)"   ,
  "Per-protocol set"         ,      0 , "79 (87.8)" , "84 (85.7)" , "80 (87.0)" , "243 (86.8)" ,
  "Major protocol deviation" ,      1 , "11 (12.2)" , "14 (14.3)" , "12 (13.0)" , "37 (13.2)"
)

tbl <- tabular(
  populations,
  titles = c(
    "Table 14.1.3",
    "Analysis Populations",
    "All Randomised Subjects"
  ),
  footnotes = "Percentages are based on the number of randomised subjects."
) |>
  define_cols(
    label = c(
      row = "Population\n  Reason for exclusion",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(row, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal") |>
  style(rows = level == 0, bold = TRUE)
tbl
```

[TABLE]

Percentages are based on the number of randomised subjects.

 

Table 14.1.3

Analysis Populations

All Randomised Subjects

 

`style(rows = level == 0)` prints the population rows in bold. A hidden
column can still be used to choose rows.

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-populations_files/figure-html/page-1.png'

![The printed page of this
example](example-populations_files/figure-html/page-1.png)

``` r

emit(tbl, "populations.rtf") # or .pdf, .docx, .html
```
