# placeholders.R: `{name}` in typed text.
#
# Titles, notes, labels and page bands are plain text. A `{name}` in them is
# filled only from the few values the caller hands over: the columns of a
# subgroup() banner or of figure(meta = ), and the page band tokens. Any
# other brace is an error, so a label written for a template engine cannot
# reach a table as it stands. A doubled brace prints one. Nothing is
# evaluated, a filled value is not read again, and data cells never come here.

.brace_token <- "\\{\\{|\\}\\}|\\{[^{}]*\\}|[{}]"

# The names between single braces, each once.
.placeholder_names <- function(x) {
  tokens <- unlist(regmatches(x, gregexpr(.brace_token, x)))
  tokens <- unique(tokens[!tokens %in% c("{{", "}}", "{", "}")])
  substr(tokens, 2L, nchar(tokens) - 1L)
}

# Fill every element of a character vector, keeping its names, class and NAs.
# `values` is a named list or a one-row data frame. The tokens in `keep` stay
# as they are for the writers, which know the page number.
# ponytail: a value that is itself "{page}" is then filled by the writer.
.fill_text <- function(
  x,
  values = list(),
  keep = character(),
  call = rlang::caller_env()
) {
  if (!is.character(x)) {
    return(x)
  }
  x <- .own_marker(x)
  for (i in which(grepl("[{}]", x))) {
    at <- gregexpr(.brace_token, x[[i]])
    marked <- .strip_inline_marker(x[[i]]) != x[[i]]
    filled <- vapply(
      regmatches(x[[i]], at)[[1L]],
      function(token) {
        name <- substr(token, 2L, nchar(token) - 1L)
        if (token %in% c("{{", "}}")) {
          substr(token, 1L, 1L)
        } else if (nchar(token) > 1L && name %in% keep) {
          token
        } else if (nchar(token) > 1L && name %in% names(values)) {
          .placeholder_value(values[[name]], token, marked, call)
        } else {
          .abort_placeholder(token, c(names(values), keep), call)
        }
      },
      character(1L)
    )
    regmatches(x[[i]], at) <- list(unname(filled))
  }
  x
}

# Other table packages have an md() and an html() too, which mark a text by
# its class alone. Ours adds a marker to the text, so give one text of theirs
# the same marker, or its `**` would print. `c()` drops their class, so a text
# of theirs inside a longer vector cannot be recognised.
.own_marker <- function(x) {
  if (length(x) != 1L || is.na(x) || .strip_inline_marker(x) != x) {
    return(x)
  }
  marker <- if (inherits(x, "from_markdown")) {
    .tabular_md_marker
  } else if (inherits(x, "html")) {
    .tabular_html_marker
  } else {
    return(x)
  }
  stats::setNames(paste0(marker, unclass(x)), names(x))
}

# One value as text. Inside text_md() or text_html() its punctuation is
# written as character references, so the value cannot add markup.
.placeholder_value <- function(value, token, marked, call) {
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
  text <- if (is.numeric(value) && !is.object(value) && !is.na(value)) {
    # Plain numbers never print as 1e+05.
    format(value[[1L]], digits = 15L, scientific = FALSE)
  } else {
    paste0(format(value, trim = TRUE))
  }
  if (marked) {
    at <- gregexpr("[!-/:-@\\[-`{-~]", text, perl = TRUE)
    regmatches(text, at) <- lapply(regmatches(text, at), function(p) {
      sprintf("&#%d;", vapply(p, utf8ToInt, integer(1L)))
    })
  }
  text
}

.abort_placeholder <- function(token, known, call) {
  known <- sprintf("{%s}", known)
  cli::cli_abort(
    c(
      "{.val {token}} cannot be filled in.",
      "i" = if (length(known) > 0L) {
        "This text may hold {.or {.val {known}}}."
      } else {
        "Text is used as typed: build it first with {.fn paste0}, or add header counts with {.code define_cols(big_n = )}."
      },
      "i" = "Double a brace to print it."
    ),
    class = "tabular_error_input",
    call = call
  )
}
