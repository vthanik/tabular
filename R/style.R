# style.R: one verb for every look. The caller picks rows, columns and a
# part of the table, then names the properties to set.
#
# Rows and columns are resolved here, at the call: `rows` to row numbers of
# the input data, `cols` to column names. Each call stores one
# `style_layer` (a location and a `style_node`); the engine merges the
# layers in order when the table is rendered. Only what depends on later
# verbs (spanners, note lines) is matched at that point.

#' Style the cells, headers and text of a table
#'
#' Pick rows and columns, then name the properties to set. Without `rows`
#' and `cols` the whole part changes. `part` reaches the headers, titles,
#' notes and page bands in the same way.
#'
#' @details
#' **Later calls win, property by property.** `style(bold = TRUE)` followed
#' by `style(rows = 2, bold = FALSE)` leaves row 2 in normal weight and
#' keeps every other property of the first call.
#'
#' **Conditions.** `rows` takes any R condition on the data. Join several
#' with `&` (and) or `|` (or); a comma does not work.
#'
#' | You want | Write |
#' |---|---|
#' | one of several values | `stat_label %in% c("n", "Median")` |
#' | none of them | `!(stat_label %in% c("n", "Median"))` |
#' | text that starts with | `startsWith(term, "CARD")` |
#' | text that contains | `grepl("pain", term, ignore.case = TRUE)` |
#' | between two numbers | `n_total >= 10 & n_total <= 50` |
#' | not missing | `!is.na(term)` |
#' | values from a variable | `stat_label %in% keep` |
#' | a column whose name is in a variable | `.data[[name]] == "n"` |
#'
#' `rows` styles the same rows in every column of `cols`. To colour each cell
#' by its own value, give `cells` a function: `style(cells = is.na, ...)`.
#'
#' A column of the data wins over a variable of the same name, so give your
#' variable another name, or write `.env$name` for it.
#'
#' **Parts and what they accept.** Anything else is an error, so no style
#' is lost without a word.
#'
#' | `part` | `rows` | `cols` | Properties besides text |
#' |---|---|---|---|
#' | `"body"` | condition or row numbers | columns | all except `blank_*` |
#' | `"header"` | all of the header, or 1 = only the column labels | columns | `align`, `valign`, `padding`, borders, `rotate` (labels only) |
#' | `"spanner"` | labels, or levels: 1 = just above the column labels | columns | `align`, `valign`, `padding`, borders |
#' | `"group"` | condition on the first row of the group | the `row_groups()` key | `align`, `padding`, borders |
#' | `"subgroup"` | condition on the first row of the subgroup | | `align`, `padding`, `border_top`, `border_bottom` |
#' | `"title"` | line numbers | | `align`, `border_top`, `border_bottom`, `blank_above`, `blank_below` |
#' | `"footnote"` | line numbers, marked notes included | | `align`, `border_top`, `border_bottom`, `blank_above` |
#' | `"pagehead"` | | `left`, `center`, `right` | `border_bottom` |
#' | `"pagefoot"` | | `left`, `center`, `right` | `border_top` |
#' | `"table"` | | | borders only, on the outer edges |
#'
#' The text properties are `bold`, `italic`, `underline`, `strike`,
#' `color`, `background`, `highlight`, `font_family` and `font_size`. Every
#' part but `"table"` takes them. Rules between all rows or all columns are
#' set with `preset(rules = )`.
#'
#' **Spanners.** `part = "spanner"` reaches the labels of [`spanners()`].
#' `rows = "Active"` is the spanner with that label, and
#' `rows = c("Active", "Control")` are two of them. When two spanners share
#' a label, `cols` picks one: `rows = "Active", cols = c(b1, b2)`. A spanner
#' is styled only when every visible column under it is selected; a warning
#' lists those that are half selected. For a different look per spanner,
#' call `style()` once for each.
#'
#' **Figures.** A [`figure()`] takes the parts `"title"`, `"footnote"`,
#' `"pagehead"` and `"pagefoot"`.
#'
#' @param .spec *The table or figure to style.*
#'   `<tabular_spec | figure_spec>: required`.
#'
#' @param rows *Which rows.* `<condition | integer>: default all`. In the
#'   body, a condition on the data (`row_type == "soc"`) or row numbers of
#'   the input data. The numbers and the condition stay with their rows
#'   after sorting and inside subgroups, and the condition can use hidden
#'   columns. A missing result counts as `FALSE`. See the table above for
#'   the other parts.
#'
#' @param cols *Which columns.* `<tidy selection>: default all`. Bare
#'   names, `a:b`, `c(a, b)`, `-a` or a character vector.
#'
#' @param cells *Which cells, by their own value.* `<function>: default all`.
#'   The function gets one column at a time and gives `TRUE` for each cell to
#'   style, as `is.na` or `\(x) x < 0` do. It runs on the columns in `cols`,
#'   or on every column. Body cells only.
#'
#'   **Interaction:** with `rows` as well, a cell must match both.
#'   **Note:** on a text column `x < 0` compares letters, so name the
#'   number columns in `cols`.
#'
#' @param part *Which part of the table.* `<character>: default "body"`.
#'   One of `"body"`, `"header"`, `"spanner"`, `"group"`, `"subgroup"`,
#'   `"title"`, `"footnote"`, `"pagehead"`, `"pagefoot"`, `"table"`.
#'   `"header"` includes the spanners. Several parts, such as
#'   `c("title", "footnote")`, get the same look; `cols` then goes to each
#'   of them, and `rows` cannot be used.
#'
#' @param bold,italic,underline,strike *Weight and lines of the text.*
#'   `<logical(1)>`. `FALSE` takes the property away again.
#'
#' @param color,background,highlight *Colour of the text, of the cell, and
#'   behind the text only.* `<character(1)>`. A hex code or a CSS name.
#'
#' @param font_family,font_size *Font and its size in points.*
#'   `<character(1)>`, `<numeric(1)>`.
#'
#' @param align *Horizontal alignment.* `<character(1)>`. `"left"`,
#'   `"center"` or `"right"`; body cells also take `"justify"` and
#'   `"decimal"`.
#'
#' @param valign *Vertical alignment.* `<character(1)>`. `"top"`,
#'   `"middle"` or `"bottom"`.
#'
#' @param padding *Space inside the cell in points.* `<numeric>`. One
#'   number for all four sides, or a named vector such as
#'   `c(top = 2, left = 6)`.
#'
#' @param border,border_top,border_right,border_bottom,border_left *Lines
#'   around the cell.* `<brdr | "none">`. `border` sets all four sides; a
#'   named side wins over it.
#'
#' @param rotate *Direction of the text.* `<numeric(1)>`. `90` reads
#'   upwards, `270` downwards, `0` is normal.
#'
#' @param wrap *Whether long text may break into lines.* `<logical(1)>`.
#'
#' @param line_height,row_height *Line height as a multiple of normal, and
#'   the least height of the row in points.* `<numeric(1)>`.
#'
#' @param blank_above,blank_below *Blank lines around the block.*
#'   `<integer(1)>`.
#'
#' @return *The updated spec.* Continue with [`footnote()`], [`paginate()`]
#'   or [`emit()`].
#'
#' @examples
#' # ---- Example 1: Adverse events with a visible hierarchy ----
#' #
#' # The condition reads `row_type`, a hidden column, so the system organ
#' # class rows turn bold and the overall row gets a light fill.
#' tabular(
#'   cdisc_saf_aesocpt,
#'   titles = "Adverse Events by System Organ Class and Preferred Term"
#' ) |>
#'   define_cols(
#'     label = c(
#'       term = "Category",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(term, indent = "indent_level") |>
#'   define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
#'   define_cols(placebo:Total, align = "decimal") |>
#'   style(rows = row_type == "soc", bold = TRUE) |>
#'   style(rows = row_type == "overall", background = "#f0f0f0")
#'
#' # ---- Example 2: Header, title and table edges ----
#' #
#' # The whole header is blue, and the spanner is italic too.
#' # The second title line is set apart, and the table gets a frame.
#' tabular(
#'   cdisc_saf_demo,
#'   titles = c("Table 14.1.1", "Demographic Characteristics")
#' ) |>
#'   define_cols(variable, label = "Characteristic") |>
#'   define_cols(stat_label, label = "Statistic") |>
#'   spanners("Treatment" = c("placebo", "drug_50", "drug_100")) |>
#'   style(part = "header", color = "#1a5276") |>
#'   style(rows = "Treatment", part = "spanner", italic = TRUE) |>
#'   style(rows = 2, part = "title", bold = FALSE, italic = TRUE) |>
#'   style(part = "table", border = brdr("medium"))
#'
#' # ---- Example 3: Cells by their own value ----
#' #
#' # `cells` looks at one arm at a time. The empty counts turn grey, so the
#' # terms that did occur stand out.
#' tabular(
#'   cdisc_saf_aesocpt,
#'   titles = "Adverse Events by System Organ Class and Preferred Term"
#' ) |>
#'   define_cols(term, label = "Category", indent = "indent_level") |>
#'   define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
#'   define_cols(placebo:Total, align = "decimal") |>
#'   style(
#'     cells = \(x) x == "0 (0.0)",
#'     cols = placebo:drug_100,
#'     color = "#9E9E9E"
#'   )
#'
#' @seealso
#' **Border values:** [`brdr()`].
#'
#' **The look of the whole table or session:** [`preset()`],
#' [`set_preset()`].
#'
#' **Column properties:** [`define_cols()`].
#'
#' @export
style <- function(
  .spec,
  rows,
  cols,
  cells = NULL,
  part = "body",
  bold = NULL,
  italic = NULL,
  underline = NULL,
  strike = NULL,
  color = NULL,
  background = NULL,
  highlight = NULL,
  font_family = NULL,
  font_size = NULL,
  align = NULL,
  valign = NULL,
  padding = NULL,
  border = NULL,
  border_top = NULL,
  border_right = NULL,
  border_bottom = NULL,
  border_left = NULL,
  rotate = NULL,
  wrap = NULL,
  line_height = NULL,
  row_height = NULL,
  blank_above = NULL,
  blank_below = NULL
) {
  call <- rlang::caller_env()
  check_renderable_spec(.spec, call = call)
  .check_not_imported(.spec, "style", call)
  part <- .check_part(part, names(.style_parts), call, several = TRUE)
  props <- Filter(
    Negate(is.null),
    list(
      bold = bold,
      italic = italic,
      underline = underline,
      strike = strike,
      color = color,
      background = background,
      highlight = highlight,
      font_family = font_family,
      font_size = font_size,
      align = align,
      valign = valign,
      padding = padding,
      border = border,
      border_top = border_top,
      border_right = border_right,
      border_bottom = border_bottom,
      border_left = border_left,
      rotate = rotate,
      wrap = wrap,
      line_height = line_height,
      row_height = row_height,
      blank_above = blank_above,
      blank_below = blank_below
    )
  )
  if (length(props) == 0L) {
    cli::cli_abort(
      c(
        "{.fn style} needs at least one property.",
        "i" = "For example {.code bold = TRUE} or {.code color = \"red\"}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  absent <- if (is_figure_spec(.spec)) setdiff(part, .figure_parts)
  if (length(absent) > 0L) {
    cli::cli_abort(
      c(
        "A figure has no {.val {absent}} part.",
        "i" = "Use one of {.val {(.figure_parts)}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }

  rows <- rlang::enquo(rows)
  cols <- rlang::enquo(cols)
  cells <- .check_cells(rlang::enquo(cells), part, call)
  if (
    length(part) > 1L &&
      !(rlang::quo_is_missing(rows) || rlang::quo_is_null(rows))
  ) {
    cli::cli_abort(
      c(
        "{.arg rows} needs one {.arg part}.",
        "x" = "You supplied {.val {part}}, and each counts its own rows.",
        "i" = "Call {.fn style} once for each part."
      ),
      class = "tabular_error_input",
      call = call
    )
  }

  layers <- lapply(part, function(part) {
    location <- .part_location(.spec, part, rows, cols, call)
    .check_part_props(names(props), part, !is.null(location$i), call)
    node <- .props_to_node(props, part, call)
    if (is.null(cells)) {
      return(style_layer(location = location, style = node))
    }
    lapply(.cells_locations(cells, location, .spec@data, call), \(at) {
      style_layer(location = at, style = node)
    })
  })
  layers <- if (is.null(cells)) layers else layers[[1L]]
  current <- if (is_style_spec(.spec@styles)) .spec@styles else style_spec()
  S7::set_props(
    .spec,
    styles = S7::set_props(current, layers = c(current@layers, layers))
  )
}

# ---------------------------------------------------------------------
# What each part supports
# ---------------------------------------------------------------------

.text_props <- c(
  "bold",
  "italic",
  "underline",
  "strike",
  "color",
  "background",
  "highlight",
  "font_family",
  "font_size"
)

.border_props <- paste0("border_", c("top", "right", "bottom", "left"))

# Properties per part. `border` stands for all four sides.
.style_parts <- list(
  body = c(
    .text_props,
    "align",
    "valign",
    "padding",
    .border_props,
    "rotate",
    "wrap",
    "line_height",
    "row_height"
  ),
  header = c(
    .text_props,
    "align",
    "valign",
    "padding",
    .border_props,
    "rotate"
  ),
  spanner = c(.text_props, "align", "valign", "padding", .border_props),
  group = c(.text_props, "align", "padding", .border_props),
  subgroup = c(
    .text_props,
    "align",
    "padding",
    "border_top",
    "border_bottom"
  ),
  title = c(
    .text_props,
    "align",
    "border_top",
    "border_bottom",
    "blank_above",
    "blank_below"
  ),
  footnote = c(
    .text_props,
    "align",
    "border_top",
    "border_bottom",
    "blank_above"
  ),
  pagehead = c(.text_props, "border_bottom"),
  pagefoot = c(.text_props, "border_top"),
  table = .border_props
)

.figure_parts <- c("title", "footnote", "pagehead", "pagefoot")

# These belong to a whole block, not to one of its lines.
.block_props <- c(.border_props, "blank_above", "blank_below")

.check_part <- function(part, choices, call, several = FALSE) {
  if (
    is.character(part) &&
      (length(part) == 1L || (several && length(part) > 1L)) &&
      all(part %in% choices)
  ) {
    return(unique(part))
  }
  cli::cli_abort(
    c(
      "{.arg part} must be one of {.val {choices}}.",
      "x" = if (is.character(part)) {
        "You supplied {.val {part}}."
      } else {
        "You supplied {.obj_type_friendly {part}}."
      }
    ),
    class = "tabular_error_input",
    call = call
  )
}

# The parts that take a property, for the keys of preset().
.parts_with <- function(prop) {
  names(Filter(\(props) prop %in% props, .style_parts))
}

.check_part_props <- function(props, part, by_line, call) {
  if ("border" %in% props) {
    props <- c(setdiff(props, "border"), .border_props)
  }
  can <- .style_parts[[part]]
  bad <- setdiff(props, can)
  if (length(bad) > 0L) {
    cli::cli_abort(
      c(
        "{.arg {bad}} {?does/do} not apply to {.code part = \"{part}\"}.",
        "i" = "This part takes {.arg {can}}.",
        "i" = if (part == "table" && any(bad %in% .style_parts$body)) {
          "Leave {.arg part} out to style the body cells."
        }
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  block <- if (by_line && part %in% c("subgroup", "title", "footnote")) {
    intersect(props, .block_props)
  }
  if (length(block) > 0L) {
    cli::cli_abort(
      c(
        "{.arg {block}} {?belongs/belong} to the whole {part} part.",
        "i" = "Set {.arg {block}} in a call without {.arg rows}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
}

# ---------------------------------------------------------------------
# Rows and columns
# ---------------------------------------------------------------------

.part_surfaces <- c(
  body = "body",
  header = "headers",
  spanner = "spanners",
  group = "group_headers",
  subgroup = "subgroup_labels",
  title = "title",
  footnote = "footnotes",
  pagehead = "pagehead",
  pagefoot = "pagefoot",
  table = "table"
)

# The location record for what the caller picked. Shared with footnote().
.part_location <- function(spec, part, rows, cols, call) {
  no_rows <- rlang::quo_is_missing(rows) || rlang::quo_is_null(rows)
  no_cols <- rlang::quo_is_missing(cols) || rlang::quo_is_null(cols)
  unused <- c(
    rows = !no_rows && part %in% c("pagehead", "pagefoot", "table"),
    cols = !no_cols && part %in% c("subgroup", "title", "footnote", "table")
  )
  if (any(unused)) {
    bad <- names(unused)[unused]
    cli::cli_abort(
      "{.arg {bad}} {?does/do} not apply to {.code part = \"{part}\"}.",
      class = "tabular_error_input",
      call = call
    )
  }
  surface <- .part_surfaces[[part]]
  if (part %in% c("pagehead", "pagefoot")) {
    slot <- .select_cols(cols, .location_band_slots, "cols", call)
    return(.new_location(surface, slot = slot))
  }
  if (part == "table") {
    return(.new_location(surface, side = "outer"))
  }
  j <- if (!no_cols) .select_cols(cols, names(spec@data), "cols", call)
  if (no_rows) {
    return(.new_location(surface, j = j))
  }
  if (part == "header") {
    value <- .eval_rows(rows, NULL, call)
    if (!is.numeric(value) || !isTRUE(all(value == 1))) {
      cli::cli_abort(
        c(
          "{.arg rows} can only be 1, the column labels, in {.code part = \"header\"}.",
          "i" = "For the labels above them use {.code part = \"spanner\"}, for one column {.arg cols}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(.new_location(surface, j = j, level = 1L))
  }
  if (part == "spanner") {
    value <- .eval_rows(rows, NULL, call)
    if (is.character(value) && length(value) > 0L && !anyNA(value)) {
      return(.new_location(surface, j = j, labels = value))
    }
    .check_line_numbers(value, Inf, "spanner level", call)
    return(.new_location(surface, j = j, level = as.integer(value)))
  }
  if (part %in% c("title", "footnote")) {
    value <- .eval_rows(rows, NULL, call)
    n <- if (part == "title") length(spec@titles) else Inf
    .check_line_numbers(value, n, paste(part, "line"), call)
    return(.new_location(surface, i = as.integer(value)))
  }
  .new_location(surface, i = .data_rows(rows, spec@data, call), j = j)
}

.eval_rows <- function(quo, data, call) {
  rlang::try_fetch(
    rlang::eval_tidy(quo, if (!is.null(data)) rlang::as_data_mask(data)),
    error = function(cnd) {
      cli::cli_abort(
        "Cannot evaluate {.arg rows}.",
        parent = cnd,
        class = "tabular_error_input",
        call = call
      )
    }
  )
}

# The function in `cells`, or NULL.
.check_cells <- function(quo, part, call) {
  if (rlang::quo_is_null(quo)) {
    return(NULL)
  }
  # A bare condition such as `a > 1` belongs in `rows` and fails here, because
  # `cells` does not look into the data.
  cells <- tryCatch(rlang::eval_tidy(quo), error = identity)
  if (!is.function(cells)) {
    cli::cli_abort(
      c(
        "{.arg cells} must be a function of one column.",
        "x" = if (inherits(cells, "error")) {
          "{conditionMessage(cells)}"
        } else {
          "You supplied {.obj_type_friendly {cells}}."
        },
        "i" = "For example {.code cells = is.na} or {.code cells = \\(x) x < 0}. A condition such as {.code n > 10} goes in {.arg rows}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  if (!identical(part, "body")) {
    cli::cli_abort(
      "{.arg cells} works for {.code part = \"body\"} only.",
      class = "tabular_error_input",
      call = call
    )
  }
  cells
}

# One location for each column in which `cells` marks a cell.
.cells_locations <- function(cells, location, data, call) {
  n <- nrow(data)
  rows <- location$i %||% seq_len(n)
  out <- lapply(location$j %||% names(data), \(col) {
    found <- rlang::try_fetch(
      cells(data[[col]]),
      error = function(cnd) {
        cli::cli_abort(
          "{.arg cells} failed for column {.val {col}}.",
          parent = cnd,
          class = "tabular_error_input",
          call = call
        )
      }
    )
    if (!is.logical(found) || !(length(found) %in% c(1L, n))) {
      cli::cli_abort(
        c(
          "{.arg cells} must give {.code TRUE} or {.code FALSE} for each of the {n} row{?s}.",
          "x" = "For column {.val {col}} it gave {.obj_type_friendly {found}} of length {length(found)}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    i <- intersect(rows, which(rep_len(found, n)))
    if (length(i) > 0L) .new_location("body", i = i, j = col)
  })
  Filter(Negate(is.null), out)
}

# A condition or row numbers as row numbers of `data`.
.data_rows <- function(quo, data, call) {
  value <- .eval_rows(quo, as.list(data), call)
  n <- nrow(data)
  if (is.logical(value) && length(value) %in% c(1L, n)) {
    return(which(rep_len(value, n)))
  }
  if (is.numeric(value)) {
    .check_line_numbers(value, n, "row", call)
    return(unique(as.integer(value)))
  }
  cli::cli_abort(
    c(
      "{.arg rows} must be a condition or row numbers.",
      "x" = if (is.logical(value)) {
        "The condition gave {length(value)} value{?s} for {n} row{?s}."
      } else {
        "You supplied {.obj_type_friendly {value}}."
      },
      "i" = "For example {.code rows = row_type == \"soc\"} or {.code rows = 1:3}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_line_numbers <- function(value, n, what, call) {
  if (!is.numeric(value) || length(value) == 0L || anyNA(value)) {
    cli::cli_abort(
      c(
        "{.arg rows} must give at least one {what} by number.",
        "x" = "You supplied {.obj_type_friendly {value}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  bad <- value[value < 1 | value > n | value != trunc(value)]
  if (length(bad) > 0L) {
    cli::cli_abort(
      c(
        "{.arg rows} asks for {what}{?s} {.val {bad}}.",
        "i" = if (is.finite(n)) {
          "There {cli::qty(n)}{?is/are} {n}."
        } else {
          "Use whole numbers from 1."
        }
      ),
      class = "tabular_error_input",
      call = call
    )
  }
}

# ---------------------------------------------------------------------
# Properties
# ---------------------------------------------------------------------

.bad_prop <- function(arg, must, value, call) {
  cli::cli_abort(
    c(
      "{.arg {arg}} must be {must}.",
      "x" = if (is.atomic(value) && length(value) == 1L) {
        "You supplied {.val {value}}."
      } else {
        "You supplied {.obj_type_friendly {value}}."
      }
    ),
    class = "tabular_error_input",
    call = call
  )
}

# Check what the caller typed and translate it to a style_node.
.props_to_node <- function(props, part, call) {
  is_number <- function(v) is.numeric(v) && length(v) == 1L && is.finite(v)
  is_string <- function(v) {
    is.character(v) && length(v) == 1L && !is.na(v) && nzchar(v)
  }
  aligns <- c(
    .align_anchor_values,
    if (part == "body") c("justify", "decimal")
  )
  out <- list()
  for (nm in names(props)) {
    v <- props[[nm]]
    if (nm %in% c("bold", "italic", "underline", "strike", "wrap")) {
      if (!is.logical(v) || length(v) != 1L || is.na(v)) {
        .bad_prop(nm, "TRUE or FALSE", v, call)
      }
    } else if (nm %in% c("color", "background", "highlight")) {
      if (!is_string(v)) {
        .bad_prop(nm, "one colour", v, call)
      }
      v <- .as_hex(v, call = call)
    } else if (nm == "font_family") {
      if (!is_string(v) || !.is_font_name(v)) {
        .bad_prop(nm, "one font name", v, call)
      }
    } else if (nm %in% c("font_size", "line_height", "row_height")) {
      if (!is_number(v) || v <= 0) {
        .bad_prop(nm, "one number greater than 0", v, call)
      }
    } else if (nm %in% c("blank_above", "blank_below")) {
      if (!is_number(v) || v < 0 || v != trunc(v)) {
        .bad_prop(nm, "a whole number, 0 or more", v, call)
      }
      v <- as.integer(v)
    } else if (nm == "rotate") {
      if (!is_number(v) || !v %in% c(0, 90, 270)) {
        .bad_prop(nm, "0, 90 or 270", v, call)
      }
    } else if (nm == "valign") {
      if (!is_string(v) || !v %in% .valign_values) {
        .bad_prop(
          nm,
          cli::format_inline("one of {.val {(.valign_values)}}"),
          v,
          call
        )
      }
    } else if (nm == "align") {
      if (!is_string(v) || !v %in% aligns) {
        .bad_prop(nm, cli::format_inline("one of {.val {aligns}}"), v, call)
      }
      nm <- if (v == "decimal") "decimal" else "halign"
      v <- if (v == "decimal") TRUE else v
    } else {
      next
    }
    out[[nm]] <- v
  }
  out <- c(
    out,
    .padding_props(props$padding, call),
    .border_node_props(props, call)
  )
  do.call(style_node, out)
}

.padding_props <- function(v, call) {
  if (is.null(v)) {
    return(list())
  }
  sides <- c("top", "right", "bottom", "left")
  ok <- is.numeric(v) &&
    length(v) > 0L &&
    all(is.finite(v) & v >= 0) &&
    (if (is.null(names(v))) {
      length(v) == 1L
    } else {
      all(names(v) %in% sides) && !anyDuplicated(names(v))
    })
  if (!ok) {
    .bad_prop(
      "padding",
      cli::format_inline(
        "one number of points, or a vector named by {.val {sides}}"
      ),
      v,
      call
    )
  }
  if (is.null(names(v))) {
    v <- stats::setNames(rep(v, 4L), sides)
  }
  stats::setNames(as.list(v), paste0("padding_", names(v)))
}

.border_node_props <- function(props, call) {
  out <- list()
  for (nm in .border_props) {
    arg <- if (is.null(props[[nm]])) "border" else nm
    v <- props[[arg]]
    if (is.null(v)) {
      next
    }
    if (identical(v, "none")) {
      v <- list(style = "none", width = 0, color = NA_character_)
    } else if (!is_brdr(v)) {
      .bad_prop(
        arg,
        cli::format_inline("a {.fn brdr} or {.val none}"),
        v,
        call
      )
    }
    out[paste0(nm, c("_style", "_width", "_color"))] <-
      unclass(v)[c("style", "width", "color")]
  }
  out
}

# Every style_node field a layer can set, in one place for the engine.
.style_node_fields <- c(
  .text_props,
  paste0("padding_", c("top", "right", "bottom", "left")),
  "blank_above",
  "blank_below",
  "halign",
  "valign",
  "wrap",
  "line_height",
  "row_height",
  "rotate",
  paste0(
    "border_",
    rep(c("top", "bottom", "left", "right"), each = 3L),
    c("_style", "_width", "_color")
  )
)
