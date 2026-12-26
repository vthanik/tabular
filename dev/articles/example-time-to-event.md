# Example: time to event

A time-to-event table mixes counts, medians with intervals, and a hazard
ratio that compares two arms. The numbers are made up for this example.

``` r

library(tabular)

tte <- tibble::tribble(
  ~block                    , ~row              , ~placebo         , ~drug_100           ,
  "Subjects"                , "With event"      , "52 (60.5)"      , "31 (43.1)"         ,
  "Subjects"                , "Censored"        , "34 (39.5)"      , "41 (56.9)"         ,
  "Time to event (months)"  , "Median (95% CI)" , "7.4 (6.1, 9.0)" , "11.8 (9.5, NE)"    ,
  "Time to event (months)"  , "Q1, Q3"          , "3.9, 12.6"      , "6.2, NE"           ,
  "Comparison with placebo" , "Hazard ratio"    , ""               , "0.58 (0.37, 0.91)" ,
  "Comparison with placebo" , "p-value"         , ""               , "0.017"
)

tbl <- tabular(
  tte,
  titles = c("Table 14.2.2", "Time to First Event", "ITT Population"),
  footnotes = c(
    "Medians are Kaplan-Meier estimates. NE = not estimable.",
    "The hazard ratio is shown with its 95% confidence interval."
  )
) |>
  define_cols(
    label = c(
      row = "Parameter\n  Statistic",
      placebo = "Placebo\n(N=86)",
      drug_100 = "Drug 100\n(N=72)"
    )
  ) |>
  define_cols(c(placebo, drug_100), align = "center") |>
  row_groups(by = "block")
tbl
```

[TABLE]

Medians are Kaplan-Meier estimates. NE = not estimable.

The hazard ratio is shown with its 95% confidence interval.

 

Table 14.2.2

Time to First Event

ITT Population

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-time-to-event_files/figure-html/page-1.png'

![The printed page of this
example](example-time-to-event_files/figure-html/page-1.png)

``` r

emit(tbl, "time-to-event.rtf") # or .pdf, .docx, .html
```
