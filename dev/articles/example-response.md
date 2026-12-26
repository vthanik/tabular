# Example: response rates

An efficacy table often stacks several blocks: the best overall
response, then the rates that are worked out from it.

``` r

library(tabular)

n <- setNames(cdisc_eff_n$n, cdisc_eff_n$arm_short)

tbl <- tabular(
  cdisc_eff_resp,
  titles = c(
    "Table 14.2.1",
    "Best Overall Response and Response Rates",
    "Efficacy Evaluable Population"
  )
) |>
  define_cols(
    label = c(
      stat_label = "Response",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(c(groupid, row_type), visible = FALSE) |>
  define_cols(
    placebo:drug_100,
    align = "decimal",
    big_n = n[names(n) != "Total"]
  ) |>
  row_groups(by = "group_label")
tbl
```

[TABLE]

 

Table 14.2.1

Best Overall Response and Response Rates

Efficacy Evaluable Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-response_files/figure-html/page-1.png'

![The printed page of this
example](example-response_files/figure-html/page-1.png)

``` r

emit(tbl, "response.rtf") # or .pdf, .docx, .html
```
