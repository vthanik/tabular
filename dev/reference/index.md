# Package index

## Entry verbs

Wrap a pre-summarised wide data frame into a `tabular_spec`.

- [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
  : Start a tabular display
- [`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
  : Convert a cards ARD to a wide display data.frame

## Figures

Wrap a ggplot, base-R plot, drawing function, or image file into a
`figure_spec`, rendered with the same submission chrome as a table. A
list input emits one figure per page.

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  : Wrap a plot or image in submission chrome

## Spec building

Configure per-column display, row grouping, spanners, sort order, and
subgrouping. Each verb attaches one slot onto the spec and returns the
updated spec for chaining.

- [`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
  : Set how columns look
- [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  : Declare the row-grouping structure of the table
- [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
  : Add spanning headers (spanners) above the column labels
- [`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
  : Sort the display rows
- [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  : Partition the report by a variable

## Styling

One verb for the look of cells, headers, titles, notes, page bands and
table edges. Choose rows, columns and a part, then set properties.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  : Style the cells, headers and text of a table
- [`brdr()`](https://vthanik.github.io/tabular/dev/reference/brdr.md) :
  Border-line specification

## Presets and theming

Page geometry and cosmetic defaults.
[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
overrides per spec in the pipe;
[`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
sets a session default.

- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  : Override the render preset on a spec
- [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  : Set or clear the session default preset

## Inline markup

Mark label and cell text as Markdown or HTML.

- [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  : Mark a string as Markdown for inline formatting
- [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  : Mark a string as HTML for inline formatting

## Footnotes

Add a note and mark the cells, headers, spanners, headings or title it
is about. Markers are assigned in reading order and are the same in
every format and on every page.

- [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
  : Add a footnote and mark what it belongs to

## Pagination

Configure page splits, group-run protection, and horizontal panel layout
for wide tables. Row budget per page is computed by the engine from the
active preset and the spec’s chrome.

- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  : Configure pagination

## Rendering and inspection

Terminal verbs.
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
writes a file;
[`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
resolves the spec without I/O;
[`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
says whether this computer can make PDFs; the print and `as.tags()`
methods drive the live HTML preview.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) :
  Save tables and figures to a file

- [`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
  :

  Resolve a `tabular_spec` into a `tabular_grid`

- [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
  : Check that this computer can make PDFs, and with which fonts

- [`print.tabular_spec`](https://vthanik.github.io/tabular/dev/reference/print.tabular_spec.md)
  :

  Print a `tabular_spec`

- [`as.tags(`*`<tabular_spec>`*`)`](https://vthanik.github.io/tabular/dev/reference/as.tags.tabular_spec.md)
  :

  Convert a `tabular_spec` to an `htmltools` `tagList`

- [`is_tabular_spec()`](https://vthanik.github.io/tabular/dev/reference/is_tabular_spec.md)
  :

  Test whether an object is a table built with
  [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)

## For package authors

Hand over cells that your package has already formatted, with their
styles, merged cells and images, and save them with
[`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md).

- [`new_tabular()`](https://vthanik.github.io/tabular/dev/reference/new_tabular.md)
  : Build a table from finished cells, for package authors

## Classes

The S7 classes behind a table, for people who work on the package.

- [`tabular-package`](https://vthanik.github.io/tabular/dev/reference/tabular-package.md)
  : tabular: Render Tables, Listings, and Figures for Clinical
  Submissions
- [`tabular_classes`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`.col_spec_class`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`header_node`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`sort_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`row_group_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`subgroup_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`style_node`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`style_layer`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`style_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`.repeat_content_values`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`preset_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`tabular_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`figure_spec`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`inline_ast`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  [`tabular_grid`](https://vthanik.github.io/tabular/dev/reference/tabular_classes.md)
  : tabular S7 classes

## Demo datasets

Pre-summarised wide-format tables and their upstream `cards`-format
counterparts. Power every `@examples` block, every vignette, and every
smoke test.

- [`cdisc_eff_estimates`](https://vthanik.github.io/tabular/dev/reference/cdisc_eff_estimates.md)
  : Treatment-effect estimates by model
- [`cdisc_eff_n`](https://vthanik.github.io/tabular/dev/reference/cdisc_eff_n.md)
  : Efficacy-population BigN per arm
- [`cdisc_eff_resp`](https://vthanik.github.io/tabular/dev/reference/cdisc_eff_resp.md)
  : Best Overall Response and Response Rates
- [`cdisc_saf_ae`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_ae.md)
  : Overall adverse-event summary, Safety Population
- [`cdisc_saf_aesocpt`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_aesocpt.md)
  : Adverse events by System Organ Class and Preferred Term
- [`cdisc_saf_aesocpt_ard`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_aesocpt_ard.md)
  : Cards hierarchical ARD for AEs by SOC and PT
- [`cdisc_saf_demo`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_demo.md)
  : Demographics summary, Safety Population
- [`cdisc_saf_demo_ard`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_demo_ard.md)
  : Cards ARD for demographics (flat ARD companion)
- [`cdisc_saf_n`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_n.md)
  : Safety-population BigN per arm
- [`cdisc_saf_subgroup`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_subgroup.md)
  : Vital-signs subgroup summary by Sex, by Visit
- [`cdisc_saf_vital`](https://vthanik.github.io/tabular/dev/reference/cdisc_saf_vital.md)
  : Vital-signs summary
