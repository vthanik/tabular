# Example: cells coloured by value

A reviewer should see the high values and the missed visits at once.
`cells` takes a function that looks at one column at a time and says
which of its cells to style. `cols` names the columns it looks at. The
numbers are twelve subjects of one site in the public CDISC pilot study.

``` r

library(tabular)

sbp <- tibble::tribble(
  ~arm       , ~subject   , ~base , ~wk2 , ~wk4 , ~wk8 , ~wk16 , ~wk24 ,
  "Placebo"  , "716-1024" ,   170 ,  162 ,  130 ,  164 ,   174 ,   144 ,
  "Placebo"  , "716-1044" ,   160 ,  172 ,  150 ,  160 ,   130 ,   174 ,
  "Placebo"  , "716-1177" ,   110 ,  130 ,  120 ,  128 ,   120 ,   122 ,
  "Placebo"  , "716-1308" ,   160 ,  130 ,  140 , NA   , NA    , NA    ,
  "Drug 50"  , "716-1030" ,   150 ,  142 , NA   , NA   , NA    , NA    ,
  "Drug 50"  , "716-1063" ,   170 ,  158 ,  140 ,  162 ,   128 , NA    ,
  "Drug 50"  , "716-1103" ,   138 ,  130 ,  130 ,  130 ,   138 ,   130 ,
  "Drug 50"  , "716-1157" ,   134 ,  140 ,  112 ,  142 ,   142 ,   128 ,
  "Drug 100" , "716-1189" ,   138 ,  120 ,  120 ,  128 ,   126 , NA    ,
  "Drug 100" , "716-1229" ,   142 ,  142 ,  154 , NA   , NA    , NA    ,
  "Drug 100" , "716-1364" ,   156 ,  140 ,  168 ,  113 ,   138 ,   160 ,
  "Drug 100" , "716-1418" ,   134 ,  150 ,  150 ,  154 ,   140 ,   160
)

tbl <- tabular(
  sbp,
  titles = c(
    "Listing 16.2.9",
    "Systolic Blood Pressure (mmHg) by Subject and Visit",
    "Safety Population"
  ),
  footnotes = c(
    "Red: 160 mmHg or higher. Grey: no measurement at the visit.",
    "Measured after lying down for 5 minutes."
  )
) |>
  define_cols(
    label = c(
      subject = "Subject",
      base = "Baseline",
      wk2 = "Week 2",
      wk4 = "Week 4",
      wk8 = "Week 8",
      wk16 = "Week 16",
      wk24 = "Week 24"
    )
  ) |>
  define_cols(base:wk24, align = "center", width = 0.95) |>
  row_groups(by = "arm") |>
  style(cells = \(x) x >= 160, cols = base:wk24, color = "firebrick", bold = TRUE) |>
  style(cells = is.na, cols = base:wk24, background = "#E3E3E3")
tbl
```

| Subject      | Baseline | Week 2 | Week 4 | Week 8 | Week 16 | Week 24 |
|--------------|----------|--------|--------|--------|---------|---------|
| **Placebo**  |          |        |        |        |         |         |
| 716-1024     | 170      | 162    | 130    | 164    | 174     | 144     |
| 716-1044     | 160      | 172    | 150    | 160    | 130     | 174     |
| 716-1177     | 110      | 130    | 120    | 128    | 120     | 122     |
| 716-1308     | 160      | 130    | 140    |        |         |         |
|              |          |        |        |        |         |         |
| **Drug 50**  |          |        |        |        |         |         |
| 716-1030     | 150      | 142    |        |        |         |         |
| 716-1063     | 170      | 158    | 140    | 162    | 128     |         |
| 716-1103     | 138      | 130    | 130    | 130    | 138     | 130     |
| 716-1157     | 134      | 140    | 112    | 142    | 142     | 128     |
|              |          |        |        |        |         |         |
| **Drug 100** |          |        |        |        |         |         |
| 716-1189     | 138      | 120    | 120    | 128    | 126     |         |
| 716-1229     | 142      | 142    | 154    |        |         |         |
| 716-1364     | 156      | 140    | 168    | 113    | 138     | 160     |
| 716-1418     | 134      | 150    | 150    | 154    | 140     | 160     |

Red: 160 mmHg or higher. Grey: no measurement at the visit.

Measured after lying down for 5 minutes.

 

Listing 16.2.9

Systolic Blood Pressure (mmHg) by Subject and Visit

Safety Population

 

A few more functions that are useful in `cells`:

| Mark                             | Write                                    |
|----------------------------------|------------------------------------------|
| empty cells                      | `cells = is.na`                          |
| negative numbers                 | `cells = \(x) x < 0`                     |
| the highest value of each column | `cells = \(x) x == max(x, na.rm = TRUE)` |
| one text                         | `cells = \(x) x == "0 (0.0)"`            |

Two things to know:

- Give `cols` only number columns when you compare numbers. In a text
  column, `x < 0` compares letters.
- To mark a cell by the value of *another* column, use `rows` and
  `cols`, as in
  `style(rows = p_value < 0.05, cols = estimate, bold = TRUE)`.

## On the page

![The printed page of this
example](example-coloured-cells_files/figure-html/page-1.png)

``` r

emit(tbl, "coloured-cells.rtf") # or .pdf, .docx, .html
```
