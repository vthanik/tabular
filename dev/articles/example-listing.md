# Example: listing

A listing prints one line for each record. The subject is printed once
and left blank until it changes. The records are made up for this
example.

``` r

library(tabular)

records <- tibble::tribble(
  ~subject  , ~arm       , ~term                       , ~start      , ~end        , ~severity  , ~related ,
  "001-101" , "Placebo"  , "Headache"                  , "03JAN2026" , "04JAN2026" , "Mild"     , "No"     ,
  "001-101" , "Placebo"  , "Nausea"                    , "10JAN2026" , "12JAN2026" , "Mild"     , "Yes"    ,
  "001-104" , "Drug 100" , "Application site erythema" , "05JAN2026" , NA          , "Moderate" , "Yes"    ,
  "001-104" , "Drug 100" , "Pruritus"                  , "07JAN2026" , "19JAN2026" , "Moderate" , "Yes"    ,
  "001-104" , "Drug 100" , "Dizziness"                 , "21JAN2026" , "22JAN2026" , "Mild"     , "No"     ,
  "002-203" , "Drug 50"  , "Diarrhoea"                 , "11JAN2026" , "13JAN2026" , "Mild"     , "No"
)

tbl <- tabular(
  records,
  titles = c("Listing 16.2.7", "Adverse Events", "Safety Population"),
  footnotes = "Sorted by subject and start date."
) |>
  define_cols(
    label = c(
      subject = "Subject",
      arm = "Arm",
      term = "Preferred term",
      start = "Start",
      end = "End",
      severity = "Severity",
      related = "Related"
    )
  ) |>
  define_cols(subject:related, align = "left") |>
  define_cols(end, na_text = "Ongoing") |>
  row_groups(by = c("subject", "arm"), display = "collapse") |>
  preset(orientation = "landscape", width_mode = "window")
tbl
```

| Subject | Arm | Preferred term | Start | End | Severity | Related |
|----|----|----|----|----|----|----|
| 001-101 | Placebo | Headache | 03JAN2026 | 04JAN2026 | Mild | No |
|  |  | Nausea | 10JAN2026 | 12JAN2026 | Mild | Yes |
| 001-104 | Drug 100 | Application site erythema | 05JAN2026 | Ongoing | Moderate | Yes |
|  |  | Pruritus | 07JAN2026 | 19JAN2026 | Moderate | Yes |
|  |  | Dizziness | 21JAN2026 | 22JAN2026 | Mild | No |
| 002-203 | Drug 50 | Diarrhoea | 11JAN2026 | 13JAN2026 | Mild | No |

Sorted by subject and start date.

 

Listing 16.2.7

Adverse Events

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-listing_files/figure-html/page-1.png'

![The printed page of this
example](example-listing_files/figure-html/page-1.png)

``` r

emit(tbl, "listing.rtf") # or .pdf, .docx, .html
```
