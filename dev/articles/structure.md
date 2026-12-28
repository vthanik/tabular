# Structure: columns, headers, and pagination

This article is about *shape*: which column does what, multi-level
headers, and how a table that is too long or too wide is split across
pages. It assumes you already have a wide frame (see [Data
in](https://vthanik.github.io/tabular/dev/articles/data-in.md)) and does
not cover cosmetics (see
[Presentation](https://vthanik.github.io/tabular/dev/articles/presentation.md)).

## Row grouping: `row_groups()`

Row structure is a fact about the whole table, so it is declared once
with
[`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
— not per column. `by` names only the **structural** grouping key
columns (section headers and hidden break keys), ordered outer to inner.
The visible row-label column (the statistic stub) is an ordinary
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
column, not a grouping key — it is indented automatically. `display` (a
single value) picks how the keys render:

| `display` | Use it for | Behaviour |
|----|----|----|
| `"section"` *(default)* | section variable (e.g. parameter) | each value becomes a **section-header row**; the key column is hidden |
| `"collapse"` | a visible row label | column stays; repeated values are suppressed |
| `"repeat"` | a visible row label | column stays; every row repeats the value |

A **break-only key** — hidden, contributing only group transitions (the
blank spacer and decimal-section reset) — is not a `display` mode: mark
the key `define_cols(visible = FALSE)` and list it in `by`.

[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
sets how columns look: choose the columns, then name the properties
(`label`, `align`, `width`, `format`, `visible`, `indent`, `big_n`). One
value goes to every chosen column; a named vector sets one value per
column. `indent` takes a fixed level, or the name of a column that holds
the level of each row.

``` r

data(cdisc_saf_demo, package = "tabular")
arms <- c("placebo", "drug_50", "drug_100", "Total")

tabular(cdisc_saf_demo, titles = "Demographics") |>
  define_cols(label = c(variable = "", stat_label = "")) |>
  define_cols(arms, align = "decimal") |>
  row_groups(by = "variable")
```

|  | placebo | drug_50 | drug_100 | Total |
|----|----|----|----|----|
| **Age (years)** |  |  |  |  |
| n | 86          | 96          | 72          | 254          |
| Mean (SD) | 75.2 (8.59) | 76.0 (8.11) | 73.8 (7.94) |  75.1 (8.25) |
| Median | 76.0        | 78.0        | 75.5        |  77.0        |
| Q1, Q3 | 69.2, 81.8  | 71.0, 82.0  | 70.5, 79.0  |  70.0, 81.0  |
| Min, Max | 52,   89    | 51,   88    | 56,   88    |  51,   89    |
|   |  |  |  |  |
| **Sex, n (%)** |  |  |  |  |
| F | 53 (61.6)   | 55 (57.3)   | 35 (48.6)   | 143 (56.3)   |
| M | 33 (38.4)   | 41 (42.7)   | 37 (51.4)   | 111 (43.7)   |
|   |  |  |  |  |
| **Race, n (%)** |  |  |  |  |
| WHITE | 78 (90.7)   | 90 (93.8)   | 62 (86.1)   | 230 (90.6)   |
| BLACK OR AFRICAN AMERICAN |  8 ( 9.3)   |  6 ( 6.2)   |  9 (12.5)   |  23 ( 9.1)   |
| ASIAN |  0 ( 0.0)   |  0 ( 0.0)   |  0 ( 0.0)   |   0 ( 0.0)   |
| AMERICAN INDIAN OR ALASKA NATIVE |  0 ( 0.0)   |  0 ( 0.0)   |  1 ( 1.4)   |   1 ( 0.4)   |

 

Demographics

 

`arms` is an ordinary character vector here, so the same code serves any
number of arms. A range works too:
`define_cols(placebo:Total, align = "decimal")`.

> **Indent from exactly one source.** `display = "section"` already
> indents its child rows one level, so the stub column (here
> `stat_label`) needs **no** `indent` — the section supplies it. (An
> explicit `indent` on the host *overrides* that auto-indent rather than
> stacking, so `indent = 1` there still yields a single level.) The same
> care applies to labels from
> [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md),
> which come out with a leading indent baked into the string: keep them
> as-is or [`trimws()`](https://rdrr.io/r/base/trimws.html) them and set
> `indent` yourself — don’t double up.

### Display modes and spacing

The default `display = "section"` is the submission shape. For a
listing, `display = "collapse"` keeps the keys as visible columns and
suppresses the repeats, so only the first row of each run carries the
label — swap in `"repeat"` when every row must be self-describing (an
export or QC view):

``` r

data(cdisc_saf_vital, package = "tabular")

tabular(cdisc_saf_vital, titles = "Vital Signs Listing") |>
  define_cols(
    label = c(param = "Parameter", visit = "Visit", stat_label = "Statistic")
  ) |>
  define_cols(paramcd, visible = FALSE) |>
  define_cols(placebo:drug_100, align = "decimal") |>
  row_groups(by = c("param", "visit"), display = "collapse", skip = FALSE)
```

| Parameter | Visit | Statistic | placebo | drug_50 | drug_100 |
|----|----|----|----|----|----|
| Diastolic Blood Pressure (mmHg) | Baseline | n |  85          |  96          |  72          |
|  |  | Mean (SD) |  75.7 (11.1) |  76.5 ( 9.7) |  77.1 ( 9.9) |
|  |  | Median |  76.0        |  76.0        |  78.0        |
|  |  | Min, Max |  40,   99    |  57,   100   |  51,   98    |
|  | Week 8 | n |  71          |  54          |  51          |
|  |  | Mean (SD) |  75.1 ( 9.2) |  74.9 ( 9.4) |  76.0 ( 9.1) |
|  |  | Median |  75.0        |  74.5        |  78.0        |
|  |  | Min, Max |  49,   98    |  55,   98    |  59,   94    |
|  | Week 16 | n |  67          |  32          |  33          |
|  |  | Mean (SD) |  74.3 (10.4) |  74.5 (10.0) |  75.3 (10.3) |
|  |  | Median |  76.0        |  75.5        |  76.0        |
|  |  | Min, Max |  50,   98    |  56,   92    |  50,   92    |
|  | End of Treatment | n |  74          |  59          |  56          |
|  |  | Mean (SD) |  73.1 (10.2) |  76.0 (10.6) |  75.2 ( 9.6) |
|  |  | Median |  72.0        |  76.0        |  77.0        |
|  |  | Min, Max |  50,   99    |  57,   100   |  56,   94    |
| Pulse Rate (beats/min) | Baseline | n |  85          |  96          |  72          |
|  |  | Mean (SD) |  70.4 (10.5) |  69.3 (10.0) |  69.6 ( 8.6) |
|  |  | Median |  70.0        |  68.0        |  67.5        |
|  |  | Min, Max |  51,   100   |  50,   98    |  52,   92    |
|  | Week 8 | n |  71          |  54          |  51          |
|  |  | Mean (SD) |  69.1 ( 8.9) |  69.8 (11.6) |  71.3 ( 8.7) |
|  |  | Median |  70.0        |  70.0        |  72.0        |
|  |  | Min, Max |  52,   90    |  49,   98    |  50,   90    |
|  | Week 16 | n |  67          |  32          |  33          |
|  |  | Mean (SD) |  68.2 ( 9.5) |  65.4 ( 9.2) |  68.9 ( 9.4) |
|  |  | Median |  66.0        |  66.5        |  68.0        |
|  |  | Min, Max |  50,   88    |  48,   88    |  51,   86    |
|  | End of Treatment | n |  74          |  59          |  56          |
|  |  | Mean (SD) |  71.4 (10.1) |  71.0 ( 9.9) |  70.7 ( 9.1) |
|  |  | Median |  71.0        |  72.0        |  71.0        |
|  |  | Min, Max |  51,   96    |  50,   90    |  53,   88    |
|  |  |  |  |  |  |
| Systolic Blood Pressure (mmHg) | Baseline | n |  85          |  96          |  72          |
|  |  | Mean (SD) | 138.6 (16.8) | 139.8 (17.6) | 139.0 (16.7) |
|  |  | Median | 140.0        | 138.5        | 140.0        |
|  |  | Min, Max |  90,   180   | 100,   188   | 100,   180   |
|  | Week 8 | n |  71          |  54          |  51          |
|  |  | Mean (SD) | 137.9 (17.6) | 136.1 (15.5) | 135.2 (16.2) |
|  |  | Median | 138.0        | 137.5        | 134.0        |
|  |  | Min, Max |  90,   189   | 100,   170   | 106,   188   |
|  | Week 16 | n |  67          |  32          |  33          |
|  |  | Mean (SD) | 135.3 (18.2) | 134.0 (14.2) | 135.3 (14.4) |
|  |  | Median | 134.0        | 131.5        | 138.0        |
|  |  | Min, Max |  90,   180   | 110,   165   | 110,   169   |
|  | End of Treatment | n |  74          |  59          |  56          |
|  |  | Mean (SD) | 135.0 (14.5) | 135.4 (15.9) | 133.4 (16.5) |
|  |  | Median | 132.0        | 132.0        | 130.0        |
|  |  | Min, Max | 100,   170   | 104,   170   | 100,   170   |
| Temperature (C) | Baseline | n |  86          |  95          |  72          |
|  |  | Mean (SD) |  36.6 ( 0.4) |  36.5 ( 0.4) |  36.6 ( 0.4) |
|  |  | Median |  36.7        |  36.6        |  36.6        |
|  |  | Min, Max |  35,   37    |  35,   37    |  36,   37    |
|  | Week 8 | n |  71          |  53          |  51          |
|  |  | Mean (SD) |  36.6 ( 0.4) |  36.6 ( 0.4) |  36.6 ( 0.4) |
|  |  | Median |  36.7        |  36.6        |  36.7        |
|  |  | Min, Max |  36,   37    |  36,   37    |  36,   37    |
|  | Week 16 | n |  67          |  31          |  33          |
|  |  | Mean (SD) |  36.7 ( 0.3) |  36.6 ( 0.4) |  36.6 ( 0.4) |
|  |  | Median |  36.7        |  36.6        |  36.7        |
|  |  | Min, Max |  36,   37    |  36,   37    |  36,   37    |
|  | End of Treatment | n |  74          |  59          |  56          |
|  |  | Mean (SD) |  36.7 ( 0.4) |  36.6 ( 0.4) |  36.6 ( 0.4) |
|  |  | Median |  36.8        |  36.7        |  36.7        |
|  |  | Min, Max |  35,   37    |  35,   38    |  36,   37    |

 

Vital Signs Listing

 

`skip` places the blank spacer rows between groups and follows the
`readr::read_csv(col_names = )` pattern: `TRUE` (the default) derives it
— a `"section"` key or a hidden break-only key breaks, a visible column
key runs continuous; `FALSE` inserts none (as in the listing above); a
character subset of `by` breaks on exactly those keys. Here a blank line
separates parameters but not the visits within one:

``` r

tabular(cdisc_saf_vital, titles = "Vital Signs by Parameter and Visit") |>
  define_cols(
    label = c(param = "Parameter", visit = "Visit", stat_label = "Statistic")
  ) |>
  define_cols(paramcd, visible = FALSE) |>
  define_cols(placebo:drug_100, align = "decimal") |>
  row_groups(by = c("param", "visit"), skip = "param")
```

| Statistic                           | placebo      | drug_50      | drug_100     |
|-------------------------------------|--------------|--------------|--------------|
| **Diastolic Blood Pressure (mmHg)** |              |              |              |
| **Baseline**                        |              |              |              |
| n                                   |  85          |  96          |  72          |
| Mean (SD)                           |  75.7 (11.1) |  76.5 ( 9.7) |  77.1 ( 9.9) |
| Median                              |  76.0        |  76.0        |  78.0        |
| Min, Max                            |  40,   99    |  57,   100   |  51,   98    |
| **Week 8**                          |              |              |              |
| n                                   |  71          |  54          |  51          |
| Mean (SD)                           |  75.1 ( 9.2) |  74.9 ( 9.4) |  76.0 ( 9.1) |
| Median                              |  75.0        |  74.5        |  78.0        |
| Min, Max                            |  49,   98    |  55,   98    |  59,   94    |
| **Week 16**                         |              |              |              |
| n                                   |  67          |  32          |  33          |
| Mean (SD)                           |  74.3 (10.4) |  74.5 (10.0) |  75.3 (10.3) |
| Median                              |  76.0        |  75.5        |  76.0        |
| Min, Max                            |  50,   98    |  56,   92    |  50,   92    |
| **End of Treatment**                |              |              |              |
| n                                   |  74          |  59          |  56          |
| Mean (SD)                           |  73.1 (10.2) |  76.0 (10.6) |  75.2 ( 9.6) |
| Median                              |  72.0        |  76.0        |  77.0        |
| Min, Max                            |  50,   99    |  57,   100   |  56,   94    |
|                                     |              |              |              |
| **Pulse Rate (beats/min)**          |              |              |              |
| **Baseline**                        |              |              |              |
| n                                   |  85          |  96          |  72          |
| Mean (SD)                           |  70.4 (10.5) |  69.3 (10.0) |  69.6 (8.6)  |
| Median                              |  70.0        |  68.0        |  67.5        |
| Min, Max                            |  51,   100   |  50,   98    |  52,   92    |
| **Week 8**                          |              |              |              |
| n                                   |  71          |  54          |  51          |
| Mean (SD)                           |  69.1 ( 8.9) |  69.8 (11.6) |  71.3 (8.7)  |
| Median                              |  70.0        |  70.0        |  72.0        |
| Min, Max                            |  52,   90    |  49,   98    |  50,   90    |
| **Week 16**                         |              |              |              |
| n                                   |  67          |  32          |  33          |
| Mean (SD)                           |  68.2 ( 9.5) |  65.4 ( 9.2) |  68.9 (9.4)  |
| Median                              |  66.0        |  66.5        |  68.0        |
| Min, Max                            |  50,   88    |  48,   88    |  51,   86    |
| **End of Treatment**                |              |              |              |
| n                                   |  74          |  59          |  56          |
| Mean (SD)                           |  71.4 (10.1) |  71.0 ( 9.9) |  70.7 (9.1)  |
| Median                              |  71.0        |  72.0        |  71.0        |
| Min, Max                            |  51,   96    |  50,   90    |  53,   88    |
|                                     |              |              |              |
|                                     |              |              |              |
| **Systolic Blood Pressure (mmHg)**  |              |              |              |
| **Baseline**                        |              |              |              |
| n                                   |  85          |  96          |  72          |
| Mean (SD)                           | 138.6 (16.8) | 139.8 (17.6) | 139.0 (16.7) |
| Median                              | 140.0        | 138.5        | 140.0        |
| Min, Max                            |  90,   180   | 100,   188   | 100,   180   |
| **Week 8**                          |              |              |              |
| n                                   |  71          |  54          |  51          |
| Mean (SD)                           | 137.9 (17.6) | 136.1 (15.5) | 135.2 (16.2) |
| Median                              | 138.0        | 137.5        | 134.0        |
| Min, Max                            |  90,   189   | 100,   170   | 106,   188   |
| **Week 16**                         |              |              |              |
| n                                   |  67          |  32          |  33          |
| Mean (SD)                           | 135.3 (18.2) | 134.0 (14.2) | 135.3 (14.4) |
| Median                              | 134.0        | 131.5        | 138.0        |
| Min, Max                            |  90,   180   | 110,   165   | 110,   169   |
| **End of Treatment**                |              |              |              |
| n                                   |  74          |  59          |  56          |
| Mean (SD)                           | 135.0 (14.5) | 135.4 (15.9) | 133.4 (16.5) |
| Median                              | 132.0        | 132.0        | 130.0        |
| Min, Max                            | 100,   170   | 104,   170   | 100,   170   |
|                                     |              |              |              |
| **Temperature (C)**                 |              |              |              |
| **Baseline**                        |              |              |              |
| n                                   |  86          |  95          |  72          |
| Mean (SD)                           |  36.6 (0.4)  |  36.5 (0.4)  |  36.6 (0.4)  |
| Median                              |  36.7        |  36.6        |  36.6        |
| Min, Max                            |  35,   37    |  35,   37    |  36,   37    |
| **Week 8**                          |              |              |              |
| n                                   |  71          |  53          |  51          |
| Mean (SD)                           |  36.6 (0.4)  |  36.6 (0.4)  |  36.6 (0.4)  |
| Median                              |  36.7        |  36.6        |  36.7        |
| Min, Max                            |  36,   37    |  36,   37    |  36,   37    |
| **Week 16**                         |              |              |              |
| n                                   |  67          |  31          |  33          |
| Mean (SD)                           |  36.7 (0.3)  |  36.6 (0.4)  |  36.6 (0.4)  |
| Median                              |  36.7        |  36.6        |  36.7        |
| Min, Max                            |  36,   37    |  36,   37    |  36,   37    |
| **End of Treatment**                |              |              |              |
| n                                   |  74          |  59          |  56          |
| Mean (SD)                           |  36.7 (0.4)  |  36.6 (0.4)  |  36.6 (0.4)  |
| Median                              |  36.8        |  36.7        |  36.7        |
| Min, Max                            |  35,   37    |  35,   38    |  36,   37    |

 

Vital Signs by Parameter and Visit

 

## BigN in the column headers

Pass the counts as one vector named by column. `big_n` adds an `N=` line
under each label, however many arms there are:

``` r

data(cdisc_saf_n, package = "tabular")
n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)

tabular(cdisc_saf_demo, titles = "Demographics") |>
  row_groups(by = "variable") |>
  define_cols(label = c(stat_label = "", placebo = "Placebo")) |>
  define_cols(placebo:Total, align = "decimal", big_n = n)
```

[TABLE]

 

Demographics

 

To print `(N=86)`, add `preset(big_n_fmt = "(N={n})")`, or put it in
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
for every table. `{n}` stands for the number (see [Words in curly
brackets](https://vthanik.github.io/tabular/dev/articles/placeholders.md)).
For no counts, leave `big_n` out; `define_cols(Total, big_n = FALSE)`
takes one away again.

> **Clinical convention:** BigN is the population denominator (from
> ADSL), **not** the number of rows in the domain dataset — compute it
> from the population, not from the summarised data.

## Multi-level headers and widths

[`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
builds spanning bands over groups of columns:

``` r

tabular(cdisc_saf_demo, titles = "Demographics") |>
  row_groups(by = "variable") |>
  define_cols(stat_label, label = "", width = "2.2in") |>
  define_cols(arms, align = "decimal", width = "1in") |>
  spanners("Treatment Group" = c("placebo", "drug_50", "drug_100", "Total"))
```

|  | Treatment Group |  |  |  |
|----|----|----|----|----|
|  | placebo | drug_50 | drug_100 | Total |
| **Age (years)** |  |  |  |  |
| n | 86          | 96          | 72          | 254          |
| Mean (SD) | 75.2 (8.59) | 76.0 (8.11) | 73.8 (7.94) |  75.1 (8.25) |
| Median | 76.0        | 78.0        | 75.5        |  77.0        |
| Q1, Q3 | 69.2, 81.8  | 71.0, 82.0  | 70.5, 79.0  |  70.0, 81.0  |
| Min, Max | 52,   89    | 51,   88    | 56,   88    |  51,   89    |
|   |  |  |  |  |
| **Sex, n (%)** |  |  |  |  |
| F | 53 (61.6)   | 55 (57.3)   | 35 (48.6)   | 143 (56.3)   |
| M | 33 (38.4)   | 41 (42.7)   | 37 (51.4)   | 111 (43.7)   |
|   |  |  |  |  |
| **Race, n (%)** |  |  |  |  |
| WHITE | 78 (90.7)   | 90 (93.8)   | 62 (86.1)   | 230 (90.6)   |
| BLACK OR AFRICAN AMERICAN |  8 ( 9.3)   |  6 ( 6.2)   |  9 (12.5)   |  23 ( 9.1)   |
| ASIAN |  0 ( 0.0)   |  0 ( 0.0)   |  0 ( 0.0)   |   0 ( 0.0)   |
| AMERICAN INDIAN OR ALASKA NATIVE |  0 ( 0.0)   |  0 ( 0.0)   |  1 ( 1.4)   |   1 ( 0.4)   |

 

Demographics

 

Widths: `"auto"` (default) sizes to content; a pinned value (`"1in"`,
`1.0`, `"20%"`) wraps within that width. A later
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
call changes only the properties it names, so a width you set stays
until you set another.

## Sorting rows

Display cells are formatted strings — `"54 (21.3)"` sorts lexically, not
numerically. The idiom: carry one hidden **numeric key** per sort level,
hide it with `define_cols(visible = FALSE)`, and hand the keys to
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md).
`descending` takes one value per key, so mixed-direction sorts are a
single call.

The bundled AE table ships its keys precomputed: `soc_n` (events in the
parent SOC, constant down each SOC block) and `n_total` (events on the
row). Sorting on both, descending, clusters every preferred term under
its SOC and orders both levels by frequency — the standard SAP ordering:

``` r

data(cdisc_saf_aesocpt, package = "tabular")

tabular(
  cdisc_saf_aesocpt,
  titles = "AEs by SOC and PT, descending frequency"
) |>
  define_cols(term, label = "SOC / Preferred Term", indent = "indent_level") |>
  define_cols(c(soc, row_type, n_total, soc_n), visible = FALSE) |>
  define_cols(arms, align = "decimal") |>
  sort_rows(by = c("soc_n", "n_total"), descending = c(TRUE, TRUE))
```

| SOC / Preferred Term | placebo | drug_50 | drug_100 | Total |
|----|----|----|----|----|
| TOTAL SUBJECTS WITH AN EVENT | 52 (60.5) | 81 (84.4) | 66 (91.7) | 199 (78.3) |
| SKIN AND SUBCUTANEOUS TISSUE DISORDERS | 19 (22.1) | 36 (37.5) | 35 (48.6) |  90 (35.4) |
| PRURITUS |  8 ( 9.3) | 21 (21.9) | 25 (34.7) |  54 (21.3) |
| ERYTHEMA |  8 ( 9.3) | 14 (14.6) | 14 (19.4) |  36 (14.2) |
| RASH |  5 ( 5.8) | 13 (13.5) |  8 (11.1) |  26 (10.2) |
| HYPERHIDROSIS |  2 ( 2.3) |  4 ( 4.2) |  8 (11.1) |  14 ( 5.5) |
| SKIN IRRITATION |  3 ( 3.5) |  6 ( 6.2) |  5 ( 6.9) |  14 ( 5.5) |
| GENERAL DISORDERS AND ADMINISTRATION SITE CONDITIONS | 15 (17.4) | 36 (37.5) | 30 (41.7) |  81 (31.9) |
| APPLICATION SITE PRURITUS |  6 ( 7.0) | 23 (24.0) | 21 (29.2) |  50 (19.7) |
| APPLICATION SITE ERYTHEMA |  3 ( 3.5) | 13 (13.5) | 14 (19.4) |  30 (11.8) |
| APPLICATION SITE DERMATITIS |  5 ( 5.8) |  9 ( 9.4) |  7 ( 9.7) |  21 ( 8.3) |
| APPLICATION SITE IRRITATION |  3 ( 3.5) |  9 ( 9.4) |  9 (12.5) |  21 ( 8.3) |
| APPLICATION SITE VESICLES |  1 ( 1.2) |  5 ( 5.2) |  5 ( 6.9) |  11 ( 4.3) |
| GASTROINTESTINAL DISORDERS | 13 (15.1) | 12 (12.5) | 17 (23.6) |  42 (16.5) |
| DIARRHOEA |  9 (10.5) |  5 ( 5.2) |  3 ( 4.2) |  17 ( 6.7) |
| VOMITING |  3 ( 3.5) |  4 ( 4.2) |  6 ( 8.3) |  13 ( 5.1) |
| NAUSEA |  3 ( 3.5) |  3 ( 3.1) |  6 ( 8.3) |  12 ( 4.7) |
| ABDOMINAL PAIN |  1 ( 1.2) |  3 ( 3.1) |  1 ( 1.4) |   5 ( 2.0) |
| SALIVARY HYPERSECRETION |  0 ( 0.0) |  0 ( 0.0) |  4 ( 5.6) |   4 ( 1.6) |
| NERVOUS SYSTEM DISORDERS |  6 ( 7.0) | 18 (18.8) | 17 (23.6) |  41 (16.1) |
| DIZZINESS |  2 ( 2.3) |  9 ( 9.4) | 10 (13.9) |  21 ( 8.3) |
| HEADACHE |  3 ( 3.5) |  3 ( 3.1) |  5 ( 6.9) |  11 ( 4.3) |
| SYNCOPE |  0 ( 0.0) |  5 ( 5.2) |  2 ( 2.8) |   7 ( 2.8) |
| SOMNOLENCE |  2 ( 2.3) |  3 ( 3.1) |  1 ( 1.4) |   6 ( 2.4) |
| TRANSIENT ISCHAEMIC ATTACK |  0 ( 0.0) |  2 ( 2.1) |  1 ( 1.4) |   3 ( 1.2) |
| CARDIAC DISORDERS |  7 ( 8.1) | 12 (12.5) | 14 (19.4) |  33 (13.0) |
| SINUS BRADYCARDIA |  2 ( 2.3) |  7 ( 7.3) |  8 (11.1) |  17 ( 6.7) |
| MYOCARDIAL INFARCTION |  4 ( 4.7) |  2 ( 2.1) |  4 ( 5.6) |  10 ( 3.9) |
| ATRIAL FIBRILLATION |  1 ( 1.2) |  2 ( 2.1) |  2 ( 2.8) |   5 ( 2.0) |
| SUPRAVENTRICULAR EXTRASYSTOLES |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| VENTRICULAR EXTRASYSTOLES |  0 ( 0.0) |  2 ( 2.1) |  1 ( 1.4) |   3 ( 1.2) |
| INFECTIONS AND INFESTATIONS | 12 (14.0) |  6 ( 6.2) | 11 (15.3) |  29 (11.4) |
|  |  |  |  |  |
| NASOPHARYNGITIS |  2 ( 2.3) |  4 ( 4.2) |  6 ( 8.3) |  12 ( 4.7) |
| UPPER RESPIRATORY TRACT INFECTION |  6 ( 7.0) |  1 ( 1.0) |  3 ( 4.2) |  10 ( 3.9) |
| INFLUENZA |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| URINARY TRACT INFECTION |  2 ( 2.3) |  0 ( 0.0) |  1 ( 1.4) |   3 ( 1.2) |
| CYSTITIS |  1 ( 1.2) |  0 ( 0.0) |  1 ( 1.4) |   2 ( 0.8) |
| RESPIRATORY, THORACIC AND MEDIASTINAL DISORDERS |  5 ( 5.8) |  8 ( 8.3) |  9 (12.5) |  22 ( 8.7) |
| COUGH |  1 ( 1.2) |  5 ( 5.2) |  5 ( 6.9) |  11 ( 4.3) |
| NASAL CONGESTION |  3 ( 3.5) |  1 ( 1.0) |  3 ( 4.2) |   7 ( 2.8) |
| DYSPNOEA |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| EPISTAXIS |  0 ( 0.0) |  1 ( 1.0) |  2 ( 2.8) |   3 ( 1.2) |
| PHARYNGOLARYNGEAL PAIN |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| PSYCHIATRIC DISORDERS |  7 ( 8.1) |  9 ( 9.4) |  3 ( 4.2) |  19 ( 7.5) |
| CONFUSIONAL STATE |  2 ( 2.3) |  3 ( 3.1) |  1 ( 1.4) |   6 ( 2.4) |
| AGITATION |  2 ( 2.3) |  3 ( 3.1) |  0 ( 0.0) |   5 ( 2.0) |
| INSOMNIA |  2 ( 2.3) |  0 ( 0.0) |  2 ( 2.8) |   4 ( 1.6) |
| ANXIETY |  0 ( 0.0) |  3 ( 3.1) |  0 ( 0.0) |   3 ( 1.2) |
| DELUSION |  1 ( 1.2) |  0 ( 0.0) |  1 ( 1.4) |   2 ( 0.8) |
| MUSCULOSKELETAL AND CONNECTIVE TISSUE DISORDERS |  3 ( 3.5) |  6 ( 6.2) |  5 ( 6.9) |  14 ( 5.5) |
| BACK PAIN |  1 ( 1.2) |  1 ( 1.0) |  3 ( 4.2) |   5 ( 2.0) |
| ARTHRALGIA |  1 ( 1.2) |  2 ( 2.1) |  1 ( 1.4) |   4 ( 1.6) |
| SHOULDER PAIN |  1 ( 1.2) |  2 ( 2.1) |  0 ( 0.0) |   3 ( 1.2) |
| MUSCLE SPASMS |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| ARTHRITIS |  0 ( 0.0) |  0 ( 0.0) |  1 ( 1.4) |   1 ( 0.4) |
| INVESTIGATIONS |  5 ( 5.8) |  4 ( 4.2) |  3 ( 4.2) |  12 ( 4.7) |
| ELECTROCARDIOGRAM ST SEGMENT DEPRESSION |  4 ( 4.7) |  1 ( 1.0) |  0 ( 0.0) |   5 ( 2.0) |
| ELECTROCARDIOGRAM T WAVE INVERSION |  2 ( 2.3) |  1 ( 1.0) |  1 ( 1.4) |   4 ( 1.6) |
| BLOOD GLUCOSE INCREASED |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| ELECTROCARDIOGRAM T WAVE AMPLITUDE DECREASED |  1 ( 1.2) |  1 ( 1.0) |  0 ( 0.0) |   2 ( 0.8) |
| BIOPSY |  0 ( 0.0) |  0 ( 0.0) |  1 ( 1.4) |   1 ( 0.4) |

 

AEs by SOC and PT, descending frequency

 

Because `soc_n` is constant within a SOC block and never smaller than
any PT’s `n_total` inside it, each SOC’s summary row sorts to the top of
its own block — no separate “parent first” switch needed.

## Pagination — long tables

[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
derives the rows-per-page budget from the preset (paper, font, margins)
and the title/footnote/header line counts — you never set rows-per-page
by hand. With `keep_together`, a page break never leaves one or two rows
of a group alone:

``` r

data(cdisc_saf_aesocpt, package = "tabular")
ae_pages <- tabular(cdisc_saf_aesocpt, titles = "AEs by SOC and PT") |>
  define_cols(term, label = "SOC / Preferred Term", indent = "indent_level") |>
  define_cols(c(soc, row_type, n_total, soc_n), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal") |>
  paginate(
    keep_together = "soc",
    orphan_floor = 4,
    widow_floor = 2,
    continuation = "(continued)"
  )
ae_pages
```

| SOC / Preferred Term | placebo | drug_50 | drug_100 | Total |
|----|----|----|----|----|
| TOTAL SUBJECTS WITH AN EVENT | 52 (60.5) | 81 (84.4) | 66 (91.7) | 199 (78.3) |
| SKIN AND SUBCUTANEOUS TISSUE DISORDERS | 19 (22.1) | 36 (37.5) | 35 (48.6) |  90 (35.4) |
| PRURITUS |  8 ( 9.3) | 21 (21.9) | 25 (34.7) |  54 (21.3) |
| ERYTHEMA |  8 ( 9.3) | 14 (14.6) | 14 (19.4) |  36 (14.2) |
| RASH |  5 ( 5.8) | 13 (13.5) |  8 (11.1) |  26 (10.2) |
| HYPERHIDROSIS |  2 ( 2.3) |  4 ( 4.2) |  8 (11.1) |  14 ( 5.5) |
| SKIN IRRITATION |  3 ( 3.5) |  6 ( 6.2) |  5 ( 6.9) |  14 ( 5.5) |
| GENERAL DISORDERS AND ADMINISTRATION SITE CONDITIONS | 15 (17.4) | 36 (37.5) | 30 (41.7) |  81 (31.9) |
| APPLICATION SITE PRURITUS |  6 ( 7.0) | 23 (24.0) | 21 (29.2) |  50 (19.7) |
| APPLICATION SITE ERYTHEMA |  3 ( 3.5) | 13 (13.5) | 14 (19.4) |  30 (11.8) |
| APPLICATION SITE DERMATITIS |  5 ( 5.8) |  9 ( 9.4) |  7 ( 9.7) |  21 ( 8.3) |
| APPLICATION SITE IRRITATION |  3 ( 3.5) |  9 ( 9.4) |  9 (12.5) |  21 ( 8.3) |
| APPLICATION SITE VESICLES |  1 ( 1.2) |  5 ( 5.2) |  5 ( 6.9) |  11 ( 4.3) |
| GASTROINTESTINAL DISORDERS | 13 (15.1) | 12 (12.5) | 17 (23.6) |  42 (16.5) |
| DIARRHOEA |  9 (10.5) |  5 ( 5.2) |  3 ( 4.2) |  17 ( 6.7) |
| VOMITING |  3 ( 3.5) |  4 ( 4.2) |  6 ( 8.3) |  13 ( 5.1) |
| NAUSEA |  3 ( 3.5) |  3 ( 3.1) |  6 ( 8.3) |  12 ( 4.7) |
| ABDOMINAL PAIN |  1 ( 1.2) |  3 ( 3.1) |  1 ( 1.4) |   5 ( 2.0) |
| SALIVARY HYPERSECRETION |  0 ( 0.0) |  0 ( 0.0) |  4 ( 5.6) |   4 ( 1.6) |
| NERVOUS SYSTEM DISORDERS |  6 ( 7.0) | 18 (18.8) | 17 (23.6) |  41 (16.1) |
| DIZZINESS |  2 ( 2.3) |  9 ( 9.4) | 10 (13.9) |  21 ( 8.3) |
| HEADACHE |  3 ( 3.5) |  3 ( 3.1) |  5 ( 6.9) |  11 ( 4.3) |
| SYNCOPE |  0 ( 0.0) |  5 ( 5.2) |  2 ( 2.8) |   7 ( 2.8) |
| SOMNOLENCE |  2 ( 2.3) |  3 ( 3.1) |  1 ( 1.4) |   6 ( 2.4) |
| TRANSIENT ISCHAEMIC ATTACK |  0 ( 0.0) |  2 ( 2.1) |  1 ( 1.4) |   3 ( 1.2) |
| CARDIAC DISORDERS |  7 ( 8.1) | 12 (12.5) | 14 (19.4) |  33 (13.0) |
| SINUS BRADYCARDIA |  2 ( 2.3) |  7 ( 7.3) |  8 (11.1) |  17 ( 6.7) |
| MYOCARDIAL INFARCTION |  4 ( 4.7) |  2 ( 2.1) |  4 ( 5.6) |  10 ( 3.9) |
| ATRIAL FIBRILLATION |  1 ( 1.2) |  2 ( 2.1) |  2 ( 2.8) |   5 ( 2.0) |
| SUPRAVENTRICULAR EXTRASYSTOLES |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| VENTRICULAR EXTRASYSTOLES |  0 ( 0.0) |  2 ( 2.1) |  1 ( 1.4) |   3 ( 1.2) |
|  |  |  |  |  |
| INFECTIONS AND INFESTATIONS | 12 (14.0) |  6 ( 6.2) | 11 (15.3) |  29 (11.4) |
| NASOPHARYNGITIS |  2 ( 2.3) |  4 ( 4.2) |  6 ( 8.3) |  12 ( 4.7) |
| UPPER RESPIRATORY TRACT INFECTION |  6 ( 7.0) |  1 ( 1.0) |  3 ( 4.2) |  10 ( 3.9) |
| INFLUENZA |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| URINARY TRACT INFECTION |  2 ( 2.3) |  0 ( 0.0) |  1 ( 1.4) |   3 ( 1.2) |
| CYSTITIS |  1 ( 1.2) |  0 ( 0.0) |  1 ( 1.4) |   2 ( 0.8) |
| RESPIRATORY, THORACIC AND MEDIASTINAL DISORDERS |  5 ( 5.8) |  8 ( 8.3) |  9 (12.5) |  22 ( 8.7) |
| COUGH |  1 ( 1.2) |  5 ( 5.2) |  5 ( 6.9) |  11 ( 4.3) |
| NASAL CONGESTION |  3 ( 3.5) |  1 ( 1.0) |  3 ( 4.2) |   7 ( 2.8) |
| DYSPNOEA |  1 ( 1.2) |  1 ( 1.0) |  1 ( 1.4) |   3 ( 1.2) |
| EPISTAXIS |  0 ( 0.0) |  1 ( 1.0) |  2 ( 2.8) |   3 ( 1.2) |
| PHARYNGOLARYNGEAL PAIN |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| PSYCHIATRIC DISORDERS |  7 ( 8.1) |  9 ( 9.4) |  3 ( 4.2) |  19 ( 7.5) |
| CONFUSIONAL STATE |  2 ( 2.3) |  3 ( 3.1) |  1 ( 1.4) |   6 ( 2.4) |
| AGITATION |  2 ( 2.3) |  3 ( 3.1) |  0 ( 0.0) |   5 ( 2.0) |
| INSOMNIA |  2 ( 2.3) |  0 ( 0.0) |  2 ( 2.8) |   4 ( 1.6) |
| ANXIETY |  0 ( 0.0) |  3 ( 3.1) |  0 ( 0.0) |   3 ( 1.2) |
| DELUSION |  1 ( 1.2) |  0 ( 0.0) |  1 ( 1.4) |   2 ( 0.8) |
| MUSCULOSKELETAL AND CONNECTIVE TISSUE DISORDERS |  3 ( 3.5) |  6 ( 6.2) |  5 ( 6.9) |  14 ( 5.5) |
| BACK PAIN |  1 ( 1.2) |  1 ( 1.0) |  3 ( 4.2) |   5 ( 2.0) |
| ARTHRALGIA |  1 ( 1.2) |  2 ( 2.1) |  1 ( 1.4) |   4 ( 1.6) |
| SHOULDER PAIN |  1 ( 1.2) |  2 ( 2.1) |  0 ( 0.0) |   3 ( 1.2) |
| MUSCLE SPASMS |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| ARTHRITIS |  0 ( 0.0) |  0 ( 0.0) |  1 ( 1.4) |   1 ( 0.4) |
| INVESTIGATIONS |  5 ( 5.8) |  4 ( 4.2) |  3 ( 4.2) |  12 ( 4.7) |
| ELECTROCARDIOGRAM ST SEGMENT DEPRESSION |  4 ( 4.7) |  1 ( 1.0) |  0 ( 0.0) |   5 ( 2.0) |
| ELECTROCARDIOGRAM T WAVE INVERSION |  2 ( 2.3) |  1 ( 1.0) |  1 ( 1.4) |   4 ( 1.6) |
| BLOOD GLUCOSE INCREASED |  0 ( 0.0) |  1 ( 1.0) |  1 ( 1.4) |   2 ( 0.8) |
| ELECTROCARDIOGRAM T WAVE AMPLITUDE DECREASED |  1 ( 1.2) |  1 ( 1.0) |  0 ( 0.0) |   2 ( 0.8) |
| BIOPSY |  0 ( 0.0) |  0 ( 0.0) |  1 ( 1.4) |   1 ( 0.4) |

 

AEs by SOC and PT

 

The preview above is one continuous table: row pagination,
`keep_together`, and the `continuation` marker materialise only in the
**paged backends** (RTF, PDF, DOCX), not in HTML. Emit to one of those
to see the page breaks:

``` r

emit(ae_pages, "ae_soc_pt.pdf") # continuation marker repeats on each continued page
```

The two numbers belong to a page that ends inside a group:
`orphan_floor` rows of the group stay on it, and `widow_floor` rows go
on to the next page. To break pages only before or after a group, use
`orphan_floor = Inf`:

``` r

ae_pages |>
  paginate(keep_together = "soc", orphan_floor = Inf) |>
  emit("ae_soc_pt.pdf")
```

This can leave empty space at the end of a page, because the next group
moves to a new page as a whole. A group that is longer than a page still
breaks.

## Panels — wide tables

When the columns don’t fit one page, `paginate(panels = N)` splits the
**non-stub** columns into `N` chunks and repeats the stub on each panel
(so the row labels reappear). The stub defaults to the
[`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
keys; name it explicitly with `repeat_cols` to carry the row label too:

``` r

wide_split <- tabular(cdisc_saf_demo, titles = "Demographics (wide split)") |>
  define_cols(label = c(variable = "", stat_label = "")) |>
  define_cols(arms, align = "decimal") |>
  row_groups(by = "variable") |>
  paginate(
    panels = 2,
    repeat_cols = c("variable", "stat_label"), # both ride every panel
    continuation = "(continued)"
  )
wide_split
```

|  | Panel 1 |  | Panel 2 |  |
|----|----|----|----|----|
|  | placebo | drug_50 | drug_100 | Total |
| **Age (years)** |  |  |  |  |
| n | 86          | 96          | 72          | 254          |
| Mean (SD) | 75.2 (8.59) | 76.0 (8.11) | 73.8 (7.94) |  75.1 (8.25) |
| Median | 76.0        | 78.0        | 75.5        |  77.0        |
| Q1, Q3 | 69.2, 81.8  | 71.0, 82.0  | 70.5, 79.0  |  70.0, 81.0  |
| Min, Max | 52,   89    | 51,   88    | 56,   88    |  51,   89    |
|   |  |  |  |  |
| **Sex, n (%)** |  |  |  |  |
| F | 53 (61.6)   | 55 (57.3)   | 35 (48.6)   | 143 (56.3)   |
| M | 33 (38.4)   | 41 (42.7)   | 37 (51.4)   | 111 (43.7)   |
|   |  |  |  |  |
| **Race, n (%)** |  |  |  |  |
| WHITE | 78 (90.7)   | 90 (93.8)   | 62 (86.1)   | 230 (90.6)   |
| BLACK OR AFRICAN AMERICAN |  8 ( 9.3)   |  6 ( 6.2)   |  9 (12.5)   |  23 ( 9.1)   |
| ASIAN |  0 ( 0.0)   |  0 ( 0.0)   |  0 ( 0.0)   |   0 ( 0.0)   |
| AMERICAN INDIAN OR ALASKA NATIVE |  0 ( 0.0)   |  0 ( 0.0)   |  1 ( 1.4)   |   1 ( 0.4)   |

 

Demographics (wide split)

 

Panels are a paged-backend feature: in HTML and Markdown the table stays
one continuous block (the preview above), while RTF, PDF, and DOCX place
each panel on its own page with the stub columns repeated. Emit to a
paged backend to see the split:

``` r

emit(wide_split, "demographics_wide.pdf") # panel 2 carries the (continued) marker
```

Two things to know:

- **`panels = N` splits into `N` *equal* chunks** — there is no explicit
  split position (no “first 5, then the rest”). Equal split is fine for
  page-fit; if you need a specific boundary, that is a known limitation.
- **`panels` is a positive integer** (default `1` = no split).
  Width-aware automatic splitting is a planned future feature, not a
  current option.

## Subgroups and per-page BigN

[`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
partitions the table — one page block per value, with a banner and a
hard page break. A partition-constant column can ride into the banner:

``` r

data(cdisc_saf_subgroup, package = "tabular")
tabular(cdisc_saf_subgroup, titles = "Vital signs by sex") |>
  define_cols(
    label = c(param = "Parameter", visit = "Visit", stat_label = "Statistic")
  ) |>
  define_cols(c(sex, sex_n, paramcd), visible = FALSE) |>
  row_groups(by = c("param", "visit")) |>
  define_cols(placebo:Total, align = "decimal") |>
  subgroup(by = "sex", label = "Sex: {sex} (N = {sex_n})") # page total in banner
```

| Statistic               | placebo      | drug_50      | drug_100     | Total        |
|-------------------------|--------------|--------------|--------------|--------------|
| **Sex: F (N = 143)**    |              |              |              |              |
| **Diastolic BP (mmHg)** |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  52          |  55          |  35          | 142          |
| Mean (SD)               |  75.6 (11.9) |  76.1 (10.2) |  76.3 (10.8) |  76.0 (10.9) |
| Median                  |  77.0        |  76.0        |  79.0        |  78.0        |
| Min, Max                |  40,   98    |  57,   98    |  51,   96    |  40,   98    |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  41          |  33          |  23          |  97          |
| Mean (SD)               |  75.4 (9.8)  |  76.6 (10.4) |  74.8 (9.4)  |  75.7 (9.8)  |
| Median                  |  78.0        |  78.0        |  78.0        |  78.0        |
| Min, Max                |  49,   98    |  55,   98    |  59,   90    |  49,   98    |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  38          |  20          |  16          |  74          |
| Mean (SD)               |  75.3 (10.8) |  75.3 (11.1) |  76.2 (10.8) |  75.5 (10.7) |
| Median                  |  78.0        |  76.5        |  78.0        |  78.0        |
| Min, Max                |  52,   98    |  56,   92    |  56,   92    |  52,   98    |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  43          |  36          |  27          | 106          |
| Mean (SD)               |  72.6 (11.0) |  77.2 (11.5) |  76.3 (11.7) |  75.1 (11.4) |
| Median                  |  70.0        |  78.0        |  80.0        |  78.0        |
| Min, Max                |  50,   98    |  59,   100   |  56,   94    |  50,   100   |
|                         |              |              |              |              |
| **Systolic BP (mmHg)**  |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  52          |  55          |  35          | 142          |
| Mean (SD)               | 142.9 (15.6) | 140.9 (16.9) | 142.1 (18.2) | 141.9 (16.7) |
| Median                  | 142.0        | 140.0        | 142.0        | 142.0        |
| Min, Max                | 108,   180   | 100,   184   | 100,   180   | 100,   184   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  41          |  33          |  23          |  97          |
| Mean (SD)               | 139.4 (16.9) | 139.4 (14.9) | 139.0 (20.7) | 139.3 (17.1) |
| Median                  | 139.0        | 138.0        | 140.0        | 140.0        |
| Min, Max                | 106,   180   | 100,   170   | 106,   188   | 100,   188   |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  38          |  20          |  16          |  74          |
| Mean (SD)               | 138.9 (17.7) | 136.8 (14.0) | 143.8 (12.3) | 139.4 (15.7) |
| Median                  | 140.0        | 135.0        | 141.0        | 140.0        |
| Min, Max                | 110,   180   | 110,   165   | 121,   169   | 110,   180   |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  43          |  36          |  27          | 106          |
| Mean (SD)               | 138.4 (14.5) | 140.2 (15.2) | 140.0 (18.9) | 139.4 (15.9) |
| Median                  | 138.0        | 140.0        | 140.0        | 140.0        |
| Min, Max                | 115,   170   | 104,   170   | 100,   170   | 100,   170   |
|                         |              |              |              |              |
| **Sex: M (N = 111)**    |              |              |              |              |
| **Diastolic BP (mmHg)** |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  33          |  41          |  37          | 111          |
| Mean (SD)               |  75.8 (9.9)  |  77.0 (9.0)  |  77.7 (9.1)  |  76.9 (9.2)  |
| Median                  |  74.0        |  76.0        |  76.0        |  76.0        |
| Min, Max                |  56,   99    |  60,   100   |  60,   98    |  56,   100   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  30          |  21          |  28          |  79          |
| Mean (SD)               |  74.8 (8.4)  |  72.2 (6.9)  |  76.9 (8.9)  |  74.9 (8.3)  |
| Median                  |  73.5        |  74.0        |  77.5        |  75.0        |
| Min, Max                |  60,   92    |  56,   82    |  60,   94    |  56,   94    |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  29          |  12          |  17          |  58          |
| Mean (SD)               |  72.9 (9.8)  |  73.1 (8.1)  |  74.5 (10.0) |  73.4 (9.4)  |
| Median                  |  72.0        |  72.5        |  75.0        |  73.5        |
| Min, Max                |  50,   90    |  62,   84    |  50,   90    |  50,   90    |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  31          |  23          |  29          |  83          |
| Mean (SD)               |  73.7 (9.0)  |  74.2 (9.1)  |  74.2 (7.2)  |  74.0 (8.3)  |
| Median                  |  72.0        |  75.0        |  76.0        |  74.0        |
| Min, Max                |  60,   99    |  57,   90    |  60,   86    |  57,   99    |
|                         |              |              |              |              |
| **Systolic BP (mmHg)**  |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  33          |  41          |  37          | 111          |
| Mean (SD)               | 131.9 (16.5) | 138.4 (18.6) | 136.0 (14.8) | 135.7 (16.8) |
| Median                  | 132.0        | 136.0        | 138.0        | 137.0        |
| Min, Max                |  90,   162   | 110,   188   | 107,   170   |  90,   188   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  30          |  21          |  28          |  79          |
| Mean (SD)               | 136.0 (18.7) | 131.0 (15.3) | 132.0 (10.8) | 133.3 (15.3) |
| Median                  | 138.0        | 131.0        | 131.0        | 132.0        |
| Min, Max                |  90,   189   | 102,   162   | 110,   158   |  90,   189   |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  29          |  12          |  17          |  58          |
| Mean (SD)               | 130.5 (18.1) | 129.2 (14.0) | 127.3 (11.6) | 129.3 (15.4) |
| Median                  | 130.0        | 130.0        | 125.0        | 129.0        |
| Min, Max                |  90,   178   | 110,   154   | 110,   150   |  90,   178   |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  31          |  23          |  29          |  83          |
| Mean (SD)               | 130.2 (13.4) | 127.9 (14.1) | 127.3 (11.1) | 128.5 (12.8) |
| Median                  | 131.0        | 124.0        | 130.0        | 130.0        |
| Min, Max                | 100,   164   | 104,   156   | 100,   146   | 100,   164   |

 

Vital signs by sex

 

For a **different `(N=)` per arm on each page** (the column headers
re-resolving per subgroup), pass `big_n` — a small table of N per page ×
arm. No bundled dataset carries per-arm-per-page counts, so build it
inline (this is also the shape `big_n` expects):

``` r

big_n <- tibble::tribble(
  ~sex , ~placebo , ~drug_50 , ~drug_100 , ~Total ,
  "F"  , 53L      , 55L      , 35L       , 143L   ,
  "M"  , 33L      , 41L      , 37L       , 111L
)

tabular(cdisc_saf_subgroup, titles = "Vital signs by sex") |>
  define_cols(
    label = c(param = "Parameter", visit = "Visit", stat_label = "Statistic")
  ) |>
  define_cols(c(sex_n, paramcd), visible = FALSE) |>
  row_groups(by = c("param", "visit")) |>
  define_cols(placebo:Total, align = "decimal") |>
  subgroup(by = "sex", label = "Sex: {sex}", big_n = big_n) # per-page (N=) per arm
```

| Statistic               | placebo      | drug_50      | drug_100     | Total        |
|-------------------------|--------------|--------------|--------------|--------------|
| **Sex: F**              |              |              |              |              |
|                         | (N=53)       | (N=55)       | (N=35)       | (N=143)      |
| **Diastolic BP (mmHg)** |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  52          |  55          |  35          | 142          |
| Mean (SD)               |  75.6 (11.9) |  76.1 (10.2) |  76.3 (10.8) |  76.0 (10.9) |
| Median                  |  77.0        |  76.0        |  79.0        |  78.0        |
| Min, Max                |  40,   98    |  57,   98    |  51,   96    |  40,   98    |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  41          |  33          |  23          |  97          |
| Mean (SD)               |  75.4 (9.8)  |  76.6 (10.4) |  74.8 (9.4)  |  75.7 (9.8)  |
| Median                  |  78.0        |  78.0        |  78.0        |  78.0        |
| Min, Max                |  49,   98    |  55,   98    |  59,   90    |  49,   98    |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  38          |  20          |  16          |  74          |
| Mean (SD)               |  75.3 (10.8) |  75.3 (11.1) |  76.2 (10.8) |  75.5 (10.7) |
| Median                  |  78.0        |  76.5        |  78.0        |  78.0        |
| Min, Max                |  52,   98    |  56,   92    |  56,   92    |  52,   98    |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  43          |  36          |  27          | 106          |
| Mean (SD)               |  72.6 (11.0) |  77.2 (11.5) |  76.3 (11.7) |  75.1 (11.4) |
| Median                  |  70.0        |  78.0        |  80.0        |  78.0        |
| Min, Max                |  50,   98    |  59,   100   |  56,   94    |  50,   100   |
|                         |              |              |              |              |
| **Systolic BP (mmHg)**  |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  52          |  55          |  35          | 142          |
| Mean (SD)               | 142.9 (15.6) | 140.9 (16.9) | 142.1 (18.2) | 141.9 (16.7) |
| Median                  | 142.0        | 140.0        | 142.0        | 142.0        |
| Min, Max                | 108,   180   | 100,   184   | 100,   180   | 100,   184   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  41          |  33          |  23          |  97          |
| Mean (SD)               | 139.4 (16.9) | 139.4 (14.9) | 139.0 (20.7) | 139.3 (17.1) |
| Median                  | 139.0        | 138.0        | 140.0        | 140.0        |
| Min, Max                | 106,   180   | 100,   170   | 106,   188   | 100,   188   |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  38          |  20          |  16          |  74          |
| Mean (SD)               | 138.9 (17.7) | 136.8 (14.0) | 143.8 (12.3) | 139.4 (15.7) |
| Median                  | 140.0        | 135.0        | 141.0        | 140.0        |
| Min, Max                | 110,   180   | 110,   165   | 121,   169   | 110,   180   |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  43          |  36          |  27          | 106          |
| Mean (SD)               | 138.4 (14.5) | 140.2 (15.2) | 140.0 (18.9) | 139.4 (15.9) |
| Median                  | 138.0        | 140.0        | 140.0        | 140.0        |
| Min, Max                | 115,   170   | 104,   170   | 100,   170   | 100,   170   |
|                         |              |              |              |              |
| **Sex: M**              |              |              |              |              |
|                         | (N=33)       | (N=41)       | (N=37)       | (N=111)      |
| **Diastolic BP (mmHg)** |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  33          |  41          |  37          | 111          |
| Mean (SD)               |  75.8 (9.9)  |  77.0 (9.0)  |  77.7 (9.1)  |  76.9 (9.2)  |
| Median                  |  74.0        |  76.0        |  76.0        |  76.0        |
| Min, Max                |  56,   99    |  60,   100   |  60,   98    |  56,   100   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  30          |  21          |  28          |  79          |
| Mean (SD)               |  74.8 (8.4)  |  72.2 (6.9)  |  76.9 (8.9)  |  74.9 (8.3)  |
| Median                  |  73.5        |  74.0        |  77.5        |  75.0        |
| Min, Max                |  60,   92    |  56,   82    |  60,   94    |  56,   94    |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  29          |  12          |  17          |  58          |
| Mean (SD)               |  72.9 (9.8)  |  73.1 (8.1)  |  74.5 (10.0) |  73.4 (9.4)  |
| Median                  |  72.0        |  72.5        |  75.0        |  73.5        |
| Min, Max                |  50,   90    |  62,   84    |  50,   90    |  50,   90    |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  31          |  23          |  29          |  83          |
| Mean (SD)               |  73.7 (9.0)  |  74.2 (9.1)  |  74.2 (7.2)  |  74.0 (8.3)  |
| Median                  |  72.0        |  75.0        |  76.0        |  74.0        |
| Min, Max                |  60,   99    |  57,   90    |  60,   86    |  57,   99    |
|                         |              |              |              |              |
| **Systolic BP (mmHg)**  |              |              |              |              |
| **Baseline**            |              |              |              |              |
| n                       |  33          |  41          |  37          | 111          |
| Mean (SD)               | 131.9 (16.5) | 138.4 (18.6) | 136.0 (14.8) | 135.7 (16.8) |
| Median                  | 132.0        | 136.0        | 138.0        | 137.0        |
| Min, Max                |  90,   162   | 110,   188   | 107,   170   |  90,   188   |
|                         |              |              |              |              |
| **Week 8**              |              |              |              |              |
| n                       |  30          |  21          |  28          |  79          |
| Mean (SD)               | 136.0 (18.7) | 131.0 (15.3) | 132.0 (10.8) | 133.3 (15.3) |
| Median                  | 138.0        | 131.0        | 131.0        | 132.0        |
| Min, Max                |  90,   189   | 102,   162   | 110,   158   |  90,   189   |
|                         |              |              |              |              |
| **Week 16**             |              |              |              |              |
| n                       |  29          |  12          |  17          |  58          |
| Mean (SD)               | 130.5 (18.1) | 129.2 (14.0) | 127.3 (11.6) | 129.3 (15.4) |
| Median                  | 130.0        | 130.0        | 125.0        | 129.0        |
| Min, Max                |  90,   178   | 110,   154   | 110,   150   |  90,   178   |
|                         |              |              |              |              |
| **End of Treatment**    |              |              |              |              |
| n                       |  31          |  23          |  29          |  83          |
| Mean (SD)               | 130.2 (13.4) | 127.9 (14.1) | 127.3 (11.1) | 128.5 (12.8) |
| Median                  | 131.0        | 124.0        | 130.0        | 130.0        |
| Min, Max                | 100,   164   | 104,   156   | 100,   146   | 100,   164   |

 

Vital signs by sex

 

`big_n` accepts this wide shape (page column + one column per arm) or a
long `count()`-style table (page, arm, n).

## Empty tables: no data to report

A table whose data has zero rows still renders — the full page chrome
and the column headers stay intact, and an empty-data placeholder takes
the place of the body. This is the correct output for a population that
produced no records (a cohort with no subjects, a serious-AE table with
no events), rather than an error or a blank page. The per-table message
is `tabular(empty_text = ...)`; set a house default for every table with
`preset(empty_text = ...)`. The message renders as a single horizontally
centred row in the table body, where the first data row would sit.

``` r

# Same demographics shell, but the population filter has left no rows.
empty_demo <- cdisc_saf_demo[0, ]

tabular(
  empty_demo,
  titles = c(
    "Table 14.1.1",
    "Demographic and Baseline Characteristics",
    "Safety Population"
  ),
  footnotes = "No subjects met the inclusion criteria for this cohort.",
  empty_text = "No data available to report"
) |>
  row_groups(by = "variable") |>
  define_cols(
    label = c(
      stat_label = "Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50 mg",
      drug_100 = "Drug 100 mg"
    )
  ) |>
  define_cols(placebo:Total, align = "decimal")
```

|          variable           | Statistic | Placebo | Drug 50 mg | Drug 100 mg | Total |
|:---------------------------:|:---------:|:-------:|:----------:|:-----------:|:-----:|
| No data available to report |           |         |            |             |       |

No subjects met the inclusion criteria for this cohort.

 

Table 14.1.1

Demographic and Baseline Characteristics

Safety Population

 

The same applies under
[`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md):
a zero-N crossing is dropped by default, but
`subgroup(..., keep_empty = TRUE)` keeps it and renders its banner above
the empty-data page — so every level in the shell appears even when one
has no data.
