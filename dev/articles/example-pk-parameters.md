# Example: pharmacokinetic parameters

A PK table has one block for each parameter.
[`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
prints the text between two `~` as a subscript. The numbers are made up
for this example.

``` r

library(tabular)

pk <- tibble::tribble(
  ~parameter            , ~stat                  , ~drug_50       , ~drug_100       ,
  "C~max~ (ng/mL)"      , "n"                    , "24"           , "23"            ,
  "C~max~ (ng/mL)"      , "Geometric mean (CV%)" , "41.2 (28.4)"  , "83.9 (31.0)"   ,
  "C~max~ (ng/mL)"      , "Min, Max"             , "22.1, 70.3"   , "44.8, 151.2"   ,
  "AUC~0-24~ (h·ng/mL)" , "n"                    , "24"           , "22"            ,
  "AUC~0-24~ (h·ng/mL)" , "Geometric mean (CV%)" , "512.6 (33.1)" , "1048.3 (35.7)" ,
  "AUC~0-24~ (h·ng/mL)" , "Min, Max"             , "260.4, 905.0" , "498.7, 1960.5" ,
  "t~max~ (h)"          , "n"                    , "24"           , "23"            ,
  "t~max~ (h)"          , "Median"               , "2.0"          , "2.0"           ,
  "t~max~ (h)"          , "Min, Max"             , "1.0, 6.0"     , "1.0, 4.0"
)
pk$parameter <- vapply(pk$parameter, text_md, "")

tbl <- tabular(
  pk,
  titles = c(
    "Table 14.4.1",
    "Summary of Pharmacokinetic Parameters",
    "Pharmacokinetic Population"
  ),
  footnotes = "CV% = geometric coefficient of variation."
) |>
  define_cols(
    label = c(
      stat = "Parameter (unit)\n  Statistic",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(
    drug_50:drug_100,
    align = "decimal",
    big_n = c(drug_50 = 24, drug_100 = 23)
  ) |>
  row_groups(by = "parameter")
tbl
```

[TABLE]

CV% = geometric coefficient of variation.

 

Table 14.4.1

Summary of Pharmacokinetic Parameters

Pharmacokinetic Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-pk-parameters_files/figure-html/page-1.png'

![The printed page of this
example](example-pk-parameters_files/figure-html/page-1.png)

``` r

emit(tbl, "pk-parameters.rtf") # or .pdf, .docx, .html
```
