# Example: adverse events by age group

Two header rows: the arm above, the age groups below. The number of
subjects is part of each column label. The numbers come from the public
CDISC pilot study.

``` r

library(tabular)

by_age <- tibble::tribble(
  ~category               , ~placebo_lt65 , ~placebo_ge65 , ~drug_50_lt65 , ~drug_50_ge65 , ~drug_100_lt65 , ~drug_100_ge65 ,
  "Any adverse event"     , "10 (71.4)"   , "55 (76.4)"   , "8 (100.0)"   , "76 (86.4)"   , "10 (90.9)"    , "58 (95.1)"    ,
  "Related to study drug" , "9 (64.3)"    , "34 (47.2)"   , "8 (100.0)"   , "69 (78.4)"   , "10 (90.9)"    , "54 (88.5)"    ,
  "Severe"                , "0"           , "5 (6.9)"     , "1 (12.5)"    , "15 (17.0)"   , "1 (9.1)"      , "7 (11.5)"     ,
  "Serious"               , "0"           , "0"           , "0"           , "2 (2.3)"     , "0"            , "1 (1.6)"      ,
  "Leading to death"      , "0"           , "2 (2.8)"     , "0"           , "1 (1.1)"     , "0"            , "0"
)

tbl <- tabular(
  by_age,
  titles = c(
    "Table 14.3.5",
    "Adverse Events by Age Group",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      category = "Category",
      placebo_lt65 = "< 65 years\nN=14",
      placebo_ge65 = "≥ 65 years\nN=72",
      drug_50_lt65 = "< 65 years\nN=8",
      drug_50_ge65 = "≥ 65 years\nN=88",
      drug_100_lt65 = "< 65 years\nN=11",
      drug_100_ge65 = "≥ 65 years\nN=61"
    )
  ) |>
  define_cols(placebo_lt65:drug_100_ge65, align = "decimal") |>
  headers(
    "Placebo" = c("placebo_lt65", "placebo_ge65"),
    "Drug 50" = c("drug_50_lt65", "drug_50_ge65"),
    "Drug 100" = c("drug_100_lt65", "drug_100_ge65")
  )
tbl
```

[TABLE]

 

Table 14.3.5

Adverse Events by Age Group

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-ae-subgroup_files/figure-html/page-1.png'

![The printed page of this
example](example-ae-subgroup_files/figure-html/page-1.png)

``` r

emit(tbl, "ae-subgroup.rtf") # or .pdf, .docx, .html
```
