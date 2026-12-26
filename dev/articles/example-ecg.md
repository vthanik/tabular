# Example: ECG categories

QTc results are counted by the limits that regulators ask for. The
numbers are made up for this example.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

ecg <- tibble::tribble(
  ~block                           , ~row              , ~placebo    , ~drug_50    , ~drug_100   ,
  "Worst QTcF after baseline"      , "≤ 450 ms"        , "79 (91.9)" , "85 (88.5)" , "62 (86.1)" ,
  "Worst QTcF after baseline"      , "> 450 to 480 ms" , "6 (7.0)"   , "9 (9.4)"   , "8 (11.1)"  ,
  "Worst QTcF after baseline"      , "> 480 to 500 ms" , "1 (1.2)"   , "1 (1.0)"   , "2 (2.8)"   ,
  "Worst QTcF after baseline"      , "> 500 ms"        , "0"         , "1 (1.0)"   , "0"         ,
  "Largest increase from baseline" , "≤ 30 ms"         , "80 (93.0)" , "86 (89.6)" , "63 (87.5)" ,
  "Largest increase from baseline" , "> 30 to 60 ms"   , "6 (7.0)"   , "9 (9.4)"   , "8 (11.1)"  ,
  "Largest increase from baseline" , "> 60 ms"         , "0"         , "1 (1.0)"   , "1 (1.4)"
)

tbl <- tabular(
  ecg,
  titles = c(
    "Table 14.3.11",
    "QTcF Interval by Category",
    "Safety Population"
  ),
  footnotes = "QTcF = QT interval corrected with the Fridericia formula."
) |>
  define_cols(
    label = c(
      row = "Parameter\n  Category",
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
  row_groups(by = "block")
tbl
```

[TABLE]

QTcF = QT interval corrected with the Fridericia formula.

 

Table 14.3.11

QTcF Interval by Category

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-ecg_files/figure-html/page-1.png'

![The printed page of this
example](example-ecg_files/figure-html/page-1.png)

``` r

emit(tbl, "ecg.rtf") # or .pdf, .docx, .html
```
