# Example: spanning headers

[`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
puts a label above several columns. A list inside it adds a second
level.

``` r

library(tabular)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c("Table 14.1.1", "Demographics", "Safety Population")
) |>
  define_cols(
    label = c(
      stat_label = "Parameter\n  Statistic",
      placebo = "Placebo",
      drug_50 = "50 mg",
      drug_100 = "100 mg"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal") |>
  spanners(
    "Treatment" = list(
      "placebo",
      "Active drug" = c("drug_50", "drug_100")
    )
  ) |>
  row_groups(by = "variable")
tbl
```

[TABLE]

 

Table 14.1.1

Demographics

Safety Population

 

## On the page

![The printed page of this
example](example-spanning-headers_files/figure-html/page-1.png)

``` r

emit(tbl, "spanning-headers.rtf") # or .pdf, .docx, .html
```

## Style one spanner

`part = "spanner"` reaches the labels above the columns. Point at one of
them with `rows`: its label, or its level, where 1 is just above the
column labels. Here “Active” stands twice, so `cols` says which one gets
the note.

``` r

two <- tibble::tribble(
  ~stat_label , ~a1           , ~p1           , ~a2           , ~p2           ,
  "Mean (SD)" , "73.8 (7.94)" , "75.2 (8.59)" , "74.1 (8.02)" , "75.0 (8.40)" ,
  "Median"    , "75.5"        , "76.0"        , "75.0"        , "76.5"
)

studies <- tabular(two, titles = c("Table 14.1.2", "Age by Study")) |>
  define_cols(
    label = c(
      stat_label = "Statistic",
      a1 = "N=72",
      p1 = "N=86",
      a2 = "N=70",
      p2 = "N=84"
    )
  ) |>
  define_cols(a1:p2, align = "decimal") |>
  spanners(
    "Study 1" = list("Active" = "a1", "Placebo" = "p1"),
    "Study 2" = list("Active" = "a2", "Placebo" = "p2")
  ) |>
  style(part = "spanner", rows = "Study 1", color = "navy") |>
  style(part = "spanner", rows = "Study 2", color = "darkred") |>
  style(part = "spanner", rows = 1, italic = TRUE) |>
  footnote(
    "Dose reduced after week 4.",
    part = "spanner",
    rows = "Active",
    cols = a2
  )
studies
```

|           | Study 1     |             | Study 2     |             |
|-----------|-------------|-------------|-------------|-------------|
|           | Active      | Placebo     | Active^(a)  | Placebo     |
| Statistic | N=72        | N=86        | N=70        | N=84        |
| Mean (SD) | 73.8 (7.94) | 75.2 (8.59) | 74.1 (8.02) | 75.0 (8.40) |
| Median    | 75.5        | 76.0        | 75.0        | 76.5        |

a Dose reduced after week 4.

 

Table 14.1.2

Age by Study

 

![The printed page with two
studies](example-spanning-headers_files/figure-html/studies-page-1.png)
