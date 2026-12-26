# Example: adverse events by worst severity

Each arm has one column for each severity. A subject is counted once in
each row, at the worst severity. The numbers come from the public CDISC
pilot study. It shows part of the terms.

``` r

library(tabular)

severity <- tibble::tribble(
  ~term                       , ~level , ~placebo_mild , ~placebo_moderate , ~placebo_severe , ~drug_50_mild , ~drug_50_moderate , ~drug_50_severe , ~drug_100_mild , ~drug_100_moderate , ~drug_100_severe ,
  "Any adverse event"         ,      0 , "36 (41.9)"   , "24 (27.9)"       , "5 (5.8)"       , "21 (21.9)"   , "47 (49.0)"       , "16 (16.7)"     , "20 (27.8)"    , "40 (55.6)"        , "8 (11.1)"       ,
  "General disorders"         ,      0 , "16 (18.6)"   , "5 (5.8)"         , "0"             , "21 (21.9)"   , "23 (24.0)"       , "7 (7.3)"       , "17 (23.6)"    , "19 (26.4)"        , "0"              ,
  "Application site pruritus" ,      1 , "5 (5.8)"     , "1 (1.2)"         , "0"             , "13 (13.5)"   , "9 (9.4)"         , "1 (1.0)"       , "10 (13.9)"    , "11 (15.3)"        , "0"              ,
  "Application site erythema" ,      1 , "3 (3.5)"     , "0"               , "0"             , "4 (4.2)"     , "7 (7.3)"         , "2 (2.1)"       , "9 (12.5)"     , "5 (6.9)"          , "0"              ,
  "Fatigue"                   ,      1 , "1 (1.2)"     , "0"               , "0"             , "3 (3.1)"     , "2 (2.1)"         , "0"             , "5 (6.9)"      , "0"                , "0"              ,
  "Skin disorders"            ,      0 , "12 (14.0)"   , "8 (9.3)"         , "0"             , "12 (12.5)"   , "23 (24.0)"       , "4 (4.2)"       , "24 (33.3)"    , "14 (19.4)"        , "1 (1.4)"        ,
  "Pruritus"                  ,      1 , "7 (8.1)"     , "1 (1.2)"         , "0"             , "9 (9.4)"     , "11 (11.5)"       , "1 (1.0)"       , "16 (22.2)"    , "9 (12.5)"         , "0"              ,
  "Erythema"                  ,      1 , "4 (4.7)"     , "4 (4.7)"         , "0"             , "6 (6.2)"     , "8 (8.3)"         , "0"             , "10 (13.9)"    , "4 (5.6)"          , "0"              ,
  "Rash"                      ,      1 , "2 (2.3)"     , "3 (3.5)"         , "0"             , "9 (9.4)"     , "3 (3.1)"         , "1 (1.0)"       , "5 (6.9)"      , "2 (2.8)"          , "1 (1.4)"
)

severities <- c(mild = "Mild", moderate = "Moderate", severe = "Severe")
arms <- c("placebo", "drug_50", "drug_100")
labels <- setNames(
  rep(severities, 3),
  paste(rep(arms, each = 3), names(severities), sep = "_")
)

tbl <- tabular(
  severity,
  titles = c(
    "Table 14.3.2",
    "Adverse Events by System Organ Class, Preferred Term and Worst Severity",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(term = "System organ class\n  Preferred term", labels)
  ) |>
  define_cols(term, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo_mild:drug_100_severe, align = "decimal") |>
  headers(
    "Placebo\nN=86" = c("placebo_mild", "placebo_moderate", "placebo_severe"),
    "Drug 50\nN=96" = c("drug_50_mild", "drug_50_moderate", "drug_50_severe"),
    "Drug 100\nN=72" = c(
      "drug_100_mild",
      "drug_100_moderate",
      "drug_100_severe"
    )
  ) |>
  preset(orientation = "landscape", font_size = 8)
tbl
```

[TABLE]

 

Table 14.3.2

Adverse Events by System Organ Class, Preferred Term and Worst Severity

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-ae-severity_files/figure-html/page-1.png'

![The printed page of this
example](example-ae-severity_files/figure-html/page-1.png)

``` r

emit(tbl, "ae-severity.rtf") # or .pdf, .docx, .html
```
