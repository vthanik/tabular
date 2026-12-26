# Example: protocol deviations

A deviations table counts the subjects with each kind of deviation. One
subject can be counted in more than one row, so a note says so. The
numbers are made up for this example.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

deviations <- tibble::tribble(
  ~type           , ~row                          , ~placebo    , ~drug_50    , ~drug_100   , ~Total      ,
  "Any deviation" , "Subjects with at least one"  , "19 (22.1)" , "27 (28.1)" , "18 (25.0)" , "64 (25.2)" ,
  "Eligibility"   , "Inclusion criterion not met" , "3 (3.5)"   , "5 (5.2)"   , "2 (2.8)"   , "10 (3.9)"  ,
  "Eligibility"   , "Exclusion criterion met"     , "2 (2.3)"   , "3 (3.1)"   , "2 (2.8)"   , "7 (2.8)"   ,
  "Study conduct" , "Visit outside the window"    , "9 (10.5)"  , "12 (12.5)" , "8 (11.1)"  , "29 (11.4)" ,
  "Study conduct" , "Prohibited medication"       , "4 (4.7)"   , "6 (6.2)"   , "5 (6.9)"   , "15 (5.9)"  ,
  "Study conduct" , "Wrong dose taken"            , "1 (1.2)"   , "3 (3.1)"   , "2 (2.8)"   , "6 (2.4)"
)

tbl <- tabular(
  deviations,
  titles = c(
    "Table 14.1.5",
    "Major Protocol Deviations",
    "Safety Population"
  ),
  footnotes = "A subject can be counted in more than one row."
) |>
  define_cols(
    label = c(
      row = "Category\n  Deviation",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  row_groups(by = "type")
tbl
```

[TABLE]

A subject can be counted in more than one row.

 

Table 14.1.5

Major Protocol Deviations

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-deviations_files/figure-html/page-1.png'

![The printed page of this
example](example-deviations_files/figure-html/page-1.png)

``` r

emit(tbl, "deviations.rtf") # or .pdf, .docx, .html
```
