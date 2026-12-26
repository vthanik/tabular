# Example: exposure-adjusted adverse events

When the arms are treated for different lengths of time, a rate for each
100 patient-years is easier to compare than a percentage. The numbers
come from the public CDISC pilot study.

``` r

library(tabular)

rates <- tibble::tribble(
  ~term                       , ~level , ~placebo_n , ~placebo_rate , ~drug_50_n , ~drug_50_rate , ~drug_100_n , ~drug_100_rate ,
  "Any adverse event"         ,      0 , "65"       , "186.8"       , "84"       , "372.0"       , "68"        , "307.4"        ,
  "General disorders"         ,      0 , "21"       , "60.3"        , "51"       , "225.9"       , "36"        , "162.7"        ,
  "Application site pruritus" ,      1 , "6"        , "17.2"        , "23"       , "101.9"       , "21"        , "94.9"         ,
  "Application site erythema" ,      1 , "3"        , "8.6"         , "13"       , "57.6"        , "14"        , "63.3"         ,
  "Skin disorders"            ,      0 , "20"       , "57.5"        , "39"       , "172.7"       , "39"        , "176.3"        ,
  "Pruritus"                  ,      1 , "8"        , "23.0"        , "21"       , "93.0"        , "25"        , "113.0"        ,
  "Rash"                      ,      1 , "5"        , "14.4"        , "13"       , "57.6"        , "8"         , "36.2"
)

tbl <- tabular(
  rates,
  titles = c(
    "Table 14.3.4",
    "Exposure-Adjusted Rates of Adverse Events",
    "Safety Population"
  ),
  footnotes = c(
    "PY = patient-years of exposure.",
    "Rate = 100 x subjects with the event / patient-years."
  )
) |>
  define_cols(
    label = c(
      term = "System organ class\n  Preferred term",
      placebo_n = "n",
      placebo_rate = "Rate",
      drug_50_n = "n",
      drug_50_rate = "Rate",
      drug_100_n = "n",
      drug_100_rate = "Rate"
    )
  ) |>
  define_cols(term, indent = "level") |>
  define_cols(level, visible = FALSE) |>
  define_cols(placebo_n:drug_100_rate, align = "decimal") |>
  headers(
    "Placebo\nN=86, PY=34.8" = c("placebo_n", "placebo_rate"),
    "Drug 50\nN=96, PY=22.6" = c("drug_50_n", "drug_50_rate"),
    "Drug 100\nN=72, PY=22.1" = c("drug_100_n", "drug_100_rate")
  )
tbl
```

[TABLE]

PY = patient-years of exposure.

Rate = 100 x subjects with the event / patient-years.

 

Table 14.3.4

Exposure-Adjusted Rates of Adverse Events

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-ae-exposure-adjusted_files/figure-html/page-1.png'

![The printed page of this
example](example-ae-exposure-adjusted_files/figure-html/page-1.png)

``` r

emit(tbl, "ae-exposure-adjusted.rtf") # or .pdf, .docx, .html
```
