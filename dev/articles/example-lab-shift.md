# Example: laboratory shift table

A shift table compares the range at baseline (rows) with the worst range
after baseline (columns), for each arm. The numbers come from the public
CDISC pilot study.

``` r

library(tabular)

shift <- tibble::tribble(
  ~param                     , ~base    , ~p_low    , ~p_norm     , ~p_high     , ~d_low      , ~d_norm     , ~d_high     ,
  "Alanine aminotransferase" , "Low"    , "0"       , "0"         , "0"         , "0"         , "0"         , "0"         ,
  "Alanine aminotransferase" , "Normal" , "1 (1.2)" , "73 (91.2)" , "6 (7.5)"   , "0"         , "61 (89.7)" , "7 (10.3)"  ,
  "Alanine aminotransferase" , "High"   , "0"       , "1 (25.0)"  , "3 (75.0)"  , "0"         , "0"         , "4 (100.0)" ,
  "Creatinine"               , "Low"    , "0"       , "2 (100.0)" , "0"         , "1 (100.0)" , "0"         , "0"         ,
  "Creatinine"               , "Normal" , "1 (1.2)" , "72 (88.9)" , "8 (9.9)"   , "2 (3.0)"   , "56 (84.8)" , "8 (12.1)"  ,
  "Creatinine"               , "High"   , "0"       , "0"         , "1 (100.0)" , "0"         , "0"         , "5 (100.0)"
)

tbl <- tabular(
  shift,
  titles = c(
    "Table 14.3.4",
    "Laboratory Shift from Baseline to Worst Value after Baseline",
    "Safety Population"
  ),
  footnotes = c(
    "Low, Normal and High refer to the normal range of the laboratory.",
    "Percentages are based on the subjects in the same baseline category."
  )
) |>
  define_cols(
    label = c(
      base = "Lab Test\n  Baseline",
      p_low = "Low",
      p_norm = "Normal",
      p_high = "High",
      d_low = "Low",
      d_norm = "Normal",
      d_high = "High"
    )
  ) |>
  define_cols(p_low:d_high, align = "decimal") |>
  headers(
    "Placebo (N=86)" = c("p_low", "p_norm", "p_high"),
    "Drug 100 (N=72)" = c("d_low", "d_norm", "d_high")
  ) |>
  row_groups(by = "param")
tbl
```

[TABLE]

Low, Normal and High refer to the normal range of the laboratory.

Percentages are based on the subjects in the same baseline category.

 

Table 14.3.4

Laboratory Shift from Baseline to Worst Value after Baseline

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-lab-shift_files/figure-html/page-1.png'

![The printed page of this
example](example-lab-shift_files/figure-html/page-1.png)

``` r

emit(tbl, "lab-shift.rtf") # or .pdf, .docx, .html
```
