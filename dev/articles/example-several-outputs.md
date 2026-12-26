# Example: several outputs in one file

Give [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
a list to save tables and figures in one file. Each keeps its own
orientation, and the page numbers run through the whole file.

``` r

library(tabular)

page <- list(right = "Page {page} of {npages}")
arms <- c(placebo = "Placebo", drug_50 = "Drug 50", drug_100 = "Drug 100")

ae <- tabular(cdisc_saf_ae, titles = "Table 1: Adverse Events") |>
  define_cols(label = c(stat_label = "Subjects with", arms)) |>
  define_cols(placebo:Total, align = "decimal") |>
  preset(orientation = "portrait", pagehead = page)

demo <- tabular(cdisc_saf_demo, titles = "Table 2: Demographics") |>
  define_cols(label = c(stat_label = "Parameter\n  Statistic", arms)) |>
  define_cols(placebo:Total, align = "decimal") |>
  row_groups(by = "variable") |>
  preset(orientation = "landscape", pagehead = page)

ages <- figure(
  \() {
    barplot(
      c(Placebo = 75.2, "50 mg" = 76, "100 mg" = 73.8),
      ylab = "Mean age"
    )
  },
  titles = "Figure 1: Mean Age"
) |>
  preset(pagehead = page)

tbl <- list(ae, demo, ages)
```

## On the page

![The printed page of this
example](example-several-outputs_files/figure-html/page-1.png)

![The printed page of this
example](example-several-outputs_files/figure-html/page-2.png)

![The printed page of this
example](example-several-outputs_files/figure-html/page-3.png)

``` r

emit(tbl, "several-outputs.rtf") # or .pdf, .docx, .html
```
