# Example: prior and concomitant medication

A medication table groups the drugs by class. The numbers come from the
public CDISC pilot study.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

medications <- tibble::tribble(
  ~drug                             , ~level , ~placebo    , ~drug_50    , ~drug_100   , ~Total      ,
  "Any prior medication"            ,      0 , "38 (44.2)" , "35 (36.5)" , "18 (25.0)" , "91 (35.8)" ,
  "Alimentary tract and metabolism" ,      0 , "10 (11.6)" , "10 (10.4)" , "8 (11.1)"  , "28 (11.0)" ,
  "Calcium"                         ,      1 , "7 (8.1)"   , "6 (6.2)"   , "3 (4.2)"   , "16 (6.3)"  ,
  "Nizatidine"                      ,      1 , "1 (1.2)"   , "0"         , "4 (5.6)"   , "5 (2.0)"   ,
  "Metformin hydrochloride"         ,      1 , "1 (1.2)"   , "1 (1.0)"   , "0"         , "2 (0.8)"   ,
  "Simeticone"                      ,      1 , "0"         , "2 (2.1)"   , "0"         , "2 (0.8)"   ,
  "Blood and blood forming organs"  ,      0 , "0"         , "1 (1.0)"   , "0"         , "1 (0.4)"   ,
  "Ferrous sulfate"                 ,      1 , "0"         , "1 (1.0)"   , "0"         , "1 (0.4)"
)

tbl <- tabular(
  medications,
  titles = c(
    "Table 14.1.7",
    "Prior Medication by Drug Class",
    "Safety Population"
  ),
  footnotes = "The most frequent drugs of two classes are shown."
) |>
  define_cols(
    label = c(
      drug = "Drug class\n  Drug",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(drug, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n)
tbl
```

[TABLE]

The most frequent drugs of two classes are shown.

 

Table 14.1.7

Prior Medication by Drug Class

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-medications_files/figure-html/page-1.png'

![The printed page of this
example](example-medications_files/figure-html/page-1.png)

``` r

emit(tbl, "medications.rtf") # or .pdf, .docx, .html
```
