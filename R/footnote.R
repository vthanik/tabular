# footnote.R: the `footnote()` verb.
#
# A call stores its text, an optional symbol and a location; the marker is
# assigned when the table is rendered, in reading order
# (R/engine_footnotes.R). A note without a target is a plain line and joins
# `spec@footnotes`.

#' Add a footnote and mark what it belongs to
#'
#' Write the note once and say what it explains. The marker is assigned
#' when the table is rendered, placed as a superscript, and repeated in
#' front of the note under the table, so the two always agree.
#'
#' @details
#' **What gets the mark.**
#'
#' | You give | What is marked |
#' |---|---|
#' | only `text` | nothing: a plain line under the table |
#' | `cols` | the column header |
#' | `rows` | the first visible column of those rows |
#' | `rows` and `cols` | those cells |
#' | `part` | a header or spanner, a group heading, a subgroup banner, a title |
#'
#' `cols` alone means the header here, while in [`style()`] it means the
#' body cells: a note about a column is written on its header.
#'
#' **Markers.** Letters by default, in reading order; `preset(
#' footnote_markers = )` switches to numbers or symbols. Two notes with the
#' same text share one marker and one line.
#'
#' **Order under the table.** Plain lines come first, marked notes follow.
#'
#' @param .spec *The table to annotate.* `<tabular_spec>: required`.
#'
#' @param text *The note.* `<character(1)> | text_md() | text_html(): required`.
#'
#' @param rows *Which rows to mark.* `<condition | integer>`. A condition
#'   on the data or row numbers of the input data, as in [`style()`]. With
#'   `part = "spanner"`, the label of a spanner or its level, where 1 is
#'   just above the column labels. With `part = "title"`, line
#'   numbers; the last line by default.
#'
#' @param cols *Which columns to mark.* `<tidy selection>`. Bare names,
#'   `a:b`, `c(a, b)`, `-a` or a character vector.
#'
#' @param part *What to mark when it is not a cell or a column header.*
#'   `<character(1)> | NULL: default NULL`. One of `"body"`, `"header"`,
#'   `"spanner"`, `"group"`, `"subgroup"`, `"title"`.
#'
#' @param symbol *A marker of your own.* `<character(1)> | NULL`. The
#'   automatic markers skip it.
#'
#' @return *The updated table.* Continue with [`style()`], [`paginate()`]
#'   or [`emit()`].
#'
#' @examples
#' # ---- Example 1: A note on a column header and a plain line ----
#' #
#' # `cols` alone marks the header of the Total column. The second note
#' # has no target, so it is printed without a marker.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' ae <- tabular(cdisc_saf_aesocpt, titles = "Adverse Events") |>
#'   define_cols(
#'     label = c(
#'       term = "SOC / PT",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(term, indent = "indent_level") |>
#'   define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
#'   define_cols(placebo:Total, big_n = n, align = "decimal")
#' ae |>
#'   footnote("All subjects who took study drug.", cols = Total) |>
#'   footnote("Subjects are counted once per term.")
#'
#' # ---- Example 2: Notes on rows and on a spanner ----
#' #
#' # The condition marks the first visible column of every frequent term.
#' # `part = "spanner"` with a label reaches the spanner.
#' ae |>
#'   spanners("Xanomeline" = c("drug_50", "drug_100")) |>
#'   footnote(
#'     text_md("Events of *any* severity."),
#'     rows = row_type == "pt" & n_total >= 30
#'   ) |>
#'   footnote("Transdermal patch.", rows = "Xanomeline", part = "spanner")
#'
#' @seealso
#' **Plain lines for the whole table:** the `footnotes` argument of
#' [`tabular()`].
#'
#' **Choosing rows and columns:** [`style()`].
#'
#' **Inline markup:** [`text_md()`], [`text_html()`].
#'
#' @export
footnote <- function(
  .spec,
  text,
  rows,
  cols,
  part = NULL,
  symbol = NULL
) {
  call <- rlang::caller_env()
  check_tabular_spec(.spec, call = call)
  .check_inline_input(text, arg = "text", call = call)
  text <- .fill_text(text, call = call)
  .check_fn_symbol(symbol, call)

  rows <- rlang::enquo(rows)
  cols <- rlang::enquo(cols)
  given <- !c(
    rlang::quo_is_missing(rows) || rlang::quo_is_null(rows),
    rlang::quo_is_missing(cols) || rlang::quo_is_null(cols)
  )
  if (is.null(part) && !any(given)) {
    if (!is.null(symbol)) {
      cli::cli_abort(
        c(
          "A note with a {.arg symbol} needs something to mark.",
          "i" = "Add {.arg rows}, {.arg cols} or {.arg part}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(S7::set_props(.spec, footnotes = c(.spec@footnotes, text)))
  }
  part <- if (is.null(part)) {
    if (given[[1L]]) "body" else "header"
  } else {
    .check_part(
      part,
      c("body", "header", "spanner", "group", "subgroup", "title"),
      call
    )
  }
  if (part %in% c("body", "header", "spanner") && !any(given)) {
    cli::cli_abort(
      "Say which {part} cells to mark with {.arg rows} or {.arg cols}.",
      class = "tabular_error_input",
      call = call
    )
  }

  location <- .part_location(.spec, part, rows, cols, call)
  .check_fn_pairs(text, symbol, .spec@footnote_refs, call)
  ref <- list(text = text, symbol = symbol, location = location)
  S7::set_props(.spec, footnote_refs = c(.spec@footnote_refs, list(ref)))
}

.check_fn_symbol <- function(symbol, call) {
  if (is.null(symbol)) {
    return()
  }
  if (
    !is.character(symbol) ||
      length(symbol) != 1L ||
      is.na(symbol) ||
      !nzchar(symbol)
  ) {
    cli::cli_abort(
      "{.arg symbol} must be one non-empty string or {.code NULL}.",
      class = "tabular_error_input",
      call = call
    )
  }
}

# One symbol belongs to one text, and one text to one symbol.
.check_fn_pairs <- function(text, symbol, refs, call) {
  if (is.null(symbol)) {
    return()
  }
  for (ref in refs) {
    same_text <- identical(as.character(ref$text), as.character(text))
    same_symbol <- identical(ref$symbol, symbol)
    if (!is.null(ref$symbol) && same_text != same_symbol) {
      cli::cli_abort(
        c(
          if (same_text) {
            "This note already has the symbol {.val {ref$symbol}}."
          } else {
            "Symbol {.val {symbol}} already marks another note."
          },
          "i" = "Use one symbol per note."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
  }
}
