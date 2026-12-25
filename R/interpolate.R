# interpolate.R -- fill `{name}` placeholders in typed text.
#
# Titles, notes, column labels, band labels and the empty-table message
# may hold `{name}`, `{name['key']}`, `{name[["key"]]}` or `{name$key}`.
# The value is looked up in the calling environment when the verb runs.
# Nothing is ever evaluated: a key is a quoted string, a number or
# another name, and anything else between braces is an error. Text that
# reaches a table from a file or an object therefore cannot run code.
#
# A doubled brace is a literal one. `md()` / `html()` text is already
# parsed and is left alone. Surfaces with their own token list (subgroup
# labels, page header and footer, footnote markers) do not come here.

.interp_name <- "[\\p{L}.][\\p{L}\\p{N}._]*|`[^`]+`"
.interp_key <- paste0(
  "'[^']*'|\"[^\"]*\"|[0-9]+|",
  .interp_name
)
# Groups: 1 name, 2 key in [ ], 3 key in [[ ]], 4 key after $.
.interp_placeholder <- paste0(
  "\\{\\s*(",
  .interp_name,
  ")\\s*(?:\\[\\s*(",
  .interp_key,
  ")\\s*\\]|\\[\\[\\s*(",
  .interp_key,
  ")\\s*\\]\\]|\\$(",
  .interp_name,
  "))?\\s*\\}"
)
.interp_token <- paste0(
  "(*UCP)\\{\\{|\\}\\}|",
  .interp_placeholder,
  "|[{}]"
)

# Guard for a scalar surface. Returns `x` unchanged when it is an md() /
# html() object or not a single string.
.interp_one <- function(x, env, call) {
  if (!is.character(x) || length(x) != 1L) {
    return(x)
  }
  .interpolate_vec(x, env = env, call = call)
}

# Fill every element of a character vector, keeping names and NAs.
.interpolate_vec <- function(x, env, call) {
  if (
    inherits(x, "from_markdown") ||
      inherits(x, "from_html") ||
      !is.character(x)
  ) {
    return(x)
  }
  for (i in which(grepl("[{}]", x))) {
    x[[i]] <- .interpolate(x[[i]], env = env, call = call)
  }
  x
}

.interpolate <- function(x, env, call) {
  x <- enc2utf8(x)
  at <- gregexpr(.interp_token, x, perl = TRUE)
  tokens <- regmatches(x, at)[[1L]]
  if (length(tokens) == 0L) {
    return(x)
  }
  filled <- vapply(
    tokens,
    function(token) {
      switch(
        token,
        "{{" = "{",
        "}}" = "}",
        "{" = ,
        "}" = .interp_abort_brace(x, call = call),
        .interp_lookup(token, env = env, call = call)
      )
    },
    character(1L)
  )
  regmatches(x, at) <- list(unname(filled))
  x
}

# The names a string looks up, keys included. Used to see whether a label
# needs its column's name; text with a stray brace returns what it has.
.interp_vars <- function(x) {
  tokens <- regmatches(x, gregexpr(.interp_token, x, perl = TRUE))[[1L]]
  parts <- lapply(tokens[nchar(tokens) > 2L], .interp_parts)
  unlist(lapply(parts, function(p) {
    c(p$name, if (!is.null(p$key) && !p$constant) p$key)
  }))
}

# Split one placeholder into its name and, when it has one, its key.
.interp_parts <- function(token) {
  m <- regmatches(
    token,
    regexec(paste0("(*UCP)^", .interp_placeholder, "$"), token, perl = TRUE)
  )[[1L]]
  bare <- function(s) gsub("^`|`$", "", s)
  key <- c(m[3:4][nzchar(m[3:4])], NA)[[1L]]
  if (nzchar(m[[5L]])) {
    return(list(name = bare(m[[2L]]), key = bare(m[[5L]]), constant = TRUE))
  }
  if (is.na(key)) {
    return(list(name = bare(m[[2L]])))
  }
  if (grepl("^['\"]", key)) {
    key <- substr(key, 2L, nchar(key) - 1L)
    return(list(name = bare(m[[2L]]), key = key, constant = TRUE))
  }
  if (grepl("^[0-9]+$", key)) {
    return(list(name = bare(m[[2L]]), key = as.integer(key), constant = TRUE))
  }
  list(name = bare(m[[2L]]), key = bare(key), constant = FALSE)
}

.interp_lookup <- function(token, env, call) {
  p <- .interp_parts(token)
  value <- .interp_get(p$name, token, env = env, call = call)
  if (!is.null(p$key)) {
    key <- if (p$constant) {
      p$key
    } else {
      .interp_get(p$key, token, env = env, call = call)
    }
    value <- tryCatch(value[[key]], error = function(e) NULL)
    if (is.null(value)) {
      cli::cli_abort(
        c(
          "Cannot fill {.val {token}}.",
          "x" = "{.var {p$name}} has no element {.val {key}}."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
  }
  if (!is.atomic(value) || length(value) != 1L) {
    cli::cli_abort(
      c(
        "{.val {token}} must stand for a single value.",
        "x" = "It is {.obj_type_friendly {value}} of length {length(value)}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  # Plain numbers never print as 1e+05.
  if (is.numeric(value) && !is.object(value) && !is.na(value)) {
    return(format(value[[1L]], digits = 15L, scientific = FALSE))
  }
  paste0(as.character(value))
}

.interp_get <- function(name, token, env, call) {
  value <- get0(name, envir = env, ifnotfound = NULL)
  if (is.null(value) || is.function(value)) {
    cli::cli_abort(
      c(
        "Cannot fill {.val {token}}.",
        "x" = "There is no value named {.val {name}}.",
        "i" = "Double the braces to print them as text."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  value
}

.interp_abort_brace <- function(x, call) {
  ok <- c("{n}", "{n['placebo']}")
  cli::cli_abort(
    c(
      "Cannot read the braces in {.val {x}}.",
      "x" = "Braces hold a name, such as {.code {ok[[1L]]}}, or one element of it, such as {.code {ok[[2L]]}}. Text is never run as code.",
      "i" = "Work the value out first and give it a name, or double a brace to print it."
    ),
    class = "tabular_error_input",
    call = call
  )
}
