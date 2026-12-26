# Example: medical history

Medical history uses the same shell as adverse events: body systems,
with the terms indented below. The numbers come from the public CDISC
pilot study. It shows the most frequent terms.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

history <- tibble::tribble(
  ~term                                             , ~level , ~placebo    , ~drug_50    , ~drug_100   , ~Total       ,
  "Surgical and medical procedures"                 ,      0 , "45 (52.3)" , "68 (70.8)" , "46 (63.9)" , "159 (62.6)" ,
  "Hysterectomy"                                    ,      1 , "9 (10.5)"  , "16 (16.7)" , "9 (12.5)"  , "34 (13.4)"  ,
  "Appendicectomy"                                  ,      1 , "8 (9.3)"   , "5 (5.2)"   , "10 (13.9)" , "23 (9.1)"   ,
  "Tonsillectomy"                                   ,      1 , "7 (8.1)"   , "10 (10.4)" , "4 (5.6)"   , "21 (8.3)"   ,
  "Musculoskeletal and connective tissue disorders" ,      0 , "37 (43.0)" , "46 (47.9)" , "35 (48.6)" , "118 (46.5)" ,
  "Arthritis"                                       ,      1 , "14 (16.3)" , "20 (20.8)" , "13 (18.1)" , "47 (18.5)"  ,
  "Osteoarthritis"                                  ,      1 , "7 (8.1)"   , "8 (8.3)"   , "5 (6.9)"   , "20 (7.9)"   ,
  "Gastrointestinal disorders"                      ,      0 , "29 (33.7)" , "35 (36.5)" , "22 (30.6)" , "86 (33.9)"  ,
  "Constipation"                                    ,      1 , "6 (7.0)"   , "7 (7.3)"   , "7 (9.7)"   , "20 (7.9)"   ,
  "Dyspepsia"                                       ,      1 , "10 (11.6)" , "2 (2.1)"   , "5 (6.9)"   , "17 (6.7)"
)

tbl <- tabular(
  history,
  titles = c("Table 14.1.6", "Medical History", "Safety Population")
) |>
  define_cols(
    label = c(
      term = "System organ class\n  Preferred term",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(term, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  style(rows = level == 0, bold = TRUE)
tbl
```

[TABLE]

 

Table 14.1.6

Medical History

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-medical-history_files/figure-html/page-1.png'

![The printed page of this
example](example-medical-history_files/figure-html/page-1.png)

``` r

emit(tbl, "medical-history.rtf") # or .pdf, .docx, .html
```
