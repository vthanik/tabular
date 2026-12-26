# Example: model estimates

Model results usually arrive as numbers, not text. `format` turns them
into text when the table is made, so the data stays numeric.

``` r

library(tabular)

tbl <- tabular(
  cdisc_eff_estimates,
  titles = c(
    "Table 14.2.3",
    "Treatment Difference by Model",
    "ITT Population"
  ),
  footnotes = "CI = confidence interval. NE = not estimable."
) |>
  define_cols(
    label = c(
      model = "Model",
      estimate = "Estimate",
      lower_ci = "Lower",
      upper_ci = "Upper",
      p_value = "p-value"
    )
  ) |>
  define_cols(
    c(estimate, lower_ci, upper_ci),
    format = "%.2f",
    na_text = "NE",
    align = "decimal"
  ) |>
  define_cols(
    p_value,
    format = \(x) ifelse(x < 0.001, "<0.001", sprintf("%.3f", x)),
    align = "decimal"
  ) |>
  headers("95% CI" = c("lower_ci", "upper_ci"))
tbl
```

|                       |          | 95% CI |       |         |
|-----------------------|----------|--------|-------|---------|
| Model                 | Estimate | Lower  | Upper | p-value |
| ANCOVA                | -2.31    | -3.42  | -1.20 | 0.004   |
| MMRM                  | -2.45    | NE     | NE    | 0.006   |
| Cox PH                |  0.81    |  0.68  |  0.97 | 0.009   |
| Bootstrap (1000 reps) | -2.29    | -3.50  | -1.10 | 0.005   |

CI = confidence interval. NE = not estimable.

 

Table 14.2.3

Treatment Difference by Model

ITT Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-estimates_files/figure-html/page-1.png'

![The printed page of this
example](example-estimates_files/figure-html/page-1.png)

``` r

emit(tbl, "estimates.rtf") # or .pdf, .docx, .html
```
