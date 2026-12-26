# Example: change from baseline

Each arm has two columns: the value at the visit, and the change from
baseline. The numbers come from the public CDISC pilot study.

``` r

library(tabular)

alt <- tibble::tribble(
  ~visit     , ~stat       , ~placebo_value , ~placebo_change , ~drug_50_value , ~drug_50_change , ~drug_100_value , ~drug_100_change ,
  "Baseline" , "n"         , "86"           , ""              , "94"           , ""              , "72"            , ""               ,
  "Baseline" , "Mean (SD)" , "17.6 (9.22)"  , ""              , "18.1 (8.74)"  , ""              , "19.2 (10.25)"  , ""               ,
  "Baseline" , "Median"    , "15.0"         , ""              , "16.5"         , ""              , "16.5"          , ""               ,
  "Week 8"   , "n"         , "72"           , "72"            , "60"           , "60"            , "56"            , "56"             ,
  "Week 8"   , "Mean (SD)" , "16.7 (9.34)"  , "-1.0 (5.33)"   , "17.6 (7.86)"  , "0.0 (5.86)"    , "22.8 (17.49)"  , "3.3 (17.22)"    ,
  "Week 8"   , "Median"    , "15.0"         , "-1.0"          , "17.0"         , "0.0"           , "18.0"          , "1.0"            ,
  "Week 16"  , "n"         , "68"           , "68"            , "42"           , "42"            , "37"            , "37"             ,
  "Week 16"  , "Mean (SD)" , "17.1 (7.39)"  , "-0.6 (6.84)"   , "17.3 (7.51)"  , "0.7 (5.82)"    , "19.6 (7.61)"   , "0.0 (7.20)"     ,
  "Week 16"  , "Median"    , "15.0"         , "0.0"           , "16.0"         , "-1.0"          , "19.0"          , "1.0"            ,
  "Week 24"  , "n"         , "57"           , "57"            , "26"           , "26"            , "30"            , "30"             ,
  "Week 24"  , "Mean (SD)" , "17.9 (15.61)" , "-0.1 (16.19)"  , "18.2 (9.17)"  , "1.8 (5.81)"    , "21.0 (8.70)"   , "0.3 (8.00)"     ,
  "Week 24"  , "Median"    , "14.0"         , "-2.0"          , "16.0"         , "0.5"           , "18.5"          , "0.0"
)

tbl <- tabular(
  alt,
  titles = c(
    "Table 14.3.10",
    "Alanine Aminotransferase (U/L): Value and Change from Baseline",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      stat = "Visit\n  Statistic",
      placebo_value = "Value",
      placebo_change = "Change",
      drug_50_value = "Value",
      drug_50_change = "Change",
      drug_100_value = "Value",
      drug_100_change = "Change"
    )
  ) |>
  define_cols(placebo_value:drug_100_change, align = "decimal") |>
  headers(
    "Placebo\nN=86" = c("placebo_value", "placebo_change"),
    "Drug 50\nN=96" = c("drug_50_value", "drug_50_change"),
    "Drug 100\nN=72" = c("drug_100_value", "drug_100_change")
  ) |>
  row_groups(by = "visit") |>
  preset(orientation = "landscape")
tbl
```

[TABLE]

 

Table 14.3.10

Alanine Aminotransferase (U/L): Value and Change from Baseline

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-change-from-baseline_files/figure-html/page-1.png'

![The printed page of this
example](example-change-from-baseline_files/figure-html/page-1.png)

``` r

emit(tbl, "change-from-baseline.rtf") # or .pdf, .docx, .html
```
