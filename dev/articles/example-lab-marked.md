# Example: marked laboratory abnormalities

This table lists the limits that matter for liver safety. Each cell
gives the subjects above the limit and the subjects tested. The numbers
come from the public CDISC pilot study.

``` r

library(tabular)

marked <- tibble::tribble(
  ~test                        , ~criterion    , ~placebo , ~drug_50 , ~drug_100 ,
  "Alanine aminotransferase"   , "> 3 x ULN"   , "2/84"   , "0/91"   , "1/72"    ,
  "Alanine aminotransferase"   , "> 5 x ULN"   , "0/84"   , "0/91"   , "0/72"    ,
  "Aspartate aminotransferase" , "> 3 x ULN"   , "2/84"   , "1/91"   , "1/72"    ,
  "Aspartate aminotransferase" , "> 5 x ULN"   , "0/84"   , "0/91"   , "0/72"    ,
  "Alkaline phosphatase"       , "> 1.5 x ULN" , "3/84"   , "1/91"   , "1/72"    ,
  "Alkaline phosphatase"       , "> 2 x ULN"   , "3/84"   , "0/91"   , "1/72"    ,
  "Bilirubin"                  , "> 1.5 x ULN" , "1/84"   , "1/90"   , "3/72"    ,
  "Bilirubin"                  , "> 2 x ULN"   , "1/84"   , "0/90"   , "1/72"
)

tbl <- tabular(
  marked,
  titles = c(
    "Table 14.3.9",
    "Marked Laboratory Abnormalities",
    "Safety Population"
  ),
  footnotes = c(
    "Each cell shows subjects above the limit / subjects with a result after baseline.",
    "ULN = upper limit of normal."
  )
) |>
  define_cols(
    label = c(
      test = "Lab Test",
      criterion = "Limit",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:drug_100, align = "center", width = 0.9) |>
  row_groups(by = "test", display = "collapse")
tbl
```

| Lab Test                   | Limit        | Placebo | Drug 50 | Drug 100 |
|----------------------------|--------------|---------|---------|----------|
| Alanine aminotransferase   | \> 3 x ULN   | 2/84    | 0/91    | 1/72     |
|                            | \> 5 x ULN   | 0/84    | 0/91    | 0/72     |
| Aspartate aminotransferase | \> 3 x ULN   | 2/84    | 1/91    | 1/72     |
|                            | \> 5 x ULN   | 0/84    | 0/91    | 0/72     |
| Alkaline phosphatase       | \> 1.5 x ULN | 3/84    | 1/91    | 1/72     |
|                            | \> 2 x ULN   | 3/84    | 0/91    | 1/72     |
| Bilirubin                  | \> 1.5 x ULN | 1/84    | 1/90    | 3/72     |
|                            | \> 2 x ULN   | 1/84    | 0/90    | 1/72     |

Each cell shows subjects above the limit / subjects with a result after
baseline.

ULN = upper limit of normal.

 

Table 14.3.9

Marked Laboratory Abnormalities

Safety Population

 

`display = "collapse"` prints each test once, in its own column, and
leaves the repeats blank.

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-lab-marked_files/figure-html/page-1.png'

![The printed page of this
example](example-lab-marked_files/figure-html/page-1.png)

``` r

emit(tbl, "lab-marked.rtf") # or .pdf, .docx, .html
```
