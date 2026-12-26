# Example: page header and footer

The protocol, the page number and the name of the program belong in the
page header and footer. Set them once with
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
and every later table has them, or use
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
for one table.

``` r

library(tabular)

tbl <- tabular(
  cdisc_saf_ae,
  titles = c(
    "Table 14.3.1",
    "Overview of Adverse Events",
    "Safety Population"
  )
) |>
  define_cols(
    label = c(
      stat_label = "Subjects with",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal") |>
  preset(
    pagehead = list(
      left = "Protocol: ABC-123",
      center = "Draft",
      right = "Page {page} of {npages}"
    ),
    pagefoot = list(left = "Program: t_ae.R", right = "Data cut: 15JAN2026")
  )
tbl
```

Protocol: ABC-123

Draft

Page 1 of 1

| Subjects with                | Placebo   | Drug 50   | Drug 100  | Total      |
|------------------------------|-----------|-----------|-----------|------------|
| Any TEAE                     | 65 (75.6) | 84 (87.5) | 68 (94.4) | 217 (85.4) |
| Any Serious AE (SAE)         |  0 ( 0.0) |  2 ( 2.1) |  1 ( 1.4) |   3 ( 1.2) |
| Any AE Related to Study Drug | 43 (50.0) | 77 (80.2) | 64 (88.9) | 184 (72.4) |
| Any AE Leading to Death      |  2 ( 2.3) |  1 ( 1.0) |  0 ( 0.0) |   3 ( 1.2) |
| Any AE Recovered / Resolved  | 47 (54.7) | 61 (63.5) | 49 (68.1) | 157 (61.8) |
|   Maximum severity: Mild     | 36 (41.9) | 21 (21.9) | 20 (27.8) |  77 (30.3) |
|   Maximum severity: Moderate | 24 (27.9) | 47 (49.0) | 40 (55.6) | 111 (43.7) |
|   Maximum severity: Severe   |  5 ( 5.8) | 16 (16.7) |  8 (11.1) |  29 (11.4) |

 

Table 14.3.1

Overview of Adverse Events

Safety Population

 

Program: t_ae.R

Data cut: 15JAN2026

`{page}` and `{npages}` are filled in on each page. `{program}` and
`{datetime}` print the name of the running script and the time.

## On the page

    #> Warning in sprintf(filenames, pages, format): 2 arguments not used by format
    #> 'example-page-header_files/figure-html/page-1.png'

![The printed page of this
example](example-page-header_files/figure-html/page-1.png)

``` r

emit(tbl, "page-header.rtf") # or .pdf, .docx, .html
```
