# Example: adverse events by SOC and preferred term

Each system organ class (SOC) is followed by its preferred terms, most
frequent first. The table is longer than one page, so it also shows how
to break it.

``` r

library(tabular)

n <- setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tbl <- tabular(
  cdisc_saf_aesocpt,
  titles = c(
    "Table 14.3.2",
    "Adverse Events by System Organ Class and Preferred Term",
    "Safety Population"
  ),
  footnotes = "A subject is counted once in each row."
) |>
  define_cols(
    label = c(
      term = "System Organ Class\n  Preferred Term",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100"
    )
  ) |>
  define_cols(term, indent = "indent_level") |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  define_cols(c(soc, row_type, n_total, soc_n), visible = FALSE) |>
  sort_rows(by = c("soc_n", "n_total"), descending = TRUE) |>
  style(rows = row_type == "soc", bold = TRUE) |>
  paginate(
    keep_together = "soc",
    orphan_floor = Inf,
    continuation = "(continued)"
  )
tbl
```

[TABLE]

A subject is counted once in each row.

 

Table 14.3.2

Adverse Events by System Organ Class and Preferred Term

Safety Population

 

- [`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
  sorts on the hidden counts. Sorting the printed text would put
  `9 (10.5)` after `10 (11.6)`.
- `keep_together = "soc"` with `orphan_floor = Inf` starts a new page
  before a class that does not fit. Without `orphan_floor`, a page can
  end inside a class.

## On the page

![The printed page of this
example](example-ae-soc-pt_files/figure-html/page-1.png)

![The printed page of this
example](example-ae-soc-pt_files/figure-html/page-2.png)

``` r

emit(tbl, "ae-soc-pt.rtf") # or .pdf, .docx, .html
```
