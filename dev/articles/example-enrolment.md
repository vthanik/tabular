# Example: enrolment by country and site

An enrolment table lists the sites below their country, the largest site
first. The numbers come from the public CDISC pilot study. It shows the
six largest sites.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

enrolment <- tibble::tribble(
  ~row            , ~level , ~placebo     , ~drug_50     , ~drug_100    , ~Total        ,
  "United States" ,      0 , "86 (100.0)" , "96 (100.0)" , "72 (100.0)" , "254 (100.0)" ,
  "Site 701"      ,      1 , "14 (16.3)"  , "15 (15.6)"  , "12 (16.7)"  , "41 (16.1)"   ,
  "Site 710"      ,      1 , "11 (12.8)"  , "10 (10.4)"  , "10 (13.9)"  , "31 (12.2)"   ,
  "Site 704"      ,      1 , "9 (10.5)"   , "8 (8.3)"    , "8 (11.1)"   , "25 (9.8)"    ,
  "Site 708"      ,      1 , "9 (10.5)"   , "11 (11.5)"  , "5 (6.9)"    , "25 (9.8)"    ,
  "Site 716"      ,      1 , "8 (9.3)"    , "9 (9.4)"    , "7 (9.7)"    , "24 (9.4)"    ,
  "Site 709"      ,      1 , "7 (8.1)"    , "9 (9.4)"    , "5 (6.9)"    , "21 (8.3)"
)

tbl <- tabular(
  enrolment,
  titles = c(
    "Table 14.1.4",
    "Enrolment by Country and Site",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      row = "Country\n  Site",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(row, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal", big_n = n)
tbl
```

[TABLE]

 

Table 14.1.4

Enrolment by Country and Site

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-enrolment_files/figure-html/page-1.png'

![The printed page of this
example](example-enrolment_files/figure-html/page-1.png)

``` r

emit(tbl, "enrolment.rtf") # or .pdf, .docx, .html
```
