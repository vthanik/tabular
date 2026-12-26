# Example: adverse event overview

The overview answers one question for each row: how many subjects had at
least one event of this kind?

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tbl <- tabular(
  cdisc_saf_ae,
  titles = c(
    "Table 14.3.1",
    "Overview of Treatment-Emergent Adverse Events",
    "Safety Population"
  ),
  footnotes = "TEAE = treatment-emergent adverse event."
) |>
  define_cols(
    label = c(
      stat_label = "Subjects with",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal", big_n = n)
tbl
```

[TABLE]

TEAE = treatment-emergent adverse event.

 

Table 14.3.1

Overview of Treatment-Emergent Adverse Events

Safety Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-ae-overview_files/figure-html/page-1.png'

![The printed page of this
example](example-ae-overview_files/figure-html/page-1.png)

``` r

emit(tbl, "ae-overview.rtf") # or .pdf, .docx, .html
```
