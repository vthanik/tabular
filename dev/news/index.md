# Changelog

## tabular 0.4.0

### Breaking changes

- The article “Moving to the new functions” lists the old calls with
  their replacements.

- Titles, footnotes and labels are used as typed. `"N={n['placebo']}"`
  no longer looks up `n`: use `define_cols(big_n = n)` for header counts
  and [`paste0()`](https://rdrr.io/r/base/paste.html) elsewhere. A
  single brace is now an error, inside
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  and
  [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  too, so an old label cannot be printed by mistake; double it to print
  one. [name](https://github.com/christopherkenny/name) still works in
  `subgroup(label = )`, in `figure(meta = )` and in page bands, where an
  unknown name is an error.

- The text column of adverse event tables is now `term`, not `label`, in
  `cdisc_saf_aesocpt` and in what
  [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  returns for a hierarchical ARD.
  `define_cols(label = c(term = "SOC / PT"))` replaces
  `label = c(label = "SOC / PT")`.

- [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  and
  [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  are the new names of `md()` and `html()`, which other table packages
  also export: with one of those loaded last, a title printed its `**`
  marks. One title, note or label marked by such a package now prints
  correctly too, but inside [`c()`](https://rdrr.io/r/base/c.html) use
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md).

- [`check_setup()`](https://vthanik.github.io/tabular/dev/reference/check_setup.md)
  replaces `check_fonts()`, `check_latex()` and `check_typst()`: one
  report on the PDF engines and fonts of this computer, or on the fonts
  of one table with `check_setup(spec)`.

- [`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
  has a new form: choose the columns, then name the properties, as in
  `define_cols(placebo:Total, align = "decimal")` or
  `define_cols(label = c(placebo = "Placebo", Total = "Total"))`. A
  later call changes only the properties it names. `col_spec()`,
  `cols_apply()`, `.hide`, `.default` and the `{.name}` label token are
  gone, and vertical alignment is set with `style(valign = )`.

- [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
  marks what `rows`, `cols` and `part` choose, instead of a `cells_*()`
  location: `cols` alone marks the column header, `rows` alone the first
  visible column, and text alone is a plain line under the table. Notes
  with the same text share one marker, so `id` is gone, and one `symbol`
  for two notes is an error.

- `figure(halign = )` is now `figure(align = )`.

- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  and
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  name the parts of a table as
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  does: `titles` and `footnotes` become `title` and `footnote` inside
  `fonts`, `colors` and `padding`, and the `alignment` keys end in
  `_align` instead of `_halign`. `group`, `pagehead` and `pagefoot` are
  new. Keys that never had an effect, such as padding for titles, are
  now errors.

- `preset(.template =, .style =)`, `preset_minimal()`,
  `style_template()` and `get_preset()` are gone:
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  and
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  set the same looks, and
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  returns the previous preset.

- `is_*()` functions are gone, except
  [`is_tabular_spec()`](https://vthanik.github.io/tabular/dev/reference/is_tabular_spec.md).

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  is the new name of `pivot_across()`. It says what goes in, an ARD from
  cards, and no longer reads like `dplyr::across()`
  ([\#93](https://github.com/vthanik/tabular/issues/93)).

- [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  is the new name of `group_rows()`, which dplyr also has: loading dplyr
  after tabular hid ours.

- [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
  is the new name of `headers()`, for the labels over several columns.
  `headers()` suggested the column labels or the title, and httr has a
  function of that name
  ([\#71](https://github.com/vthanik/tabular/issues/71)).

- [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  no longer changes tables that are already built:
  [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
  and
  [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  copy the session preset when they are called.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  chooses `rows`, `cols` and `part`, then sets named properties, as in
  `style(rows = row_type == "soc", bold = TRUE)` or
  `style(part = "header", color = "navy")`. The nine `cells_*()` helpers
  are gone. `halign` is now `align`, the `padding_*` arguments are now
  `padding = c(left = 4)`, border widths and colours go through
  [`brdr()`](https://vthanik.github.io/tabular/dev/reference/brdr.md),
  `pretext` and `posttext` are gone, and an unknown property or column
  is an error at the call.

- `style(rows = )` numbers and conditions refer to the data passed to
  [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md):
  after
  [`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
  a number follows its row, and under
  [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  it styles one row, not one row of each subgroup. In `part = "header"`,
  `rows = 1` is the column labels; the labels above them have the part
  `"spanner"` ([\#71](https://github.com/vthanik/tabular/issues/71)).

- Decimal alignment (`define_cols(align = "decimal")`) no longer
  shortens `0 (0.0)` to `0`: it adds and removes spaces only.

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  no longer shortens an empty count such as `0 (0.0%)` to `0` unless you
  pass `shorten_zero = TRUE`. A custom `fmt$n` used to switch this off
  and no longer has a say.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  a `.pdf` file now uses Typst first and LaTeX when no usable Typst is
  found, and prints a message that names the engine. Pass
  `format = "latex"` to keep the old choice.

### Improvements

- A table or figure as the last line of a Jupyter cell with the R kernel
  now shows as HTML, on white paper so that a dark notebook does not
  hide it ([\#94](https://github.com/vthanik/tabular/issues/94)).

- A table as the last line of a Quarto or R Markdown chunk is now the
  real table in Word and Typst documents, with its fonts, colours,
  borders and indents, instead of a plain Markdown one. A table that is
  too wide for the page gets smaller text, down to 8 pt, and then wraps.
  Figures and tables with pictures in cells still use Markdown there
  ([\#95](https://github.com/vthanik/tabular/issues/95)).

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  gains `cells`, a function that marks cells by their own value in
  several columns at once, as in
  `style(cells = is.na, cols = week_2:week_24, background = "grey90")`
  ([\#90](https://github.com/vthanik/tabular/issues/90)).

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  takes several parts in one call, as in
  `style(part = c("title", "footnote"), color = "navy")`
  ([\#74](https://github.com/vthanik/tabular/issues/74)).

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md),
  [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
  and the lists of
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  take the part `spanner`. In the first two, `rows` is the label of a
  spanner or its level, where 1 is just above the column labels, and
  `cols` tells two spanners with the same label apart
  ([\#71](https://github.com/vthanik/tabular/issues/71)).

- The website has an Examples menu with 37 kinds of tables, listings and
  figures from a study report. Each page has the code and a picture of
  the printed page, and they replace the Recipes article
  ([\#62](https://github.com/vthanik/tabular/issues/62)).

- `define_cols(align = "decimal")` now aligns columns that write
  decimals with a comma, such as `1,5`.

- `define_cols(align = "decimal")` now treats a true minus sign (U+2212)
  as part of its number, as it does a hyphen.

- `define_cols(align = "decimal")` now aligns every line of a cell that
  has several, instead of reading the cell as one long value.

- [`define_cols()`](https://vthanik.github.io/tabular/dev/reference/define_cols.md)
  gains `big_n`, which adds a line such as `N=86` to the header of each
  column.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  saves small tables faster: an RTF file with three rows takes 13 ms
  instead of 18 ms on a Mac mini M4.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  takes a list, to save several tables and figures in one file. Each
  item keeps its own paper, orientation, fonts and running header, and
  `{page}` and `{npages}` count through the whole file.

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  plots stay vector graphics in PDFs made with Typst 0.14 or later, and
  their fonts are now embedded in PDFs from both engines.

- [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
  can now mark spanners, group headings and subgroup banners.

- [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
  spanners now widen the columns under them when their longest word does
  not fit, and are centred at the bottom of their row in LaTeX and
  LaTeX-built PDF tables, as in the other formats.

- [`new_tabular()`](https://vthanik.github.io/tabular/dev/reference/new_tabular.md)
  makes a table from cells that another package has already formatted:
  text in pieces with their own look, merged cells, images, and a style
  for every cell, title and note. It is meant for package authors.

- Colours can be written as any CSS name, a 3-, 4-, 6- or 8-digit hex
  code, or [`rgb()`](https://rdrr.io/r/grDevices/rgb.html), and an
  unknown colour is now an error where it is written.

- `pivot_ard(aux = )` also works for a hierarchical ARD, so the rate
  differences of `cards::diff_ard_hierarchical()`, new in cards 0.9.0,
  fit next to an adverse event table
  ([\#80](https://github.com/vthanik/tabular/issues/80)).

- `pivot_ard(half_up = TRUE)` rounds halves away from zero, as the SAS
  `ROUND()` function does: 0.15 prints as `0.2`. Without it,
  [`sprintf()`](https://rdrr.io/r/base/sprintf.html) rounds the stored
  number and prints `0.1`
  ([\#82](https://github.com/vthanik/tabular/issues/82)).

- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  and
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  gain `big_n_fmt`, how the number of subjects prints in a header, such
  as `"(N={n})"`. `define_cols(big_n = )` and `subgroup(big_n = )` both
  follow it.

- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  gains `decimal_mark`, `"."` or `","`, for columns that do not show
  which mark separates decimals, such as `1,234`.

- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  now changes only the knobs it names, so one per-table knob no longer
  drops the rest of the session preset.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  borders on single body and header cells are now drawn in LaTeX and
  LaTeX-built PDF tables.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  backgrounds in LaTeX and LaTeX-built PDF tables now fill the whole
  cell, blank rows included, not only the space behind the text.

- [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  and
  [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  now understand underline (`<u>`, `<ins>`), strikethrough (`~~text~~`,
  `<s>`, `<del>`), highlight (`<mark>`), and the colour, background,
  weight, slant, size, and family of `<span style="">`, in every output
  format that can show them.

- `paginate(orphan_floor = Inf)` breaks pages only before or after a
  group of `keep_together`, never inside one, unless the group is longer
  than a page. The help page now says what `orphan_floor` and
  `widow_floor` do
  ([\#103](https://github.com/vthanik/tabular/issues/103)).

- `paginate(continuation =)` now marks every continued page in PDFs made
  with Typst, as LaTeX does.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  gains `strike` and `highlight`, a fill behind the text only.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  gains `align = "justify"`, `align = "decimal"`, `line_height`,
  `row_height`, and `wrap` for body cells, and `rotate` for body cells
  and column labels.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  can now style one line of the titles or footnotes, as in
  `style(rows = 2, part = "title", bold = FALSE)`.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  layers now resolve about 14 times faster on a 1,200-row table with
  five whole-body layers.

- The package now requires S7 1.0.1 or later, and installs without the
  property-default warnings that S7 will turn into errors
  ([\#48](https://github.com/vthanik/tabular/issues/48)).

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  now rasterises recorded base plots and zero-argument drawing functions
  through the `ragg` device when that package is installed, resolving
  system font families and antialiasing text better than the base
  graphics device, and falls back to
  [`grDevices::png()`](https://rdrr.io/r/grDevices/png.html) otherwise;
  ggplot inputs already preferred ragg through
  [`ggplot2::ggsave()`](https://ggplot2.tidyverse.org/reference/ggsave.html),
  and file inputs are still embedded byte-for-byte.

### Bug fixes

- `paginate(keep_together = )` no longer loses rows in PDF files. Rows
  that were kept together but did not fit on one page, such as three
  records with long text, ran over the lower edge of the paper
  ([\#103](https://github.com/vthanik/tabular/issues/103)).

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  puts a picture that is as wide as the page exactly between the page
  margins in Word and RTF. The table cell around it kept side margins,
  so the picture did not fit
  ([\#105](https://github.com/vthanik/tabular/issues/105)).

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  writes Word and RTF cells in which Word no longer cuts the bottom of
  letters such as `g` when there is space below the text. Rows stay as
  high as they were
  ([\#101](https://github.com/vthanik/tabular/issues/101)).

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  keeps the colour of a border on the title, page header or page footer
  in RTF, and Word keeps the look of a page number and of the text after
  it ([\#96](https://github.com/vthanik/tabular/issues/96)).

- A column gets up to 1 pt more than its longest text when the page has
  room. Word broke such a text onto a second line. Signs such as `≥` and
  Greek letters now count with their full width in Courier
  ([\#87](https://github.com/vthanik/tabular/issues/87)).

- A line break in
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md),
  made by two spaces at the end of a line, a backslash or `<br>`, starts
  one new line. It printed an empty line as well
  ([\#91](https://github.com/vthanik/tabular/issues/91)).

- A control character in the data, such as one from an old database, is
  removed with a warning that names the column. It made a Word file that
  did not open. A vertical tab prints as a line break. The title of a
  Word file no longer holds one when it is made with
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  ([\#88](https://github.com/vthanik/tabular/issues/88)).

- A space between raised or lowered text and a styled word is kept, as
  in `text_md("x^2^ **b**")`. It was lost in every format
  ([\#92](https://github.com/vthanik/tabular/issues/92)).

- A whole number such as `100000` prints in full, also when a `format`
  function returns it. It printed as `1e+05`
  ([\#89](https://github.com/vthanik/tabular/issues/89)).

- PDF files can be saved when bold, italic, raised or linked text is
  followed at once by a bracket or a dot, as in `text_md("*n*(%)")`.
  Typst stopped with an error
  ([\#85](https://github.com/vthanik/tabular/issues/85)).

- PDF files made with Typst no longer print a `~` beside a line break in
  a cell when the text ends in that break, when the next line starts
  with a space, or with `style(wrap = FALSE)`. In every format, a space
  at the start of a later line of a cell is now kept once
  ([\#86](https://github.com/vthanik/tabular/issues/86)).

- PDF files no longer warn about a missing font that stands behind one
  that was found ([\#84](https://github.com/vthanik/tabular/issues/84)).

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  prints a value close to a half with the same digits on every system.
  On Windows, 0.0125 with three decimals printed as `0.012`, not `0.013`
  ([\#84](https://github.com/vthanik/tabular/issues/84)).

- Dashes, curly quotes and wide spaces such as the em space count with
  their own width when a column is sized. Such a column was too narrow,
  and in a PDF its longest label could lose its indent
  ([\#79](https://github.com/vthanik/tabular/issues/79)).

- Chinese, Japanese and Korean characters count with their full width
  when a column is sized, and other letters without a width table, such
  as Cyrillic ones, count as wide as a digit. Both were measured too
  narrow ([\#83](https://github.com/vthanik/tabular/issues/83)).

- PDF files break a word that is wider than its column, in the cells and
  in the column labels. It used to print over the next column
  ([\#83](https://github.com/vthanik/tabular/issues/83)).

- A picture under the text of a cell no longer makes the column as wide
  as both together, and a small picture beside text stands on the line
  of that text in a PDF made with Typst
  ([\#83](https://github.com/vthanik/tabular/issues/83)).

- `define_cols(align = "decimal")` keeps a plus sign and a last decimal
  mark with their number. `+1.5` and `21.` were printed with a gap
  inside ([\#82](https://github.com/vthanik/tabular/issues/82)).

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  warns when titles and notes leave almost no room for the rows of the
  table, and when a row is taller than the page in a PDF made with
  LaTeX, which cuts off its end. To HTML and Markdown, which have no
  pages, it now saves a table with any number of notes
  ([\#83](https://github.com/vthanik/tabular/issues/83)).

- `brdr(style = "double")` on the cells of a table ends at the edge of
  the table in PDFs made with Typst. The two lines ran on past it
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- `paginate(panels = )` marks the panels in HTML with a small grey tag
  above the table, and in Markdown in italics. “Panel 1” looked like a
  heading of the table
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- `paginate(panels = )` repeats the first column of a table made with
  [`new_tabular()`](https://vthanik.github.io/tabular/dev/reference/new_tabular.md)
  on every page. The other pages had no row names
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  fits the results of the current cards and cardx functions. The default
  formats failed for `cards::ard_summary()`; now the `statistic` key
  `continuous` also covers `summary`, and `categorical` also covers
  `tabulate`, `tabulate_value` and `categorical_max`. The row of
  `cards::ard_tabulate_rows()` is no longer dropped
  ([\#80](https://github.com/vthanik/tabular/issues/80)).

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  fills the Total column for preferred terms. It was blank on those rows
  for an ARD from `cards::ard_stack_hierarchical(overall = TRUE)`
  ([\#80](https://github.com/vthanik/tabular/issues/80)).

- [`pivot_ard()`](https://vthanik.github.io/tabular/dev/reference/pivot_ard.md)
  prints `0.0`, not `-0.0`, for a small negative number that rounds to
  zero ([\#82](https://github.com/vthanik/tabular/issues/82)).

- [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
  keeps two neighbouring spanners with the same label apart, such as
  “Active” below “Study 1” and below “Study 2”. They were printed as one
  spanner across all their columns
  ([\#70](https://github.com/vthanik/tabular/issues/70)).

- HTML output and the preview put the heading of a column without an
  `align` on the left, as RTF, DOCX and PDF do. It was centred
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- A border that a row sets for itself with `style(border_top = )` is no
  longer hidden by the line between rows, such as that of
  `preset(rules = "grid")`, in PDFs made with Typst
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- The column header has 3 points of room above and below its labels in
  every format, and page breaks allow for it.
  `preset(padding = list(header = c(top = 0, bottom = 0)))` takes it
  away ([\#64](https://github.com/vthanik/tabular/issues/64)).

- Table rows are single-spaced in every format. PDF rows were a quarter
  higher than RTF and DOCX rows and than the page breaks allowed for,
  and HTML added space around rows, group headings and title lines.
  `preset(padding = list(body = c(top = 2, bottom = 2)))` gives the
  earlier PDF spacing
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- HTML output and the preview keep a decimal-aligned value such as
  `45 (52.3)` on one line
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- Tables shown in a Quarto document keep their own column widths. Quarto
  made all columns equally wide and added stripes
  ([\#64](https://github.com/vthanik/tabular/issues/64)).

- `cdisc_saf_vital` and `cdisc_saf_subgroup` count subjects. They held
  three or four readings of each subject per visit, so `n` was up to
  four times too large and the means mixed lying and standing values
  ([\#61](https://github.com/vthanik/tabular/issues/61)).

- A font name with a character such as `{`, `\` or `"` is now an error
  in
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md),
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  and
  [`new_tabular()`](https://vthanik.github.io/tabular/dev/reference/new_tabular.md).
  Before, it could add LaTeX commands to a `.tex` file.

- PDF files draw the lines at the left and right of the titles and notes
  of a table made with
  [`new_tabular()`](https://vthanik.github.io/tabular/dev/reference/new_tabular.md),
  as RTF and DOCX do. A box around the whole table was open there, and
  with Typst a filled title hid half of the line above it
  ([\#81](https://github.com/vthanik/tabular/issues/81)).

- RTF titles, headers and page bands with a style of their own no longer
  start with an extra space.

- A table whose columns are all hidden is now a clear error. Without
  rows it prints the title, the “no data” message and the footnotes in
  every format: RTF lost the title and the message, DOCX lost the title,
  and Typst did not compile.

- Decimal alignment keeps a comma at its number: `52, 89` below
  `69.2, 81.8` no longer prints as `52 , 89`
  ([\#60](https://github.com/vthanik/tabular/issues/60)).

- Decimal alignment keeps a single number and its brackets together:
  `(1.878)` below `37.285` no longer prints as `( 1.878)`, and the
  decimal marks stand in line.

- DOCX files no longer underline a link whose style says
  `underline = FALSE` or `text-decoration: none`.

- DOCX files now keep every link working. A link in a repeating footnote
  pointed to an address that Word could not find, and links in page
  headers, page footers, subgroup lines and figure titles were printed
  as plain text.

- Markdown files now print the lines of a page header in the order of
  the other formats, with the first line of `pagehead` nearest the table
  ([\#99](https://github.com/vthanik/tabular/issues/99)).

- Markdown files now print a footnote that starts with `#`, `>`, `-`,
  `+` or `1.` as typed. It used to become a heading, a quote or a list,
  and a backslash at the end of a text no longer breaks the bold mark or
  line break after it. Text in the data such as `x^2^` or `~5~` is not
  raised or struck through
  ([\#98](https://github.com/vthanik/tabular/issues/98)).

- Markdown files now have headings over several columns, and the names
  of panels, in the table, above the label of each column. They used to
  stand on a row of their own, which GitHub and other viewers print as
  raw text with bars
  ([\#97](https://github.com/vthanik/tabular/issues/97)).

- Markdown files now print table text as it is: `*`, `_`, a backtick or
  an HTML tag in a value no longer changes how it looks.

- PDF tables made with LaTeX or Typst now print typed text as it is:
  straight quotes stay straight, `--`, `<<`, `>>` and `...` are not
  joined into other characters, a leading `1.` is not turned into a
  list, and Typst no longer drops a semicolon after formatted text.

- PDF tables made with LaTeX now keep a cell value that has more than
  one line inside its cell, centre and right-align indented cells, print
  footnotes at 0.9 of the table’s font size, and leave no extra space
  after a full stop.

- PDF tables made with LaTeX no longer wrap a short indented group
  heading, let a long spanner widen its columns, or make narrow columns
  wider than the other formats do.

- PDF tables made with LaTeX no longer add 6 points between the titles,
  the table, and the footnotes, and draw a `"dashdot"` rule with dots
  instead of solid.

- PDF tables made with Typst no longer break a word at its hyphen or
  slash when the word fits its line, keep the padding between a spanner
  and its rule, and let a long page footer use the free middle of its
  line.

- PDF tables made with LaTeX now keep a space typed at the end of a
  right-aligned value, and give a column label of several lines its full
  height.

- PDF tables made with LaTeX now make a row as tall as its `font_size`
  needs, and `valign = "top"` and `"bottom"` now hold beside a cell or
  label of several lines.

- PDF tables no longer lose the blank line between two groups where a
  long table passes the estimated page length.

- PDF tables made with Typst no longer repeat the blank line between
  groups under the last row when that row is a group of its own.

- PDF tables made with Typst now move a row of several lines to the next
  page whole, as the other formats do, instead of splitting it. A row
  taller than a page still splits.

- PDF tables made with Typst now draw a top border set on the first body
  row, and rules around a
  [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  line as wide as the table.

- PDF tables made with Typst now give a data row without any text the
  height of a line, as the other formats do.

- PDF tables made with Typst now start the page footer clear of the last
  table row, put no empty line between titles that are aligned
  differently, and print the `paginate(continuation =)` text of a new
  panel under the titles instead of above them.

- `paginate(panels = )` now measures the columns of each page on their
  own. A wide table that was split so that each page fits still warned
  that it was too wide, and `width_mode = "window"` made the columns
  share one page width across all panels.

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  images now leave room for the blank lines, larger text and borders
  that
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  adds around them, so the footnotes no longer move to a second page.

- [`spanners()`](https://vthanik.github.io/tabular/dev/reference/spanners.md)
  labels with a line break now break there in HTML, LaTeX, Typst and PDF
  output, as they did in RTF and DOCX.

- `style(valign = )` now works in HTML files, where the general rules of
  the table used to win.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  underlines no longer run on under the padding of a number aligned with
  `define_cols(align = "decimal")`.

- [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  prints `^` and `~` as typed when a backslash stands before them.
  `"x\\^2^"` used to print a piece of an HTML tag
  ([\#100](https://github.com/vthanik/tabular/issues/100)).

- [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  and
  [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  links other than `http(s)://`, `mailto:`, and `#` keep their text but
  are no longer written to the file, with a warning.

- [`text_md()`](https://vthanik.github.io/tabular/dev/reference/text_md.md)
  and
  [`text_html()`](https://vthanik.github.io/tabular/dev/reference/text_html.md)
  text in body cells now prints formatted instead of as raw tags in
  every output format, and column widths and decimal alignment no longer
  count the tags.

- Named colours such as `"red"` no longer print black in RTF and DOCX or
  produce invalid LaTeX.

- `preset(font_family =)`: a general family at the end of a list of
  fonts, as in `c("Inter", "sans")`, now stands for fonts that exist.
  PDF files made with Typst looked for a font called “sans” and could
  fall back to one with serifs
  ([\#63](https://github.com/vthanik/tabular/issues/63)).

- `preset(rules =)` colours now reach every rule in RTF, and `spanrule`
  now controls the line under a spanner there; RTF drew that line with
  the `midrule` setting.

- [`row_groups()`](https://vthanik.github.io/tabular/dev/reference/row_groups.md)
  no longer drops the label of a row that is alone in its group: the
  group now prints its heading with the row under it. The two still
  share one line when the labels are the same or the row has none.

- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  now keeps a group heading on the page of its first row in Word;
  before, the heading could be left alone at the bottom of a page.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  and
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  padding for the whole body now also moves the column labels, spanners,
  group headings and the subgroup line in RTF, DOCX and HTML, so labels
  stay above their columns, as they did in PDF. A subgroup line with its
  own padding now stands at the same place in PDF as in DOCX
  ([\#104](https://github.com/vthanik/tabular/issues/104)).

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  and
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  cell padding in RTF now lands on the side it names; Word showed left
  padding as top padding and top padding as left.

- `style(font_family = )` now reaches LaTeX files, which printed every
  such cell in the default font, and generic names such as `"mono"` now
  give a real font in DOCX and HTML. It takes one name.

- `style(font_family = )` and `style(font_size = )` now count when
  column widths and decimal padding are measured, so larger text no
  longer runs out of its column.

- `brdr(style = "double")` now draws two lines in PDF tables, and its
  `width` is that of each line in every format, as in Word; both PDF
  engines drew one solid line, and HTML drew a thin one as solid.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  borders on single cells now win over the rules of the table;
  `preset(rules = "none")` or `"grid"` used to erase them, and the last
  row always kept the table’s own bottom rule.

- `preset(rules = "grid")` lines between columns now run through the
  header and the blank rows in every format; Word, HTML and Typst left
  gaps there.

- Word files now list the properties of a cell in the order the file
  format asks for; strict readers could reject the old order.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  padding on a header cell now widens its column when the label would no
  longer fit.

- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  text properties now work on every part of a table in every format that
  can show them. Among the ones that did nothing: `strike` outside the
  body in RTF, `highlight` on titles and footnotes in HTML, `background`
  on them in Typst, `align` on group headings outside DOCX, and `bold`,
  `italic`, and `strike` on body cells in Markdown.

- `style(cols = , part = "header")` now styles only the header cells it
  names, not the whole header. A spanner changes only when all of its
  columns are chosen.

- `style(rows = , cols = )` no longer spreads one cell’s padding, or a
  text colour shared by a few cells, over the whole table.

- `set_preset(old)` now restores a session that had no preset, instead
  of leaving the temporary one active.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  Typst (`.typ`, and `.pdf` via the Typst engine) now lowers the
  decimal-alignment padding of `align = "decimal"` cells to per-cell
  inset geometry plus the `~` non-breaking-space shorthand instead of
  literal U+00A0 characters, which typst 0.11–0.12 (the supported
  minimum, bundled with Quarto 1.6) trims at cell edges and every typst
  version can collapse in markup, mis-centring every decimal row
  ([\#47](https://github.com/vthanik/tabular/issues/47)).

- `style(part = "footnote")` borders now appear above and below the
  notes in every format and under figures, and a `"double"` one is no
  longer invisible in PDFs made with LaTeX.

- `style(part = "header", valign = )` now moves spanners in RTF, DOCX
  and HTML, which sit at the bottom of their row by default.

## tabular 0.3.2

CRAN release: 2026-07-23

### Minor improvements and bug fixes

- A `check_latex()` unit test that verifies TinyTeX resolution off the
  `PATH` now carries `skip_on_cran()`, so it no longer errors on CRAN
  machines that expose a TinyTeX root without a functional TeX at it
  (the CRAN macOS arm64 check). Package code is unchanged.

## tabular 0.3.1

CRAN release: 2026-07-20

### Improvements

- [`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
  and
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  are 11-24% faster on long tables across every backend: cell
  inline-markup ASTs are parsed once per distinct string, style layers
  extract their overrides once per layer instead of per cell, subgroup
  splitting / decimal alignment / pagination keys are single-pass,
  XML/HTML escaping is vectorised, and body rows are assembled without
  quadratic append.

### New features

- `preset(font_family = )` generic chains (`"mono"` / `"serif"` /
  `"sans"`) gained the URW/Nimbus Core-35 clone (Nimbus Mono PS / Nimbus
  Roman / Nimbus Sans) between the PostScript name and the Liberation
  face, so the default still renders as Courier / Times / Helvetica on
  Linux images that ship only the ghostscript fonts (and whose Type 1
  Courier the Typst compiler cannot read); all links are
  metric-compatible, so layout is unchanged wherever the chain resolves.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  `.tex`, `.typ`, and PDF now re-expresses plain group-separator blank
  rows as discardable space (a white tabularray hline band on LaTeX, a
  `row-gutter` entry on Typst), so a page never ends on a stray blank
  line above the repeated closing rule when the native page break lands
  at a group boundary, matching how Word renders the RTF/DOCX output;
  mid-page the gap keeps the blank row’s exact height, and styled or
  ruled tables (rowrules, side frames, striped separators) keep the real
  blank row.

- `preset(decimal_metrics = "afm")` now measures a `font_family` with no
  bundled metric table (e.g. a system-installed face such as Courier 10
  Pitch) through a temporary graphics device, so decimal alignment and
  width measurement stay exact whenever the host can resolve the font;
  the Times-fallback fidelity warning now fires only when that device
  probe also fails, and the probe can be disabled with
  `options(tabular.device_metrics = FALSE)`.

- `check_typst()` is a new diagnostic that audits the Typst PDF
  toolchain: which typst binary is discoverable (standalone `typst`, or
  the copy bundled inside Quarto), whether its version meets the 0.11
  floor, and which families of the configured font chain the compiler
  can see; the chain is a fallback chain, so the check reports ready as
  soon as any family resolves and names the face PDFs render in.
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  warns after a Typst compile only when a family the user explicitly
  named cannot be found — missing members of the built-in cross-OS
  fallback chains substitute silently, matching the other backends.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  gained a Typst backend: `emit(spec, "out.typ")` writes a standalone
  Typst document (native `#table` with repeating
  `table.header`/`table.footer`, page chrome via `#set page()` counters,
  native per-cell borders), and
  `emit(spec, "out.pdf", format = "typst")` compiles it through the
  standalone typst binary or Quarto’s bundled copy, so PDF output no
  longer requires any TeX installation. The table centres on the page,
  the running header and footer anchor to the body edges (the header
  grows upward into the top margin, the footer downward, tracking the
  configured margins), and
  [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)’s
  keep-with-next mask is enforced through unbreakable rowspans in a
  hidden zero-width column.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) on
  a bare `.pdf` target now selects its compile engine by probing the
  machine, LaTeX first: a usable TeX (resolved the way the compile
  resolves it, and not frozen on a pre-2023 TeX Live kernel) keeps the
  historical LaTeX path byte-stable, a discoverable typst binary takes
  over otherwise, and with neither engine the call aborts up front
  naming both remedies; `format = "latex"` / `format = "typst"` pick the
  engine explicitly.

- `check_latex()` now reports the TeX Live release year of the active
  `xelatex` and fails the check when it predates 2023, the first release
  whose LaTeX kernel (2022-11-01) can load the bundled tabularray; the
  report and the
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  PDF compile error both explain the update / user-space TinyTeX remedy
  for images frozen on an old TeX Live.

- `check_latex()` and the PDF pre-compile staging now resolve TeX the
  same way the compile does, preferring a TinyTeX at the standard root
  (installed by either
  [`tinytex::install_tinytex()`](https://rdrr.io/pkg/tinytex/man/install_tinytex.html)
  or `quarto install tinytex`) over the `PATH`, so the diagnostic can no
  longer describe a different TeX than the one
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  actually runs; remediation hints name the `quarto install tinytex`
  route, which downloads from GitHub and therefore works behind proxies
  that block CTAN.

- `cols()` accepts a bare string as label shorthand (`soc = "SOC / PT"`
  is `soc = col_spec(label = "SOC / PT")`, including glue interpolation
  and the deferred `{.name}` token) and a `.hide` argument that hides
  the named columns in one flat vector.

- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  keep-together protection on the natively-paginating backends (RTF,
  DOCX) now emits edge-only row glue instead of gluing a whole fitting
  block, so a block that fits a fresh page but not the space left on the
  current one no longer bumps wholesale and strands a near-empty page;
  widow/orphan floors count content rows only, with trailing blank
  spacer rows still riding with their block.

- `paginate(keep_together = )` now accepts any column of `data`
  (including hidden block-key columns), not only `usage = "group"`
  columns.

### Breaking changes

- `col_spec()` no longer has `usage`, `group_display`, or `group_skip`
  arguments; row grouping is a table-level fact and is now declared once
  with the new `group_rows()` verb. The inert-knob warning for
  `group_display`/`group_skip` on non-group columns is gone with them.

- `group_rows()` is the new structural verb:
  `group_rows(by, display, skip)` names only the structural grouping
  keys outer to inner (the section headers and any hidden break keys,
  not the visible label column, which stays an ordinary `cols()` column
  and is auto-indented). `display` is a single value applied to every
  key (`"section"`, `"collapse"`, or `"repeat"`); a hidden break-only
  key is expressed with `col_spec(visible = FALSE)` rather than a
  display mode. `skip` follows the `readr::read_csv(col_names = )`
  pattern: `TRUE` (the default) derives the blank spacers from `display`
  and key visibility, `FALSE` inserts none, and a character subset of
  `by` breaks on exactly those keys (e.g. `skip = "param"`). Nesting is
  just listing the header keys (`by = c("param", "visit")`). It replaces
  a prior declaration wholesale, and its keys may not overlap
  `subgroup(by = )`.

- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  gained `repeat_cols`, replacing the `usage = "id"` role: the
  horizontal-panel stub defaults to the visible `group_rows()` keys, and
  an explicit `repeat_cols` vector replaces that default.

### Minor improvements and bug fixes

- DESCRIPTION’s SystemRequirements no longer contains the bare word
  “LaTeX”, which pak’s system-requirements scraper matched and answered
  by force-installing the `texlive` OS package (a sudo failure on
  locked-down hosts such as Domino); the TeX distribution remains
  optional for PDF output.

- Fidelity warnings now render their feature string as inline code
  instead of a quoted value, so a feature that itself contains quotes
  (`decimal_metrics = "afm"`) no longer prints with escaped quotes.

- `check_latex()` now probes package availability through `kpsewhich`
  (the resolver xelatex itself uses) instead of the tlmgr package
  database, fixing all-missing false negatives on apt-installed TeX Live
  and frozen TinyTeX images, no longer requires the tinytex R package,
  and reports a new `bundled` column.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  DOCX now stamps the body’s left/right cell margins on section-header,
  blank-spacer, column-header, and subgroup-banner cells, so their text
  aligns with body text exactly as in RTF (section headers previously
  sat one cell margin further left, making nested indents read one
  character too wide in Word).

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  Typst now folds 2+ space runs in body cells under
  `preset(whitespace = "collapse")`; the no-wrap hardening previously
  rewrote the run to non-breaking spaces first, so the knob was a silent
  no-op on Typst while every other backend honoured it.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  Typst now stamps the header surface background and padding on the
  column-label cells, so `preset(colors = list(header = ...))`,
  `preset(padding = list(header = ...))`, and the equivalent
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  at `cells_headers()` render as they do on RTF, HTML, LaTeX, and DOCX.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  LaTeX/PDF and Typst now places the running header band so its bottom
  edge sits exactly on the top-margin line, growing upward into the
  margin, and keeps the body at exactly the configured top margin —
  matching the RTF and DOCX placement; the LaTeX head lengths moved onto
  the `geometry` option list (a post-load `\setlength{\headsep}` shifted
  the body off the margin instead of moving the header) and every band
  row now carries a `\strut` so the band’s bottom edge no longer depends
  on descenders in its content.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  HTML and Markdown no longer drops a `group_rows()` blank spacer when a
  group transition coincides with a page boundary; the continuous flow
  keeps every spacer and only the very first row of the table suppresses
  one.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  Markdown now renders the indent of nested section headers as `&nbsp;`
  before the bold markers instead of spaces inside them, which
  CommonMark refused to parse as bold (literal `**` showed in the
  render).

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF now writes to a relative `file` path correctly; the path was
  previously resolved after switching into the temporary compile
  directory, so the output landed there and was deleted with it.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  RTF now resolves the row cell gap of header-band, column-label,
  blank-spacer, section-header, banner, and title rows from
  `preset(cell_padding = )` like body rows do (previously hardcoded, so
  a non-default padding skewed header text relative to body text).

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  output no longer spills onto a blank trailing page in Word: the RTF
  closing paragraph after the full-page image row now carries the body
  font size (a bare paragraph rendered at RTF’s 12pt default, taller
  than the reserved row), and the page-size model now budgets the
  `preset(pagefoot = )` slot rows (and any `pagehead` rows that overflow
  the top margin), which intrude into the body exactly like footnote
  lines. The same budget applies to table pagination.

- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  PDF output now works on TeX installations that lack `tabularray` /
  `ninecolors` and cannot run `tlmgr install` (locked-down Domino /
  Posit Workbench images): tabular ships verbatim CTAN copies of both
  single-file packages in `inst/tex/` and stages them next to the
  generated `.tex` at compile time whenever the local TeX cannot resolve
  them.

## tabular 0.2.0

CRAN release: 2026-07-06

### New features

- The documentation site gained an AI / Agents section linking a tabular
  skill (for LLM coding agents), the auto-generated `llms.txt`, and a
  concatenated `llms-full.txt`, mirroring the LLM-friendly documentation
  pattern.

- `col_spec(group_display = "header_row")` now collapses a single-member
  group to one flush-left row (the group value becomes the row label,
  still carrying any `cells_group_headers()` styling) instead of
  emitting a redundant header plus a lone indented child, and no longer
  emits an empty header for a blank or `NA` group value. Multi-member
  groups are unchanged.

- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  renders a figure (the “F” in TFL) to every backend (RTF, LaTeX, PDF,
  HTML, DOCX, and Markdown), wrapping a ggplot, a recorded base-R plot,
  a zero-argument drawing function, or a PNG / JPG file in the same
  submission chrome as a table (titles, footnotes, page header and
  footer). The image is placed in the body content-box by `halign` and
  `valign` (both default to centred), exact on the paged backends and
  approximate on the continuous ones. A list input emits one figure per
  page, optionally driven by a `meta` data frame whose columns become
  per-page `{token}` values. On the continuous backends (HTML and
  Markdown) a multi-page figure’s shared titles and footnotes render
  once above the stacked plots; supplying `meta` switches to per-page
  chrome. `is_figure_spec()` tests for the new spec, and
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  writes it to a file. A figure’s titles, footnotes, and page header /
  footer honour
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  and the
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  cosmetic knobs (fonts, colours, alignment, padding) and the
  `preset(spacing = ...)` inter-section gaps, just like a table; styling
  its (absent) body, headers, or subgroup is an error. A drawing
  function that raises an error aborts with a clear message naming the
  failing page. No new package dependency: plots rasterise through base
  `grDevices` and ggplot2 (Suggests) only when a ggplot is passed.

- `pivot_across()` gained an `aux` argument to bind auxiliary comparison
  columns (difference, hazard ratio, p-value) from a second ARD, aligned
  1:1 on the `row_group` key and appended as trailing columns.

- `pivot_across()`’s `column` argument now accepts the reserved tokens
  `.variable` and `.stat` to make an analysis variable a column band:
  `c(".variable", "<arm>")` lays variables side by side with statistics
  as rows, and `c(".variable", ".stat")` spreads each statistic into its
  own column with the arm as a row stub. Per-variable `statistic` /
  `decimals` resolve inside each band.

- `pivot_across()`’s `decimals` may now be a list keyed by `row_group`
  values, for per-group precision in one call.

- `preset(font_family = ...)` generic chains (`"mono"` / `"sans"` /
  `"serif"`) now lead with the ubiquitous Microsoft Office face (Courier
  New / Arial / Times New Roman) and keep the metric-compatible
  Liberation face as the last fallback, so Word shows a font the reader
  actually has installed on Windows / macOS instead of a phantom
  “Liberation Mono” in its font menu. The faces are metric-compatible,
  so layout, line breaks, and decimal alignment are unchanged. A bare
  `font_family = "Courier New"` now also leads with Courier New
  (previously resolved led by Liberation Mono). The package bundles no
  fonts; an arbitrary named face (`"IBM Plex Mono"`,
  `"Source Code Pro"`, etc.) is emitted verbatim for the consuming
  application to resolve.

### Breaking changes

- `col_spec()` gained a single `indent` argument (an integer for a fixed
  level on every body row, or a column name for per-row depth); the
  previous `indent_by` argument and the `usage = "indent"` value were
  removed in favour of it. An explicit `indent` on a
  `group_display = "header_row"` host now suppresses the section
  auto-indent, yielding a single rather than double indent.
- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  removed the no-op `panels = "auto"`; `panels` is now a positive
  integer.
- `pivot_across()` no longer pre-indents `stat_label` with two leading
  spaces; indentation is applied downstream by the renderer via
  `col_spec(usage = "group")` / `group_display`, so a `header_row` stub
  no longer double-indents.

### Minor improvements and bug fixes

- Every warning now carries a `tabular_warning_<kind>` class (`input`,
  `runtime`, `layout`, `fidelity`) mirroring the `tabular_error_<kind>`
  error taxonomy, so warnings can be caught selectively; the former
  `tabular_warn_layout` class was renamed to `tabular_warning_layout`.
- `col_spec()` now warns when `group_display` or `group_skip` is set on
  a non-group column (the knobs are inert unless `usage = "group"`).
- `cols()` / `cols_apply()` now restore a column’s visibility and reset
  `group_display` on a later call, and merge every column attribute
  field-completely (previously a default value could not be merged back
  and some fields could be dropped).
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  now centres decimal-aligned columns on every backend instead of
  right-aligning the uniformly NBSP-padded block, so the values sit
  under the centred column header (cross-backend parity).
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  DOCX now declares an in-class `<w:altName>` fallback for each font, so
  a reader missing the primary face substitutes a metric-compatible face
  in the same class (mono stays mono) instead of panose-guessing to a
  serif. This brings DOCX in line with the RTF (`\*\falt`) and PDF /
  LaTeX (`\IfFontExistsTF` cascade) backends, which already declared the
  same in-class fallback chain.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  HTML now applies per-cell body alignment through a specificity-bumped
  `.tabular-table td.text-*` rule, so decimal, centred and right-aligned
  columns actually render aligned; previously the base
  `.tabular-table td { text-align: left }` rule outranked the plain
  alignment class and every body cell silently fell back to left.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  HTML now aligns the running page header and footer to the table width
  via a centred fit-content container, instead of spanning the full
  document width.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  HTML and Markdown no longer repeats a
  [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  banner mid-table when a group is taller than one estimated page. The
  continuous backends draw one banner per subgroup value; the print-only
  page-break markers within a group are unchanged, and the paged
  backends (RTF, LaTeX, DOCX) still repeat the banner on every
  continuation page by design.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX no longer renders the table wider than the printable area:
  tabularray adds per-column separation outside each column’s `wd`, so
  the column widths are now reduced by that separation and the rendered
  table total matches the resolved width (and the RTF / DOCX cell
  widths) instead of bleeding into the right margin.
  ([\#27](https://github.com/vthanik/tabular/issues/27))
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX now renders column headers in bold, matching the DOCX, RTF
  and HTML backends.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX now sets the body font size after `\begin{document}`
  (where it survives) and re-asserts it inside the running header /
  footer, so an 8pt table no longer renders its body or page chrome at
  the 10pt document-class default.
  ([\#27](https://github.com/vthanik/tabular/issues/27))
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX now tightens the gap between a running page header and the
  title (and body to a running footer) to one line via `\headsep` and
  `\footskip`, instead of the wide document-class default.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX no longer overflows a figure onto a second page: the image
  is placed with flexible `\vfill` glue rather than a fixed-height box
  that reconstructed to just over the page height, so a multi-page
  figure (for example one Kaplan-Meier plot per treatment arm) now fits
  one page per plot.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  RTF and DOCX no longer emits a phantom blank page after each figure
  plot. The figure box reserves a line for the closing paragraph every
  paged backend appends after the exact-height image, RTF exits table
  context with `\pard\par` before the next section break, and DOCX
  starts each continuation page with a structural `<w:pageBreakBefore/>`
  instead of a standalone page-break paragraph that stranded a blank
  page. A multi-page figure driven by per-page `meta` also sizes each
  page’s image box from that page’s interpolated footnotes, so a
  longer-footnote page no longer overflows.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  aborts with a clear `tabular_error_layout` message when a figure’s
  titles and footnotes alone exceed the printable height, instead of
  failing with an opaque graphics-device error.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  RTF now leads the body font slot with the first face of an explicit
  `font_family` stack instead of the Linux-first default chain, and
  classes a mono stack `\fmodern` (fixed pitch) the same way DOCX
  classes it `modern`. A
  `font_family = c("Courier New", "Liberation Mono", "Courier")` request
  now renders as Courier New mono in Word instead of substituting a
  serif, because the named primary face leads the font table rather than
  being demoted to a `\*\falt` alternate.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  RTF now emits a section break only BETWEEN panels (n-1 breaks for n
  panels) rather than after every panel, so a single-panel table no
  longer ends with a trailing section break that Word renders as a
  phantom blank page.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  RTF now reserves one line per running-header row in `\headery`, so a
  multi-row page header (for example a protocol row plus an analysis-set
  row) no longer bleeds back into the body and tips the last table rows,
  or the table’s trailing paragraph, onto a phantom second page.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  now renders a zero-row empty-state page as a normal table whose body
  is a single full-span, horizontally centred “no data” message row,
  where the first data row would sit: the table chrome (titles, column
  header) leads, the message follows in the body, and the footnote
  trails immediately, all flowing compactly at the top of the page with
  blank space below. The message is centred by each backend’s native
  cell alignment on every backend (RTF, LaTeX, PDF, HTML, DOCX,
  Markdown); it is no longer vertically centred or relocated into the
  page margins. A natural-height message row plus trailing footnote
  cannot overflow, so the recurring phantom-page bug stays fixed. A
  `subgroup(keep_empty = TRUE)` empty crossing renders the same way, as
  one message row in its own panel.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  now closes a zero-row empty-state table’s data region with the body
  bottom rule on every backend, so the “no data” page carries the same
  closing rule a populated table does. The rule follows the `rules`
  preset (a custom `bottomrule` width / style / colour is honoured, and
  `bottomrule = "none"` drops it) instead of being absent (RTF / DOCX)
  or a fixed default.
- [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) to
  PDF / LaTeX now wraps a table footnote to the table width rather than
  overrunning it: the footnote minipage no longer double-counts the
  column separation that the column widths already fold in, so on a
  narrow table the footnote text stays within the table-width footnote
  rule instead of spilling past it (and past the printable width).
- [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  and paged-table pagination now size the body box from the number of
  wrapped chrome lines a long title or footnote actually occupies at the
  printable width, not the element count, so a wrapped footnote no
  longer pushes content onto a second page on DOCX (and any paged
  backend). Wrapping is computed by greedy word packing against the font
  metrics. ([\#26](https://github.com/vthanik/tabular/issues/26))
- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  now collapses a zero-row table to a single empty-state page;
  horizontal `panels` no longer multiply an empty table into several
  identical blank pages.
- `pivot_across()` now resolves a keyed `statistic` (e.g.
  `list(hierarchical = "{n} ({p}%)")`) against each row’s real ARD
  context on the hierarchical path, so a list keyed by `hierarchical` no
  longer falls through to the bare `{n}` default and silently drops the
  percent.
- `pivot_across()` now warns when the `overall` label collides with an
  existing arm name, instead of silently merging the pooled rows into
  that arm’s column.
- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)’s
  `decimal_metrics` knob gained `"afm"` (now the default), making
  decimal alignment width-exact in proportional fonts via the bundled
  font metrics; Markdown output keeps character padding.
- [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  gained an `empty_text` knob, a house-style default for the zero-row
  message that a per-table `tabular(empty_text = ...)` still overrides.
- `preset(spacing = ...)` now drives the blank lines around a subgroup
  banner (the `subgroup` region) and around a
  [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
  title and footnote; the Markdown table title and footnote gaps now
  follow the same knob.
- `preset(width_mode = "window")` now sizes auto columns proportionally
  to their content width to fill the page, instead of giving every
  column an equal share.
- [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  gained a `keep_empty` argument; with `keep_empty = TRUE` a zero-N
  crossing is retained and rendered as an empty-state page carrying its
  banner instead of being dropped.
- [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  no longer errors on a zero-row input; the table renders the
  empty-state placeholder once with no subgroup banner.
- [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
  gained `empty_text`, the message shown when a table has zero data rows
  (default “No data available to report”). Zero-row tables now render
  the full page chrome and the column headers with the message placed in
  the body, replacing the previous bare “(no rows)” marker.

## tabular 0.1.0

CRAN release: 2026-06-11

First release. `tabular` renders pre-summarised clinical tables and
listings to RTF, LaTeX, HTML, PDF, and DOCX from one immutable verb
pipeline, with no external Java or SAS dependency. This initial CRAN
version consolidates the entire pre-release development cycle: every
feature and bug fix below was designed, implemented, and tested before
this first release.

**Scope.** This release covers tables and listings. Figure (graph)
output is not yet supported and is the focus of the next release.

### Build pipeline

- [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md)
  takes a pre-summarised wide data frame (one input row is one display
  row) plus multi-line `titles` and `footnotes`.
- `cols()` / `col_spec()` set per-column usage, label, format, width,
  alignment (including decimal alignment via bundled font metrics),
  visibility, NA text, per-row indent (`indent_by`), and group display.
  `cols()` takes a `.default` fallback `col_spec()`, and `cols_apply()`
  applies one `col_spec()` to many columns (by name or predicate),
  resolving a `{.name}` token in a label to each matched column.
- `headers()` builds multi-level column-header bands with passthrough
  leaves;
  [`sort_rows()`](https://vthanik.github.io/tabular/dev/reference/sort_rows.md)
  sorts on hidden numeric keys;
  [`subgroup()`](https://vthanik.github.io/tabular/dev/reference/subgroup.md)
  partitions with a `{col}` banner template and optional per-page
  `big_n`.
- [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)
  applies predicate-targeted cell styling through the `cells_*()`
  location helpers;
  [`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  /
  [`set_preset()`](https://vthanik.github.io/tabular/dev/reference/set_preset.md)
  / `get_preset()` set cosmetic defaults (fonts, colours, rules,
  padding, alignment, page chrome) per table or per session, with
  reusable house styles via `style_template()`.
- [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md)
  attaches auto-numbered footnotes (letters, numbers, or symbols) to any
  cell, column header, or title, deduped by `id` and byte-identical
  across backends.
- [`paginate()`](https://vthanik.github.io/tabular/dev/reference/paginate.md)
  does group-aware pagination with an auto-computed per-page row budget;
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
  writes the chosen backend (creating parent directories with
  `create_dir`), and
  [`as_grid()`](https://vthanik.github.io/tabular/dev/reference/as_grid.md)
  resolves the grid without I/O.

### Rendering

- Native emission to RTF, LaTeX, HTML, PDF (via LaTeX), and DOCX from a
  single resolved grid; output is verified by per-backend byte snapshots
  and a cross-backend CDISC-pilot qualification (`inst/qualification/`).
- Inline markup via `md()` and `html()`.
- Glue-style `{expr}` interpolation in static labels, titles, footnotes,
  and header band labels, evaluated in the calling environment at build
  time.
- Significant-whitespace preservation across all backends
  (`preset(whitespace = "preserve")`, the default).
- `check_latex()` reports LaTeX-package availability for PDF output and
  prints the exact `tlmgr_install()` remedy for anything missing —
  including a CTAN-mirror pin (`tinytex::tlmgr_repo("auto")`) when an
  install stalls behind the redirecting default mirror (commonly on
  Windows); `check_fonts()` does the same for fonts, per backend.

### Data

- Bundled synthetic CDISC-pilot demo data (`cdisc_saf_demo`,
  `cdisc_saf_ae`, `cdisc_saf_aesocpt`, `cdisc_saf_vital`,
  `cdisc_eff_resp`, the BigN frames `cdisc_saf_n` / `cdisc_eff_n`, and
  the long-format ARD companions `cdisc_saf_demo_ard` /
  `cdisc_saf_aesocpt_ard`) for examples and vignettes.
