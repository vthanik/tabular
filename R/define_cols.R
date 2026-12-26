# define_cols.R — how columns look: choose columns, then set properties.

#' Set how columns look
#'
#' Choose columns, then set their properties: label, alignment, width,
#' number format, visibility and more. Call `define_cols()` as often as you like;
#' a later call changes only the properties it names.
#'
#' @details
#'
#' **One value or one per column.** A single value applies to every column
#' chosen. A named vector sets a value per column, with or without `.cols`:
#' `label = c(placebo = "Placebo", Total = "Total")`.
#'
#' **Column order follows the data.** `define_cols()` never moves a column.
#' Reorder the data before [`tabular()`].
#'
#' @param .spec *The table to change.* `<tabular_spec>: required`.
#'
#' @param .cols *Which columns.* `<columns>`: default all. Bare names, a
#'   range `a:d`, `c(a, b)`, `-a` for all but `a`, or a character vector.
#'   A column of the data wins over a variable of the same name.
#'
#'   **Tip:** a selection you use often can sit in a variable:
#'   `arms <- c("placebo", "Total")`, then `define_cols(arms, ...)`. In a
#'   function of your own that takes bare names, pass them on with
#'   `{{ columns }}`.
#'
#' @param ... *Leave this empty.* To choose several columns, wrap them in
#'   `c()`: `define_cols(spec, c(placebo, drug_50), align = "center")`. If you
#'   forget the `c()`, the extra column lands here and you get an error that
#'   shows the fix.
#'
#' @param label *Text of the column header.* `<character>`. Use `\n` for a
#'   line break, [`text_md()`] or [`text_html()`] for formatting. A column without a
#'   label shows its name.
#'
#'   **Restriction:** one plain label for several columns is an error; use
#'   a named vector.
#'
#' @param align *Horizontal alignment of the cells and the header.*
#'   `<character>`. One of:
#'
#'   * `"left"`, `"center"`, `"right"`
#'   * `"decimal"`: numbers line up on their decimal marks.
#'
#' @param width *Column width.* `<character | numeric>`. `"auto"` measures
#'   the text (the default). A number is inches; a string has a unit
#'   (`"2.5cm"`) or is a share of the page (`"20%"`).
#'
#' @param format *How values become text.* `<character | function>`. A
#'   `sprintf()` template such as `"%.1f"`, or a function that takes the
#'   whole column and returns text. Use a named list to give several
#'   columns their own function.
#'
#' @param visible *Print the column?* `<logical>`. A hidden column can
#'   still sort, group, indent or pick rows.
#'
#' @param na_text *Text for missing values.* `<character>`. Wins over
#'   `preset(na_text = )`.
#'
#' @param indent *Indent of the cells.* `<numeric | character>`. A number
#'   of levels, or the name of a column that holds the level of each row.
#'   That column is hidden unless you set `visible = TRUE` on it.
#'
#'   **Interaction:** rows under a [`row_groups()`] heading are already
#'   indented; `indent` on that column replaces that.
#'
#' @param big_n *Number of subjects to print under the label.*
#'   `<numeric> | FALSE`. A vector named by column adds a line such as
#'   `N=86` to each of those headers. Leave it out for no such line;
#'   `FALSE` takes away one that an earlier call added.
#'
#'   **Tip:** for `(N=86)`, set `preset(big_n_fmt = "(N={n})")`, or
#'   [`set_preset()`] for every table.
#'
#' @return *A `tabular_spec`.* Pipe it into the next verb, or [`emit()`]
#'   it.
#'
#' @examples
#' # ---- Example 1: Demographics with N in the header ----
#' #
#' # The arm labels go in as one named vector, and `big_n` adds the "N="
#' # line from the numbers in `cdisc_saf_n`.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#'
#' tabular(
#'   cdisc_saf_demo,
#'   titles = c("Table 14.1.1", "Demographics", "Safety Population")
#' ) |>
#'   define_cols(label = c(
#'     variable = "",
#'     stat_label = "",
#'     placebo = "Placebo",
#'     drug_50 = "Drug 50",
#'     drug_100 = "Drug 100"
#'   )) |>
#'   define_cols(placebo:Total, align = "decimal", big_n = n) |>
#'   row_groups(by = "variable")
#'
#' # ---- Example 2: Adverse events with an indent column ----
#' #
#' # `indent_level` says how deep each row sits, and helper columns that
#' # only sort or pick rows are hidden.
#' tabular(
#'   cdisc_saf_aesocpt,
#'   titles = c("Table 14.3.1", "Adverse Events by SOC and PT")
#' ) |>
#'   define_cols(term, label = "SOC / PT", indent = "indent_level") |>
#'   define_cols(placebo:Total, align = "decimal", big_n = n) |>
#'   define_cols(c(soc, row_type, soc_n, n_total), visible = FALSE) |>
#'   style(rows = row_type == "soc", bold = TRUE)
#'
#' @seealso
#' **Around the columns:** [`spanners()`] for spanning headers,
#' [`row_groups()`] for group headings.
#'
#' **Single cells:** [`style()`].
#'
#' @export
define_cols <- function(
  .spec,
  .cols,
  ...,
  label = NULL,
  align = NULL,
  width = NULL,
  format = NULL,
  visible = NULL,
  na_text = NULL,
  indent = NULL,
  big_n = NULL
) {
  call <- rlang::caller_env()
  check_tabular_spec(.spec, call = call)
  .check_not_imported(.spec, "define_cols", call)
  data_names <- names(.spec@data)
  .cols_check_dots(rlang::enquos(...), data_names, call = call)
  chosen <- .select_cols(rlang::enquo(.cols), data_names, ".cols", call)

  if (is.character(label)) {
    label <- .own_marker(label)
  }
  if (!is.null(label) && is.null(names(label))) {
    if (is.null(chosen)) {
      cli::cli_abort(
        c(
          "{.arg label} needs to know its column.",
          "i" = "Name the column first, as in {.code define_cols(age, label = \"Age\")}, or name the labels, as in {.code label = c(age = \"Age\")}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    if (length(chosen) > 1L) {
      cli::cli_abort(
        c(
          "One {.arg label} cannot serve {length(chosen)} columns.",
          "i" = "Name the labels, as in {.code label = c({chosen[[1L]]} = \"...\", {chosen[[2L]]} = \"...\")}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
  }

  given <- list(
    label = label,
    align = align,
    width = width,
    format = format,
    visible = visible,
    na_text = na_text,
    indent = indent,
    big_n = big_n
  )
  check <- list(
    label = \(x) .check_col_label(x, call = call),
    align = \(x) .check_col_align(x, call = call),
    width = \(x) .check_col_width(x, call = call),
    format = \(x) .check_col_format(x, call = call),
    visible = \(x) .check_col_visible(x, call = call),
    na_text = \(x) .check_col_na_text(x, call = call),
    indent = \(x) .check_col_indent(x, call = call),
    big_n = \(x) .check_col_big_n(x, call = call)
  )
  new_cols <- .spec@cols
  for (prop in names(given)) {
    values <- .cols_spread(given[[prop]], chosen, data_names, prop, call)
    for (nm in names(values)) {
      value <- check[[prop]](values[[nm]])
      if (prop == "label") {
        value <- .fill_text(value, call = call)
        attributes(value) <- NULL
      }
      set <- stats::setNames(list(value), prop)
      if (prop == "width") {
        # The HTML writer reads the width as the user wrote it.
        set$width_user <- value
      }
      old <- new_cols[[nm]] %||% .col_spec_class(name = nm)
      new_cols[[nm]] <- do.call(S7::set_props, c(list(old), set))
    }
  }
  S7::set_props(.spec, cols = new_cols)
}

# ---------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------

# Nothing belongs in `...`: say what the user most likely meant.
.cols_check_dots <- function(dots, data_names, call) {
  if (length(dots) == 0L) {
    return(invisible())
  }
  nms <- names(dots)
  old <- intersect(nms, data_names)
  shown <- vapply(dots, rlang::quo_text, "")
  hint <- if (length(old) > 0L) {
    "Name the column first, then its settings: {.code define_cols({old[[1L]]}, label = \"...\", align = \"...\")}."
  } else if (all(!nzchar(nms))) {
    "Put several columns in one {.fn c}, as in {.code define_cols(c(a, b), ...)}."
  } else {
    "The settings are {.arg label}, {.arg align}, {.arg width}, {.arg format}, {.arg visible}, {.arg na_text}, {.arg indent} and {.arg big_n}."
  }
  shown <- ifelse(nzchar(nms), nms, shown)
  cli::cli_abort(
    c("{.fn define_cols} cannot use {.arg {shown}}.", "i" = hint),
    class = "tabular_error_input",
    call = call
  )
}

# One value per column: a list named by column. `chosen` is NULL when the
# user chose none, which means all.
.cols_spread <- function(value, chosen, data_names, arg, call) {
  if (is.null(value)) {
    return(NULL)
  }
  if (is.function(value)) {
    value <- list(value)
  }
  nms <- names(value)
  if (is.null(nms)) {
    if (length(value) != 1L) {
      cli::cli_abort(
        c(
          "{.arg {arg}} must be one value, or a vector named by column.",
          "x" = "You supplied {length(value)} values without names."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    to <- chosen %||% data_names
    return(stats::setNames(rep(list(value[[1L]]), length(to)), to))
  }
  if (anyNA(nms) || !all(nzchar(nms)) || anyDuplicated(nms)) {
    cli::cli_abort(
      "Every value of {.arg {arg}} needs the name of its own column.",
      class = "tabular_error_input",
      call = call
    )
  }
  unknown <- setdiff(nms, data_names)
  if (length(unknown) > 0L) {
    .select_abort_unknown(unknown, data_names, arg, call)
  }
  outside <- if (!is.null(chosen)) setdiff(nms, chosen)
  if (length(outside) > 0L) {
    cli::cli_abort(
      c(
        "{.arg {arg}} names {.val {outside}}, which {.arg .cols} does not choose.",
        "i" = "Add {cli::qty(outside)}{?it/them} to {.arg .cols}, or leave {.arg .cols} out."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  as.list(value)
}

.check_col_big_n <- function(x, call) {
  if (isFALSE(x)) {
    return(NA_character_)
  }
  # Text is a number already formatted, such as "1,000".
  number <- is.numeric(x) || (is.character(x) && grepl("^[0-9][0-9., ]*$", x))
  if (length(x) == 1L && !is.na(x) && number) {
    if (is.numeric(x)) {
      x <- format(x[[1L]], digits = 15L, scientific = FALSE)
    }
    return(as.character(x))
  }
  cli::cli_abort(
    c(
      "{.arg big_n} must hold one number per column, or {.code FALSE} for none.",
      "x" = "You supplied {.obj_type_friendly {x}}.",
      "i" = "Set how it prints with {.code preset(big_n_fmt = \"(N={{n}})\")}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

# Validate the `indent` argument. Two modes by type:
#   * numeric scalar N >= 0 (whole number) — fixed depth on every row;
#   * character(1) non-empty — column name to look up at resolve time.
# `NA` / `NULL` (default) mean "no indent". Length != 1, fractional or
# negative counts, non-finite, empty strings, and other types are hard
# errors, since each would silently mis-route at resolve time.
.check_col_indent <- function(x, call) {
  if (is.null(x)) {
    return(NA)
  }
  if (length(x) != 1L) {
    cli::cli_abort(
      c(
        "Bad {.arg indent}.",
        "x" = "Must be length 1, a count or a column name.",
        "i" = "Got {.obj_type_friendly {x}} of length {length(x)}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  if (is.na(x)) {
    return(NA)
  }
  if (is.numeric(x)) {
    if (!is.finite(x) || x < 0 || x != as.integer(x)) {
      cli::cli_abort(
        c(
          "Bad {.arg indent}.",
          "x" = "A numeric {.arg indent} must be a non-negative whole number."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(as.integer(x))
  }
  if (is.character(x)) {
    if (!nzchar(x)) {
      cli::cli_abort(
        c(
          "Bad {.arg indent}.",
          "x" = "Empty string is not a valid column name; use {.code NA} to clear."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(x)
  }
  cli::cli_abort(
    c(
      "Bad {.arg indent}.",
      "x" = "Must be a non-negative count, a column name, or {.code NA}.",
      "i" = "Got {.obj_type_friendly {x}}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_col_align <- function(x, call) {
  if (is.null(x)) {
    return(NA_character_)
  }
  if (
    is.character(x) &&
      length(x) == 1L &&
      !is.na(x) &&
      x %in% .align_values
  ) {
    return(x)
  }
  cli::cli_abort(
    c(
      "{.arg align} must be one of {.val {(.align_values)}} or {.code NULL}.",
      "x" = "You supplied {.obj_type_friendly {x}}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_col_label <- function(x, call) {
  if (is.character(x) && length(x) == 1L) {
    return(invisible(x))
  }
  cli::cli_abort(
    c(
      "{.arg label} must be a single character string (NA allowed).",
      "x" = "You supplied {.obj_type_friendly {x}} of length {length(x)}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_col_visible <- function(x, call) {
  # NA / NULL is the "unset" merge sentinel (resolved to TRUE at engine
  # finalize). TRUE / FALSE are explicit and mergeable.
  if (is.null(x) || (is.logical(x) && length(x) == 1L)) {
    return(if (is.null(x)) NA else x)
  }
  cli::cli_abort(
    c(
      "{.arg visible} must be a single logical (TRUE / FALSE / NA).",
      "x" = "You supplied {.obj_type_friendly {x}} of length {length(x)}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_col_width <- function(x, call) {
  # The "auto" sentinel is the default. Engine resolves it at
  # render time via .compute_col_width() / .distribute_widths().
  if (identical(x, "auto")) {
    return(invisible(x))
  }
  # NA / NULL: rejected. Pre-v0.1.0 these meant "defer to backend
  # auto-fit", which is what "auto" now does consistently.
  if (is.null(x) || (length(x) == 1L && is.na(x))) {
    cli::cli_abort(
      c(
        "{.arg width} cannot be {.code NA} or {.code NULL}.",
        "i" = "Use {.val auto} (default) for engine-measured width.",
        "i" = "Use a numeric like {.code 2.5} or a dim string like {.val 2.5in} to pin."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  # Delegate to the units parser so error semantics match
  # `preset(margins = ...)`. Numeric (inches), character with
  # TeX unit suffix (in/cm/mm/pt/pc), or percent are all accepted.
  parsed <- tryCatch(
    .parse_dim(x, allow_percent = TRUE, call = call),
    tabular_error_input = function(e) e
  )
  if (inherits(parsed, "tabular_error_input")) {
    cli::cli_abort(
      c(
        "{.arg width} is not a valid dimension.",
        "i" = conditionMessage(parsed)
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  # Column widths must be strictly positive — a zero-width column
  # is nonsensical (use `visible = FALSE` to hide instead).
  if (parsed$value <= 0) {
    cli::cli_abort(
      c(
        "{.arg width} must be positive when set.",
        "i" = "Use {.code visible = FALSE} to hide a column."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  invisible(x)
}

.check_col_na_text <- function(x, call) {
  # NA_character_ is the "inherit the preset na_text" sentinel; any other
  # length-1 string (including "") is an explicit override.
  if (is.character(x) && length(x) == 1L) {
    return(invisible(x))
  }
  cli::cli_abort(
    c(
      "{.arg na_text} must be a single character string or {.code NA} (length 1).",
      "x" = "You supplied {.obj_type_friendly {x}} of length {length(x)}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.check_col_format <- function(x, call) {
  if (is.null(x) || is.function(x)) {
    return(invisible(x))
  }
  if (is.character(x) && length(x) == 1L && !is.na(x)) {
    # Probe the sprintf template with a representative numeric so
    # malformed format strings fail at build time instead of at render.
    probe <- tryCatch(
      sprintf(x, 0),
      error = function(e) e,
      warning = function(w) w
    )
    if (inherits(probe, "condition")) {
      cli::cli_abort(
        c(
          "{.arg format} sprintf template is invalid.",
          "x" = "Test call {.code sprintf({.val {x}}, 0)} failed: {conditionMessage(probe)}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    return(invisible(x))
  }
  cli::cli_abort(
    c(
      "{.arg format} must be a sprintf string, a function, or {.code NULL}.",
      "x" = "You supplied {.obj_type_friendly {x}}."
    ),
    class = "tabular_error_input",
    call = call
  )
}

# Resolve the NA "unset" merge sentinels on a single col_spec to their
# concrete engine defaults. Idempotent: re-running is a no-op. Called at
# engine entry (`as_grid()` top, and inside `.cols_by_name()` for the
# synthesized defaults of unlisted columns) so EVERY downstream reader
# sees a concrete `visible` and never the NA sentinel — keeping output
# identical to the pre-sentinel defaults while making the field
# mergeable. See aaa_class.R property comments.
.finalize_col_spec <- function(cs, big_n_fmt = NA_character_) {
  if (!is_col_spec(cs)) {
    return(cs)
  }
  if (length(cs@visible) != 1L || is.na(cs@visible)) {
    cs <- S7::set_props(cs, visible = TRUE)
  }
  if (!is.na(cs@big_n)) {
    label <- if (is.na(cs@label)) cs@name else cs@label
    fmt <- if (is.na(big_n_fmt)) "N={n}" else big_n_fmt
    line <- sub("{n}", cs@big_n, fmt, fixed = TRUE)
    label <- .append_line(label, line)
    cs <- S7::set_props(cs, label = label, big_n = NA_character_)
  }
  cs
}

# TRUE for one text with `{n}` once and no other brace.
.is_big_n_fmt <- function(x) {
  rest <- sub("{n}", "", x, fixed = TRUE)
  !identical(rest, x) && !grepl("[{}]", rest)
}

# Add one line below a label. Markdown and HTML need their own break.
.append_line <- function(label, line) {
  if (!nzchar(label)) {
    return(line)
  }
  marked <- .strip_inline_marker(label) != label
  paste0(label, if (marked) "<br>" else "\n", line)
}

# Map `.finalize_col_spec()` over a named list of col_specs, preserving
# names. Non-col_spec entries pass through untouched.
.finalize_col_specs <- function(cols, big_n_fmt = NA_character_) {
  if (length(cols) == 0L) {
    return(cols)
  }
  out <- lapply(cols, .finalize_col_spec, big_n_fmt = big_n_fmt)
  names(out) <- names(cols)
  out
}
