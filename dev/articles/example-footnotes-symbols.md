# Example: footnotes, superscripts and symbols

[`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
adds a note and puts its mark where you point.
[`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
prints `^2^` as a superscript and `~2~` as a subscript. Other symbols,
such as ≥ and ±, are typed as they are.

``` r

library(tabular)

tbl <- tabular(
  cdisc_saf_demo,
  titles = c(
    "Table 14.1.1",
    "Demographic and Baseline Characteristics",
    text_md("*Safety Population*")
  ),
  footnotes = text_md(
    "Body mass index is given in kg/m^2^. Age is ≥ 50 years."
  )
) |>
  define_cols(
    label = c(
      stat_label = "Parameter\n  Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal") |>
  row_groups(by = "variable") |>
  footnote("All arms together.", cols = Total) |>
  footnote(
    "SD = standard deviation.",
    rows = stat_label == "Mean (SD)",
    cols = stat_label
  )
tbl
```

[TABLE]

Body mass index is given in kg/m². Age is ≥ 50 years.

a All arms together.

b SD = standard deviation.

 

Table 14.1.1

Demographic and Baseline Characteristics

*Safety Population*

 

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-footnotes-symbols_files/figure-html/page-1.png'

![The printed page of this
example](example-footnotes-symbols_files/figure-html/page-1.png)

``` r

emit(tbl, "footnotes-symbols.rtf") # or .pdf, .docx, .html
```
