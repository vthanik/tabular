# engine_format.R — resolve-engine phase that converts a
# tabular_spec's data + string slots into formatted text + parsed
# inline_ast. Runs after engine_sort (which finalizes row order) and
# before engine_decimal (which space-pads decimal-aligned columns).
# The output is the canonical hand-off to the backend layer:
#
#   cells_text       : character matrix, one cell per (row, col), as
#                      the plain text a reader sees (no markup).
#                      NA values substituted with the column's
#                      `na_text`; non-NA values run through
#                      `col_spec@format` (sprintf string, unary
#                      function, or pass-through).
#   cells_ast        : list-matrix of `inline_ast`, one per cell.
#                      Every cell text is parsed via
#                      `.parse_inline()` so cell-level text_md() / text_html()
#                      content surfaces as structured runs.
#   titles_ast       : list of `inline_ast`, one per title line.
#                      Empty list when spec carries no titles.
#   footnotes_ast    : list of `inline_ast`, one per footnote line.
#   col_labels_ast   : named list of `inline_ast`, one per data
#                      column. Source = col_spec@label (or column
#                      name when label is NA / not set).
#
# Pure function. No I/O. The output is consumed by engine_decimal
# (which only needs `cells_text` + the cols list) and by the
# emit / backend layer (which consumes everything).
#
# Format semantics:
#   - When `col_spec@format` is a sprintf template, it is applied
#     to non-NA cells via `sprintf(format, value)`. Templates were
#     validated by `define_cols()` with a sample probe,
#     so a downstream mismatch (e.g. `%d` applied to a float) is
#     surfaced as `tabular_error_runtime`.
#   - When `col_spec@format` is a unary function, it is applied
#     once to the column's non-NA values. The function must return
#     a vector of the same length as its input; any other length is
#     a runtime error.
#   - When `col_spec@format` is NULL, the cell value is coerced to
#     character (`.as_text()`: whole numbers are written out).
#
# NA handling:
#   - NAs are detected via `is.na(value)` BEFORE format application
#     so the format step never sees NA. Each NA cell is replaced
#     with `col_spec@na_text` (default "" empty string).
#
# Inline-format parsing:
#   - Every formatted string is run through `.parse_inline()` to
#     produce an `inline_ast`. Plain strings parse to a trivial
#     single-run AST; cells / titles / footnotes / labels that were
#     constructed via `text_md()` or `text_html()` parse to the typed run
#     list. Backends consume the AST directly.

# ---------------------------------------------------------------------
# Public entry — engine_format
# ---------------------------------------------------------------------

#' Apply column formats, substitute NA tokens, and parse inline ASTs
#'
#' Pure function. Called by the resolve engine after `engine_sort()`
#' (so the row order is final) and before `engine_decimal()` (which
#' aligns decimal columns on the already-formatted text). Returns a
#' named list of resolved artifacts that the emit / backend layer
#' consumes directly.
#'
#' @param spec A `tabular_spec`.
#' @return A named list with five entries:
#'   * `cells_text` — character matrix (`nrow(spec@data)` rows,
#'     `ncol(spec@data)` cols).
#'   * `cells_ast` — list-matrix of `inline_ast` with the same
#'     shape as `cells_text`.
#'   * `titles_ast` — list of `inline_ast`, one per title line.
#'   * `footnotes_ast` — list of `inline_ast`, one per footnote
#'     line.
#'   * `col_labels_ast` — named list of `inline_ast`, one per data
#'     column.
#' @keywords internal
#' @noRd
engine_format <- function(spec) {
  if (.is_imported(spec)) {
    own <- spec@imported
    return(list(
      cells_text = as.matrix(spec@data),
      cells_ast = own$cells_ast,
      titles_ast = own$titles_ast,
      footnotes_ast = own$footnotes_ast,
      col_labels_ast = own$labels_ast
    ))
  }
  data <- spec@data
  call <- rlang::caller_env()

  col_names <- names(data)
  cols <- .cols_by_name(spec@cols, col_names)

  # The effective preset's `na_text` is the table-wide default NA token;
  # a column's own `define_cols(na_text =)` overrides it. `.format_one_column`
  # falls back to this when the column leaves `na_text` at its "" default.
  eff_preset <- .effective_preset(spec)
  preset_na <- if (is_preset_spec(eff_preset)) eff_preset@na_text else ""

  cells_text <- .format_cells(data, cols, preset_na = preset_na, call = call)
  cells_ast <- .parse_cells_ast(cells_text, call = call)
  # From here on `cells_text` is what a reader sees, so widths, decimals
  # and the QC file never count markup.
  marked <- which(.strip_inline_marker(cells_text) != cells_text)
  cells_text[marked] <- vapply(
    cells_ast[marked],
    .ast_flatten_text,
    character(1L)
  )

  titles_ast <- .parse_string_vec(spec@titles, call = call)
  footnotes_ast <- .parse_string_vec(spec@footnotes, call = call)
  col_labels_ast <- .parse_col_labels(cols, col_names, call = call)

  list(
    cells_text = cells_text,
    cells_ast = cells_ast,
    titles_ast = titles_ast,
    footnotes_ast = footnotes_ast,
    col_labels_ast = col_labels_ast
  )
}

# ---------------------------------------------------------------------
# Cell formatting
# ---------------------------------------------------------------------

# Build a name-keyed list of col_spec entries covering every data
# column. Columns the user did not declare via `define_cols()` get a default
# `col_spec()`. The internal `name` field of each spec is stamped
# with the column name so error messages can reference it.
#
# Finalize boundary (B): the synthesized default column spec for an
# unlisted column carries the NA "unset" sentinels (visible /
# visible), which never pass through `as_grid()`'s
# spec@cols finalize (boundary A). Resolve every returned entry to
# concrete defaults here so downstream readers (engine_format /
# engine_group_display / col_width) never see NA. Idempotent on the
# already-finalized user specs.
.cols_by_name <- function(cols, col_names) {
  out <- vector("list", length(col_names))
  names(out) <- col_names
  for (nm in col_names) {
    cs <- cols[[nm]]
    if (is_col_spec(cs)) {
      out[[nm]] <- cs
    } else {
      out[[nm]] <- .col_spec_class()
    }
    if (is.na(out[[nm]]@name)) {
      out[[nm]] <- S7::set_props(out[[nm]], name = nm)
    }
    out[[nm]] <- .finalize_col_spec(out[[nm]])
  }
  out
}

# Apply per-column format + NA substitution. Returns a character
# matrix shaped like spec@data.
.format_cells <- function(data, cols, preset_na = "", call) {
  nrow_data <- nrow(data)
  ncol_data <- ncol(data)
  col_names <- names(data)

  mat <- matrix(
    character(1L),
    nrow = nrow_data,
    ncol = ncol_data,
    dimnames = list(NULL, col_names)
  )

  if (nrow_data == 0L) {
    return(mat)
  }

  for (j in seq_len(ncol_data)) {
    nm <- col_names[[j]]
    mat[, j] <- .format_one_column(
      values = data[[j]],
      cs = cols[[nm]],
      preset_na = preset_na,
      call = call
    )
  }
  mat
}

# Format one column. NA cells are substituted with `na_text` BEFORE
# the format step so neither sprintf nor the user-supplied function
# sees NA. Returns a character vector of length `length(values)`.
.format_one_column <- function(values, cs, preset_na = "", call) {
  n <- length(values)
  na_mask <- is.na(values)
  out <- character(n)
  # A column that leaves `na_text` at its NA default inherits the
  # table-wide preset NA token; any explicit per-column value (including
  # "" to force blank cells) wins over the preset.
  na_text <- if (!is.na(cs@na_text)) cs@na_text else preset_na

  if (all(na_mask)) {
    out[] <- na_text
    return(out)
  }

  fmt <- cs@format
  non_na <- !na_mask
  rendered <- .apply_format(
    values = values[non_na],
    format = fmt,
    col_name = cs@name,
    call = call
  )
  out[non_na] <- rendered
  out[na_mask] <- na_text
  .clean_text(out, cs@name)
}

# as.character(), with whole numbers written out: it gives "1e+05" for
# 100000. A double holds 15 digits, so longer numbers stay as they are.
.as_text <- function(x) {
  out <- as.character(x)
  if (is.double(x)) {
    short <- grepl("^-?[0-9.]+e[+](0[0-9]|1[0-4])$", out)
    out[short] <- sprintf("%.0f", as.numeric(out[short]))
  }
  out
}

# Characters that XML 1.0 does not allow. As bytes, so that text in a broken
# encoding passes; the mark of text_md() and text_html() in front is kept.
.not_xml <- "^\\x01[MH]\\x01(*SKIP)(*F)|[\\x01-\\x08\\x0e-\\x1f]|\\xef\\xbf[\\xbe\\xbf]"

# Text without control characters, which make a Word file that does not open.
# A vertical tab or a form feed is a line break of a spreadsheet or Word.
.clean_text <- function(x, column = NULL) {
  breaks <- grepl("[\\x0b\\x0c]", x, perl = TRUE, useBytes = TRUE)
  wrong <- grepl(.not_xml, x, perl = TRUE, useBytes = TRUE)
  if (!any(breaks | wrong)) {
    return(x)
  }
  hit <- which(breaks | wrong)
  text <- unclass(x)[hit]
  encoding <- Encoding(text)
  text <- gsub("[\\x0b\\x0c]", "\n", text, perl = TRUE, useBytes = TRUE)
  text <- gsub(.not_xml, "", text, perl = TRUE, useBytes = TRUE)
  Encoding(text) <- encoding
  x[hit] <- text
  if (any(wrong)) {
    .warn_removed(column)
  }
  x
}

# Once for each column, and once for all other text of a table.
.warn_removed <- function(column) {
  key <- paste(c("control characters", column), collapse = "\r")
  if (!is.null(.tabular_fidelity_seen[[key]])) {
    return(invisible())
  }
  assign(key, TRUE, envir = .tabular_fidelity_seen)
  cli::cli_warn(
    c(
      if (is.null(column)) {
        "Removed control characters from a title, label or note."
      } else {
        "Removed control characters from column {.val {column}}."
      },
      "i" = "They do not print, and Word cannot open a file that holds them."
    ),
    class = "tabular_warning_text"
  )
}

# Dispatch on the format argument: NULL -> .as_text, character
# (sprintf template) -> sprintf, function -> user fn. The col_spec
# construction validator already rejected everything that is not
# NULL / character(1) / function, so the function branch is the
# final fallback.
.apply_format <- function(values, format, col_name, call) {
  if (is.null(format)) {
    return(.as_text(values))
  }

  if (is.character(format)) {
    return(.apply_sprintf(values, format, col_name, call))
  }

  .apply_function(values, format, col_name, call)
}

# Apply a sprintf template. Wraps any error as tabular_error_runtime
# so the failure carries the offending column name.
.apply_sprintf <- function(values, template, col_name, call) {
  result <- tryCatch(
    sprintf(template, values),
    error = function(e) e
  )
  if (inherits(result, "condition")) {
    cli::cli_abort(
      c(
        "{.fn sprintf} failed for column {.val {col_name}}.",
        "x" = "Template {.val {template}} could not format the column.",
        "i" = "Underlying error: {conditionMessage(result)}."
      ),
      class = "tabular_error_runtime",
      call = call
    )
  }
  result
}

# Apply a user-supplied unary function. Validates that the result is
# the same length as the input and coerces to character. Failures
# during the call are wrapped as tabular_error_runtime.
.apply_function <- function(values, fn, col_name, call) {
  result <- tryCatch(fn(values), error = function(e) e)
  if (inherits(result, "condition")) {
    cli::cli_abort(
      c(
        "{.arg format} function failed for column {.val {col_name}}.",
        "x" = "Underlying error: {conditionMessage(result)}."
      ),
      class = "tabular_error_runtime",
      call = call
    )
  }
  if (length(result) != length(values)) {
    cli::cli_abort(
      c(
        "{.arg format} function for column {.val {col_name}} returned length {length(result)}, expected {length(values)}.",
        "i" = "The function must return a vector of the same length as its input."
      ),
      class = "tabular_error_runtime",
      call = call
    )
  }
  .as_text(result)
}

# ---------------------------------------------------------------------
# AST construction
# ---------------------------------------------------------------------

# Parse every cell into an `inline_ast`. Returns a list-matrix shaped
# like cells_text. Empty data returns an empty list-matrix with the
# right dimnames. Clinical tables repeat cell text heavily ("", "0",
# "0 (0.0)", stat labels), and ASTs are immutable once built, so parse
# each distinct string once and share the AST across its occurrences.
.parse_cells_ast <- function(cells_text, call) {
  strings <- as.character(cells_text)
  uniq <- unique(strings)
  parsed <- lapply(uniq, .parse_inline, call = call)
  asts <- parsed[match(strings, uniq)]
  dim(asts) <- dim(cells_text)
  dimnames(asts) <- dimnames(cells_text)
  asts
}

# Parse a character vector of strings into a list of `inline_ast`.
# Length-0 input returns an empty list.
.parse_string_vec <- function(x, call) {
  if (length(x) == 0L) {
    return(list())
  }
  lapply(seq_along(x), function(i) .parse_inline(x[[i]], call = call))
}

# Build the per-column label AST. Source: col_spec@label when set
# (non-NA), otherwise the column name itself. Output is a named list
# of inline_ast keyed by data column name.
.parse_col_labels <- function(cols, col_names, call) {
  out <- vector("list", length(col_names))
  names(out) <- col_names
  for (nm in col_names) {
    cs <- cols[[nm]]
    label <- cs@label
    text <- if (is.na(label)) nm else label
    out[[nm]] <- .parse_inline(text, call = call)
  }
  out
}
