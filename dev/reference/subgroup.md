# Partition the report by a variable

Attach a `subgroup_spec` to a `tabular_spec`. At render time the engine
partitions `spec@data` by the unique values of `by`, runs the full
resolve pipeline per group, and concatenates the results. **A hard page
break is inserted between groups** — every subgroup value starts on its
own page. A centred banner line appears above the column-header rule on
every page of the group (including continuation pages), matching the
canonical submission page-layout convention.

## Usage

``` r
subgroup(
  .spec,
  by,
  label = NULL,
  big_n = NULL,
  big_n_fmt = NULL,
  keep_empty = FALSE
)
```

## Arguments

- .spec:

  *The `tabular_spec` to partition.* `<tabular_spec>: required`.

- by:

  *Column name(s) to partition by.* `<character>: required`. Must
  reference a column in `spec@data`. Length-0 (or `character(0)`) clears
  the partition. Matches the `by =` arg convention of
  [`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md).

  **Multi-variable.** Pass `c("var1", "var2")` to cross on every
  combination present in the data. Multi-var partitions require an
  explicit `label` template (the single-var auto-default does not
  generalise).

- label:

  *Banner template.* `<character(1) | NULL>: default NULL`. Template
  with `{column_name}` placeholders. `NULL` derives a default from the
  partition variable's `attr(data[[by]], "label")` (falling back to the
  column name).

  **Tip:** reference auxiliary columns to inline the BigN or any
  qualifier that is constant within group — e.g.
  `"Cohort: {cohort} (N = {n})"`.

  **Restriction:** Every `{col}` reference must be a column in
  `spec@data`. Unknown columns raise
  `tabular_error_subgroup_template_unknown_col`.

- big_n:

  *Per-page BigN denominators.* `<data.frame> | NULL: default NULL`. A
  table giving the `(N=x)` denominator each arm's header should show on
  each subgroup page. Each arm is named as it appears in the header —
  either a data column (the N rides that column's leaf label) **or** a
  [`headers()`](https://vthanik.github.io/tabular/dev/reference/headers.md)
  band label (the N rides that spanner band). Ns are non-negative whole
  numbers; provide one per `by` combination present in the data. Accepts
  **either** shape:

  - **Wide** — the `by` column(s) plus one numeric column per arm (cells
    are the Ns).

  - **Long** — the `by` column(s) plus one arm-name column and one
    numeric N column, i.e.
    [`dplyr::count()`](https://dplyr.tidyverse.org/reference/count.html)
    / `summarise()` output used directly with no reshaping.

      # Wide: one column per arm.
      wide <- tibble::tribble(
        ~sex, ~placebo, ~drug_50, ~Total,
        "F",       24L,       9L,    42L,
        "M",       18L,      15L,    47L
      )
      # Long: count()-style, pivoted internally. Equivalent to `wide`.
      long <- tibble::tribble(
        ~sex, ~arm,      ~n,
        "F",  "placebo", 24L,
        "F",  "drug_50",  9L,
        "F",  "Total",   42L,
        "M",  "placebo", 18L,
        "M",  "drug_50", 15L,
        "M",  "Total",   47L
      )
      spec |> subgroup(by = "sex", big_n = long)

  **Requirement:** band keying needs
  [`headers()`](https://vthanik.github.io/tabular/dev/reference/headers.md)
  **before** `subgroup()` in the pipeline; each arm name must resolve to
  exactly one leaf XOR one band. Every missing per-page N is a call-time
  error, never a silently wrong denominator.

  **Note:** the per-arm N renders in every backend. The paged backends
  (RTF, PDF / LaTeX, DOCX) carry it on the column header that repeats on
  every page of the subgroup. HTML and Markdown are continuous (one
  stacked table, one header), so they instead emit a per-arm N row
  directly under each subgroup banner, the `(N=x)` aligned beneath its
  arm column.

- big_n_fmt:

  *Per-page BigN template.* `<character(1)> | NULL: default NULL`.
  `NULL` follows `preset(big_n_fmt = )`, or prints `(N=86)` on its own
  line when that is not set. A text of your own is appended to each
  arm's header label, with `{n}` substituted by that page/column's
  integer N. Only the `{n}` token is allowed; start it with `\n` to put
  the N on its own line under the arm name.

- keep_empty:

  *Retain zero-N crossings.* `<logical(1)>: default FALSE`. When `FALSE`
  (the default), a `by` crossing combination with no data rows is
  dropped. When `TRUE`, it is retained and rendered as an empty-state
  page carrying its banner, so the report shows every combination
  explicitly. Only multi-variable crossings can produce empty
  combinations; a single-variable partition never does.

  **Note:** an empty group has no data row to read constant-within-group
  banner values from, so a `label` template that references a non-`by`
  column (e.g. an auxiliary BigN column) resolves that token to `NA` for
  the empty group; the `by`-column tokens always resolve.

## Value

*The updated `tabular_spec`.* Continue chaining or resolve via
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
/ [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Details

**Label is a template.** When `label` carries `{col}` placeholders, the
engine substitutes each placeholder against the FIRST ROW of the group's
filtered data — so any column whose value is constant within group
(BigN, cohort descriptor, qualifier text) can ride into the banner.
Columns that vary within group also resolve, but always to the first
row's value; pre-compute aggregates upstream.

**Default label** (when `label = NULL`, single var): the engine
generates `"<attr(data[[by]], 'label') %||% by>: {<by>}"`, so
`subgroup(by = "cohort")` renders banners like `"Cohort: A"` and
`"Cohort: B"` without further configuration.

**Replace, not stack.** A second `subgroup()` call REPLACES the prior
partition — subgroup is a single spec, not a stackable list. Passing
`by = character(0)` clears the slot, though typical clinical pipelines
set the partition once up front.

**Display-side only.** `subgroup()` partitions a pre-summarised wide
data frame; it does not aggregate, filter, or weight. The user supplies
one summary row per displayed row per group; tabular's job is solely to
lay them out with the per-group banner and page break.

**Multi-variable crossing.** `by = c("SEX", "AGEGR1")` partitions on
every combination present in the data (first variable varies slowest,
matching [`expand.grid()`](https://rdrr.io/r/base/expand.grid.html)
convention). An explicit `label` template is required for multi-var
partitions since the single-var default `"<var>: {<var>}"` does not
generalise; raise `tabular_error_subgroup_label_required` otherwise.

**Auto-hide of partition + template columns.** Every column named in
`by`, plus every column referenced via a `{col}` placeholder in `label`,
automatically flips to `visible = FALSE` at engine time. Users do not
restate `define_cols(visible = FALSE)` inside
[`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
for these columns — mirroring the
[`define_cols(indent = ...)`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
auto-hide ergonomic.

## See also

**Pipeline siblings:**
[`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md),
[`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md).

**Resolve / render:**
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md),
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

## Examples

``` r
# ---- Example 1: Vital signs split into one page set per sex ----
#
# The simplest partition: a single clinical variable. Each `sex`
# value gets its own page set with a centred `Sex: <value>` banner
# above the column-header rule on every page, separated by hard page
# breaks. With no `label` template the banner uses the variable's
# `label` attribute when present (set here), falling back to the
# column name. Within each page, parameter nests visit nests the
# statistic rows.
vs <- cdisc_saf_subgroup
attr(vs$sex, "label") <- "Sex"

tabular(
  vs,
  titles = c(
    "Table 14.2.1",
    "Vital Signs by Visit",
    "Safety Population"
  ),
  footnotes = "Descriptive statistics by treatment arm."
) |>
  define_cols(
    label = c(
      param = "Parameter",
      visit = "Visit",
      stat_label = "Statistic",
      placebo = "Placebo",
      drug_50 = "Drug 50",
      drug_100 = "Drug 100",
      Total = "Total"
    )
  ) |>
  define_cols(c(sex_n, paramcd), visible = FALSE) |>
  define_cols(placebo:Total, align = "decimal") |>
  row_groups(by = c("param", "visit")) |>
  subgroup(by = "sex")

#tabular-473c1d7234 { font-family: "Courier New", Courier, "Nimbus Mono PS", "Liberation Mono", monospace; color: #212529; margin: 1.5rem; font-size: 10pt; line-height: 1.3; }
#tabular-473c1d7234 .tabular-content { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-473c1d7234 p { line-height: inherit; }
#tabular-473c1d7234 .tabular-title { font-size: 10pt; font-weight: 600; text-align: center; margin: 0; }
#tabular-473c1d7234 .tabular-caption { margin: 0; padding: 0; color: inherit; }
#tabular-473c1d7234 .tabular-pad { margin: 0; line-height: 1; }
#tabular-473c1d7234 .tabular-table-wrap { overflow-x: auto; margin: .2rem 0; }
#tabular-473c1d7234 .tabular-table { border-collapse: collapse; font-size: 10pt; margin: 0 auto; }
#tabular-473c1d7234 .tabular-table { --bs-table-bg: transparent; --bs-table-accent-bg: transparent; --bs-table-border-color: transparent; width: auto; }
#tabular-473c1d7234 .tabular-table > :not(caption) > * > * { border-bottom-width: 0; box-shadow: none; }
#tabular-473c1d7234 .tabular-table th, #tabular-473c1d7234 .tabular-table td { padding: 0 .6rem; }
#tabular-473c1d7234 .tabular-table td { text-align: left; vertical-align: top; }
#tabular-473c1d7234 .tabular-table thead th { font-weight: 600; text-align: left; vertical-align: bottom; }
#tabular-473c1d7234 .tabular-table thead tr:first-child th { border-top: 0.5pt solid #212529; }
#tabular-473c1d7234 .tabular-table thead tr.tabular-panel-row th { border-top: none; padding: 0 0 .3rem; }
#tabular-473c1d7234 .tabular-table thead tr.tabular-panel-row + tr th { border-top: 0.5pt solid #212529; }
#tabular-473c1d7234 .tabular-table thead tr:last-child th { border-bottom: 0.5pt solid #212529; }
#tabular-473c1d7234 .tabular-table thead .tabular-band { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-473c1d7234 .tabular-table thead .tabular-band.tabular-band-flush-left { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0.5em), transparent calc(100% - 0.5em)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-473c1d7234 .tabular-table thead .tabular-band.tabular-band-flush-right { background-image: linear-gradient(to right, transparent 0.5em, #adb5bd 0.5em, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-473c1d7234 .tabular-table thead .tabular-band.tabular-band-flush-both { background-image: linear-gradient(to right, transparent 0px, #adb5bd 0px, #adb5bd calc(100% - 0px), transparent calc(100% - 0px)); background-repeat: no-repeat; background-position: left bottom; background-size: 100% 0.5pt; }
#tabular-473c1d7234 .tabular-table tbody tr:last-child td { border-bottom: 0.5pt solid #212529; }
#tabular-473c1d7234 .tabular-table tbody tr td { border-top: none; }
#tabular-473c1d7234 .tabular-table thead th.tabular-band { text-align: center; }
#tabular-473c1d7234 .tabular-panel-note span { display: block; margin: 0 .3rem; border-radius: 3px; background: #eceff1; color: #495057; font: 400 .8em/1.6 system-ui, sans-serif; text-align: center; }
#tabular-473c1d7234 .tabular-subgroup td { text-align: center; vertical-align: middle; padding: .15rem .6rem; }
#tabular-473c1d7234 .tabular-subgroup-label { font-weight: 600; }
#tabular-473c1d7234 .tabular-subgroup-bign td { text-align: center; border-bottom: 1px solid #adb5bd; }
#tabular-473c1d7234 .tabular-subgroup-closed td { border-bottom: 1px solid #adb5bd; }
#tabular-473c1d7234 .tabular-group-header td { font-weight: 600; text-align: left; }
#tabular-473c1d7234 .tabular-blank-row td { padding: 0; border: none; }
#tabular-473c1d7234 .tabular-value { white-space: nowrap; }
#tabular-473c1d7234 .text-left { text-align: left; }
#tabular-473c1d7234 .text-center { text-align: center; }
#tabular-473c1d7234 .text-right { text-align: right; }
#tabular-473c1d7234 .tabular-table thead th.text-left { text-align: left; }
#tabular-473c1d7234 .tabular-table thead th.text-center { text-align: center; }
#tabular-473c1d7234 .tabular-table thead th.text-right { text-align: right; }
#tabular-473c1d7234 .tabular-table td.text-left { text-align: left; }
#tabular-473c1d7234 .tabular-table td.text-center { text-align: center; }
#tabular-473c1d7234 .tabular-table td.text-right { text-align: right; }
#tabular-473c1d7234 .valign-top, #tabular-473c1d7234 .tabular-table td.valign-top, #tabular-473c1d7234 .tabular-table thead th.valign-top { vertical-align: top; }
#tabular-473c1d7234 .valign-middle, #tabular-473c1d7234 .tabular-table td.valign-middle, #tabular-473c1d7234 .tabular-table thead th.valign-middle { vertical-align: middle; }
#tabular-473c1d7234 .valign-bottom, #tabular-473c1d7234 .tabular-table td.valign-bottom, #tabular-473c1d7234 .tabular-table thead th.valign-bottom { vertical-align: bottom; }
#tabular-473c1d7234 .tabular-footnote { font-size: 10pt; color: #495057; margin: 0; }
#tabular-473c1d7234 .tabular-empty { font-style: italic; color: #6c757d; }
#tabular-473c1d7234 .tabular-page-break-row { display: none; }
#tabular-473c1d7234 { --tabular-border-color: #212529; --tabular-border-color-muted: #adb5bd; --tabular-chrome-color: #495057; }
#tabular-473c1d7234 .tabular-chrome-wrap { width: fit-content; max-width: 100%; margin: 0 auto; }
#tabular-473c1d7234 .tabular-page-header, #tabular-473c1d7234 .tabular-page-footer { display: flex; justify-content: space-between; align-items: center; width: 100%; padding: .5rem 0; font-size: 9pt; color: var(--tabular-chrome-color); }
#tabular-473c1d7234 .tabular-page-header { margin-bottom: 1rem; }
#tabular-473c1d7234 .tabular-page-footer { margin-top: 1rem; }
#tabular-473c1d7234 .tabular-page-header-left, #tabular-473c1d7234 .tabular-page-footer-left { flex: 1; text-align: left; }
#tabular-473c1d7234 .tabular-page-header-center, #tabular-473c1d7234 .tabular-page-footer-center { flex: 1; text-align: center; }
#tabular-473c1d7234 .tabular-page-header-right, #tabular-473c1d7234 .tabular-page-footer-right { flex: 1; text-align: right; }
@media print { #tabular-473c1d7234 .tabular-table-wrap { overflow-x: visible; margin: 0; } #tabular-473c1d7234 .tabular-table tr { page-break-inside: avoid; } #tabular-473c1d7234 .tabular-page-header, #tabular-473c1d7234 .tabular-page-footer { display: none; } #tabular-473c1d7234 .tabular-page-break-row { display: table-row; page-break-before: always; break-before: page; } #tabular-473c1d7234 .tabular-page-break-row td { border: none; padding: 0; height: 0; line-height: 0; font-size: 0; } #tabular-473c1d7234 .tabular-table + .tabular-table { page-break-before: always; break-before: page; } }

 
Table 14.2.1
Vital Signs by Visit
Safety Population
 



Statistic
```
