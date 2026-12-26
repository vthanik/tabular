# Example: exposure to study drug

An exposure table mixes statistics (mean, median) with counts by length
of treatment. The numbers come from the public CDISC pilot study.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

exposure <- tibble::tribble(
  ~variable                  , ~stat               , ~placebo        , ~drug_50       , ~drug_100       ,
  "Duration (days)"          , "n"                 , "86"            , "96"           , "72"            ,
  "Duration (days)"          , "Mean (SD)"         , "147.8 (62.13)" , "85.9 (70.66)" , "112.2 (65.52)" ,
  "Duration (days)"          , "Median"            , "182.0"         , "62.5"         , "96.5"          ,
  "Duration (days)"          , "Min, Max"          , "0, 210"        , "0, 212"       , "15, 200"       ,
  "Average daily dose (mg)"  , "n"                 , "86"            , "96"           , "72"            ,
  "Average daily dose (mg)"  , "Mean (SD)"         , "0.0 (0.00)"    , "54.0 (0.00)"  , "72.9 (9.68)"   ,
  "Average daily dose (mg)"  , "Median"            , "0.0"           , "54.0"         , "75.9"          ,
  "Time on treatment, n (%)" , "At least 30 days"  , "78 (90.7)"     , "65 (67.7)"    , "67 (93.1)"     ,
  "Time on treatment, n (%)" , "At least 90 days"  , "67 (77.9)"     , "40 (41.7)"    , "38 (52.8)"     ,
  "Time on treatment, n (%)" , "At least 180 days" , "55 (64.0)"     , "25 (26.0)"    , "26 (36.1)"
)

tbl <- tabular(
  exposure,
  titles = c("Table 14.1.8", "Exposure to Study Drug", "Safety Population")
) |>
  define_cols(
    label = c(
      stat = "Parameter\n  Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(
    placebo:drug_100,
    align = "decimal",
    big_n = n[names(n) != "Total"]
  ) |>
  row_groups(by = "variable")
tbl
```

[TABLE]

 

Table 14.1.8

Exposure to Study Drug

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-exposure_files/figure-html/page-1.png'

![The printed page of this
example](example-exposure_files/figure-html/page-1.png)

``` r

emit(tbl, "exposure.rtf") # or .pdf, .docx, .html
```
