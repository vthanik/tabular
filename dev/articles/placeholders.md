# Words in curly brackets: {page}, {npages}, {n} and others

Some texts have a word in curly brackets, such as
`"Page {page} of {npages}"`. You type the word, and the package prints
the value. Each word works only in its own place.

## All the words

| You type | It prints | Example | Used in |
|----|----|----|----|
| `{page}` | The number of this page | `2` | `preset(pagehead =, pagefoot =)` |
| `{npages}` | The number of pages in the whole file | `5` | `preset(pagehead =, pagefoot =)` |
| `{program}` | The name of the R file that makes the table | `t_14_1_1.R` | `preset(pagehead =, pagefoot =)` |
| `{program_path}` | The same, with its folders | `/study/t_14_1_1.R` | `preset(pagehead =, pagefoot =)` |
| `{datetime}` | The date and time when the table is made, in UTC (world time) | `28DEC2026 17:55:14` | `preset(pagehead =, pagefoot =)` |
| `{n}` | The number of subjects in the column | `86` | `preset(big_n_fmt =)`, `subgroup(big_n_fmt =)` |
| `{sex}`, or any other column of your data | The value of that column | `F` | `subgroup(label =)` |
| `{n}`, `{p}`, `{mean}`, or any other statistic | The value of that statistic | `53` | `pivot_ard(statistic =)` |
| Any column of `meta` | Its value for this plot | `ALT` | titles and footnotes of `figure(meta =)` |

If R does not know the file, for example when you type in the console,
`{program}` and `{program_path}` print `<interactive>`.

## Page numbers, program and date

They stand in the page header (`pagehead`) and the page footer
(`pagefoot`). Put them in the text where you want the value:

``` r

labels <- c(
  stat_label = "Statistic",
  placebo = "Placebo",
  drug_50 = "Drug 50",
  drug_100 = "Drug 100"
)
demo <- tabular(cdisc_saf_demo, titles = "Demographics") |>
  row_groups(by = "variable") |>
  define_cols(label = labels)

demo |>
  preset(
    pagehead = list(left = "Study ABC-123", right = "Page {page} of {npages}"),
    pagefoot = list(left = "Made on {datetime} UTC")
  ) |>
  show_pages()
```

![A demographics table with a page header that says Page 1 of 1, and a
footer with the
date](placeholders_files/figure-html/unnamed-chunk-2-1.png)

In a Word or RTF file, Word counts the pages itself. If you add text to
the file, the numbers are still right.

## The number of subjects

`define_cols(big_n = )` takes a number for each column. In `big_n_fmt`,
`{n}` stands for that number. If you say nothing, the text is `N={n}`.

``` r

n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

demo |>
  define_cols(placebo:Total, align = "decimal", big_n = n) |>
  preset(big_n_fmt = "(N={n})")
```

[TABLE]

 

Demographics

 

`N` and `n` are not the same in a clinical table. `N`, in the column
header, is the number of subjects in the group. `n`, in a row, is how
many of them that row counts. In the table above, the row name `n` comes
from the data. Only `{n}` in brackets is filled in.

## A value from your data

[`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
makes one page for each value of a column. In `label`, write the name of
that column in brackets:

``` r

bp <- subset(cdisc_saf_subgroup, paramcd == "SYSBP" & visit == "Baseline")

tabular(bp, titles = "Systolic blood pressure at baseline") |>
  define_cols(c(sex_n, paramcd, param, visit), visible = FALSE) |>
  define_cols(label = labels) |>
  subgroup("sex", label = "Sex: {sex}")
```

| Statistic  | Placebo      | Drug 50      | Drug 100     | Total        |
|------------|--------------|--------------|--------------|--------------|
| **Sex: F** |              |              |              |              |
| n          | 52           | 55           | 35           | 142          |
| Mean (SD)  | 142.9 (15.6) | 140.9 (16.9) | 142.1 (18.2) | 141.9 (16.7) |
| Median     | 142.0        | 140.0        | 142.0        | 142.0        |
| Min, Max   | 108, 180     | 100, 184     | 100, 180     | 100, 184     |
|            |              |              |              |              |
| **Sex: M** |              |              |              |              |
| n          | 33           | 41           | 37           | 111          |
| Mean (SD)  | 131.9 (16.5) | 138.4 (18.6) | 136.0 (14.8) | 135.7 (16.8) |
| Median     | 132.0        | 136.0        | 138.0        | 137.0        |
| Min, Max   | 90, 162      | 110, 188     | 107, 170     | 90, 188      |

 

Systolic blood pressure at baseline

 

## Statistics from an ARD

An ARD (analysis results data) holds one row for each statistic.
[`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
joins them into the text of a cell. In `statistic`, the word in brackets
is the name of the statistic:

``` r

pivot_ard(ard, statistic = "{n} ({p}%)") # prints 53 (62%)
```

Here `{n}` is a count from your data. It has nothing to do with the
`{n}` of `big_n_fmt`. To see which names your ARD has, run
`unique(ard$stat_name)`.

## To print a curly bracket

Write it twice. `{{` prints `{`, and `}}` prints `}`. This is for
titles, footnotes, labels and the page header and footer. Values in your
data are printed as they are.

A word that is not known in that place gives an error, so a typing
mistake never reaches your table:

``` r

demo |>
  preset(pagehead = list(right = "Page {pages}"))
#> Error:
#> ! Invalid preset knob value.
#> ✖ <tabular::preset_spec> object is invalid: - @pagehead slot 'right' has
#>   unknown placeholder(s): {pages}; recognised: {program}, {program_path},
#>   {datetime}, {page}, {npages}
```
