# select.R — turn what a user writes for columns into column names.
#
# `define_cols()`, `style()` and `footnote()` share one small language: bare
# names, `a:b`, `c()`, `-a`, whole numbers, or anything that evaluates to
# a character vector. A column of the data wins over a variable of the
# same name.

# `quo` is the captured argument. Returns unique names in the order they
# were asked for, or NULL when the argument was left out.
.select_cols <- function(quo, data_names, arg, call) {
  if (rlang::quo_is_missing(quo) || rlang::quo_is_null(quo)) {
    return(NULL)
  }
  env <- rlang::quo_get_env(quo)
  at <- .select_walk(rlang::quo_get_expr(quo), env, data_names, arg, call)
  if (length(at) == 0L) {
    cli::cli_abort(
      c(
        "{.arg {arg}} selects no column.",
        "i" = "Columns of the data: {.val {data_names}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  data_names[unique(at)]
}

# Positions in `data_names` that `expr` stands for.
.select_walk <- function(expr, env, data_names, arg, call) {
  walk <- function(e) .select_walk(e, env, data_names, arg, call)
  if (rlang::is_symbol(expr)) {
    at <- match(as.character(expr), data_names)
    if (!is.na(at)) {
      return(at)
    }
    missing_name <- !exists(as.character(expr), envir = env)
    # An argument of the user's own function is only looked at here, so a bare
    # column name passed to it fails at this point.
    value <- tryCatch(
      get0(as.character(expr), envir = env, ifnotfound = NULL),
      error = function(e) {
        held <- paste0("{{ ", as.character(expr), " }}")
        cli::cli_abort(
          c(
            "{.arg {arg}} cannot read {.code {as.character(expr)}}.",
            "x" = "{conditionMessage(e)}",
            "i" = "To pass column names on from your own function, write {.code {held}}."
          ),
          class = "tabular_error_input",
          call = call
        )
      }
    )
    if (missing_name || is.function(value)) {
      .select_abort_unknown(as.character(expr), data_names, arg, call)
    }
    return(.select_value(value, data_names, arg, call))
  }
  if (rlang::is_quosure(expr)) {
    env <- rlang::quo_get_env(expr)
    return(walk(rlang::quo_get_expr(expr)))
  }
  if (rlang::is_call(expr, "(")) {
    return(walk(expr[[2L]]))
  }
  if (rlang::is_call(expr, c("-", "!"), n = 1L)) {
    return(setdiff(seq_along(data_names), walk(expr[[2L]])))
  }
  if (rlang::is_call(expr, ":", n = 2L)) {
    ends <- lapply(as.list(expr)[-1L], walk)
    if (all(lengths(ends) == 1L)) {
      return(seq(ends[[1L]], ends[[2L]]))
    }
  }
  if (rlang::is_call(expr, "c", ns = "")) {
    parts <- unname(as.list(expr)[-1L])
    out <- integer()
    for (k in seq_along(parts)) {
      part <- parts[[k]]
      if (rlang::is_call(part, c("-", "!"), n = 1L)) {
        # A leading `-a` starts from every column.
        from <- if (k == 1L) seq_along(data_names) else out
        out <- setdiff(from, walk(part[[2L]]))
      } else {
        out <- c(out, walk(part))
      }
    }
    return(out)
  }
  value <- if (is.call(expr)) eval(expr, env) else expr
  .select_value(value, data_names, arg, call)
}

# Names, whole numbers or one TRUE / FALSE per column.
.select_value <- function(value, data_names, arg, call) {
  n <- length(data_names)
  # As in `c("a", NULL)`: an optional column that is not wanted.
  if (is.null(value)) {
    return(integer())
  }
  if (is.character(value) || is.factor(value)) {
    at <- match(as.character(value), data_names)
    if (anyNA(at)) {
      .select_abort_unknown(
        as.character(value)[is.na(at)],
        data_names,
        arg,
        call
      )
    }
    return(at)
  }
  if (is.logical(value) && length(value) == n && !anyNA(value)) {
    return(which(value))
  }
  if (is.numeric(value) && !anyNA(value) && all(value == trunc(value))) {
    if (all(value >= 1 & value <= n)) {
      return(as.integer(value))
    }
    if (all(value <= -1 & value >= -n)) {
      return(seq_len(n)[as.integer(value)])
    }
    cli::cli_abort(
      c(
        "{.arg {arg}} is out of bounds.",
        "x" = "You asked for {.val {value}}; the data has {n} column{?s}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  cli::cli_abort(
    c(
      "{.arg {arg}} must select columns by name.",
      "x" = "You supplied {.obj_type_friendly {value}}.",
      "i" = "Write {.code a}, {.code c(a, b)}, {.code a:d}, {.code -a}, or a character vector."
    ),
    class = "tabular_error_input",
    call = call
  )
}

.select_abort_unknown <- function(names, data_names, arg, call) {
  cli::cli_abort(
    c(
      "{.val {names}} {?is not a column/are not columns} of the data.",
      "x" = "{.arg {arg}} can use: {.val {data_names}}.",
      "i" = "Make derived columns before {.fn tabular}."
    ),
    class = "tabular_error_input",
    call = call
  )
}
