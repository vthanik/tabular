# Example: a table without data

When no subject meets the condition, the output still has to exist. A
data frame with no rows prints the titles, the header and a message.

``` r

library(tabular)

tbl <- tabular(
  cdisc_saf_ae[0, ],
  titles = c(
    "Table 14.3.5",
    "Adverse Events Leading to Death",
    "Safety Population"
  ),
  empty_text = "No subject had an event."
) |>
  define_cols(
    label = c(
      stat_label = "Subjects with",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(c(placebo, drug_50, drug_100), width = 0.9) |>
  define_cols(stat_label, width = 1.4)
tbl
```

|      Subjects with       | Placebo | Drug 50 | Drug 100 | Total |
|:------------------------:|:-------:|:-------:|:--------:|:-----:|
| No subject had an event. |         |         |          |       |

 

Table 14.3.5

Adverse Events Leading to Death

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-no-data_files/figure-html/page-1.png'

![The printed page of this
example](example-no-data_files/figure-html/page-1.png)

``` r

emit(tbl, "no-data.rtf") # or .pdf, .docx, .html
```
