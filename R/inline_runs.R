# inline_runs.R — working with the text runs of an `inline_ast` as text.
#
# Every body cell has two views that must agree: `cells_text`, the plain
# text a reader sees, and `cells_ast`, its runs. Engines measure and pad
# the plain text. A cell with real formatting (a "rich" cell) then gets
# the same padding woven back into its runs, so writers render rich
# cells from runs and all other cells from the string.

# TRUE when the runs hold anything beyond text and line breaks.
.ast_is_rich <- function(ast) {
  is_inline_ast(ast) &&
    any(vapply(
      ast@runs,
      \(r) !r$type %in% c("plain", "newline"),
      logical(1L)
    ))
}

# Text of every leaf run in reading order; a newline run counts as "\n".
.leaf_text <- function(runs) {
  unlist(lapply(runs, function(r) {
    if (length(r$children) > 0L) {
      .leaf_text(r$children)
    } else if (identical(r$type, "newline")) {
      "\n"
    } else {
      as.character(r$text %||% "")
    }
  }))
}

# Put `text` (one string per leaf, as `.leaf_text()` orders them) back.
.set_leaf_text <- function(runs, text) {
  k <- 0L
  walk <- function(runs) {
    lapply(runs, function(r) {
      if (length(r$children) > 0L) {
        r$children <- walk(r$children)
        return(r)
      }
      k <<- k + 1L
      if (!identical(r$type, "newline") && !is.null(r$text)) {
        r$text <- text[[k]]
      }
      r
    })
  }
  walk(runs)
}

# Rewrite every piece of text in the runs with `fn`.
.ast_map_text <- function(ast, fn) {
  inline_ast(runs = .set_leaf_text(ast@runs, fn(.leaf_text(ast@runs))))
}

# Weave decorations an engine added to a cell's plain text into its runs.
# `text` must be the runs' own text with spaces added or removed; a
# plain space may have become a non-breaking one. What was added before the
# first or after the last character stays outside the formatting, so
# padding is never underlined. A trailing footnote marker becomes a
# superscript run. Returns the runs unchanged when `text` is not such a
# text.
.ast_weave <- function(ast, text) {
  peeled <- .fn_peel(text)
  leaves <- .leaf_text(ast@runs)
  own <- strsplit(leaves, "", fixed = TRUE)
  leaf_of <- rep(seq_along(own), lengths(own))
  own <- unlist(own)
  new <- strsplit(peeled$base, "", fixed = TRUE)[[1L]]
  as_space <- function(x) ifelse(x == .nbsp, " ", x)
  own_key <- as_space(own)
  new_key <- as_space(new)

  # Position of each own character in the new text, leftmost first. An
  # engine adds and removes spaces only: a dropped one has position NA,
  # and any other difference means `text` is not this cell's text.
  at <- rep(NA_integer_, length(own))
  p <- 1L
  for (k in seq_along(own)) {
    if (own_key[[k]] == " ") {
      if (p <= length(new) && new_key[[p]] == " ") {
        at[[k]] <- p
        p <- p + 1L
      }
      next
    }
    while (p <= length(new) && new_key[[p]] == " ") {
      p <- p + 1L
    }
    if (p > length(new) || new_key[[p]] != own_key[[k]]) {
      return(ast)
    }
    at[[k]] <- p
    p <- p + 1L
  }
  if (any(new_key[seq_along(new) >= p] != " ")) {
    return(ast)
  }
  leaf_of <- leaf_of[!is.na(at)]
  at <- at[!is.na(at)]

  runs <- ast@runs
  lead <- trail <- character()
  if (length(at) > 0L) {
    first <- at[[1L]]
    last <- at[[length(at)]]
    lead <- new[seq_len(first - 1L)]
    trail <- new[seq_len(length(new) - last) + last]
    # An inserted character joins the run of the character after it, or
    # of the one before it at the end of a line: a line break holds no text.
    after <- findInterval(seq(first, last) - 1L, at) + 1L
    padding <- !seq(first, last) %in% at
    ends_line <- padding & new[at[after]] == "\n" & after > 1L
    owner <- leaf_of[after - ends_line]
    runs <- .set_leaf_text(
      runs,
      vapply(
        seq_along(leaves),
        \(i) paste(new[seq(first, last)][owner == i], collapse = ""),
        character(1L)
      )
    )
  } else {
    lead <- new
  }
  plain <- function(chars) {
    if (length(chars) > 0L) {
      list(list(type = "plain", text = paste(chars, collapse = "")))
    }
  }
  sup <- if (isTRUE(peeled$has)) {
    list(list(
      type = "sup",
      children = list(list(type = "plain", text = peeled$marker))
    ))
  }
  inline_ast(runs = c(plain(lead), runs, plain(trail), sup))
}

# Drop `n` characters from the start and `end` from the end of the text,
# leaving a trailing footnote superscript alone.
.ast_trim <- function(ast, n = 0L, end = 0L) {
  runs <- ast@runs
  text <- .leaf_text(runs)
  for (i in seq_along(text)) {
    cut <- min(n, nchar(text[[i]]))
    text[[i]] <- substring(text[[i]], cut + 1L)
    n <- n - cut
  }
  for (i in rev(seq_along(text))) {
    cut <- min(end, nchar(text[[i]]))
    text[[i]] <- substr(text[[i]], 1L, nchar(text[[i]]) - cut)
    end <- end - cut
  }
  inline_ast(runs = .set_leaf_text(runs, text))
}

# Weave the final text of every rich cell into its runs.
.weave_rich_cells <- function(cells_ast, cells_text) {
  for (k in which(.rich_cells(cells_ast))) {
    cells_ast[[k]] <- .ast_weave(cells_ast[[k]], cells_text[[k]])
  }
  cells_ast
}

.rich_cells <- function(cells_ast) {
  vapply(cells_ast, .ast_is_rich, logical(1L))
}

# ---------------------------------------------------------------------
# One page of body text, ready to print
# ---------------------------------------------------------------------

# What every writer needs to print a page's cells:
#   text  the string per cell, without the leading indent spaces the
#         engine baked in (`strip = FALSE` keeps them)
#   rich  the runs per rich cell, NULL elsewhere
#   host  per group-header row, the column that holds the label (else NA)
#   cut   how many indent spaces were stripped per cell
.body_text <- function(
  cells_text,
  cells_ast = NULL,
  cells_indent = NULL,
  is_header_row = NULL,
  indent_unit = 0L,
  strip = TRUE
) {
  nr <- nrow(cells_text)
  nc <- ncol(cells_text)
  text <- cells_text
  cut <- matrix(0L, nr, nc)
  is_header_row <- is_header_row %||% rep(FALSE, nr)
  if (strip && !is.null(cells_indent) && indent_unit > 0L) {
    want <- indent_unit * unclass(cells_indent)
    want[is.na(want) | want < 0L] <- 0L
    want[is_header_row, ] <- 0L
    hit <- want > 0L & !is.na(text)
    hit[hit] <- startsWith(text[hit], strrep(" ", want[hit]))
    text[hit] <- substring(text[hit], want[hit] + 1L)
    cut[hit] <- want[hit]
  }

  rich <- vector("list", nr * nc)
  dim(rich) <- c(nr, nc)
  if (!is.null(cells_ast)) {
    for (k in which(.rich_cells(cells_ast))) {
      rich[[k]] <- .ast_trim(cells_ast[[k]], cut[[k]])
    }
  }

  host <- rep(NA_integer_, nr)
  for (i in which(is_header_row)) {
    host[[i]] <- which(!is.na(text[i, ]) & nzchar(text[i, ]))[1L]
  }
  list(text = text, rich = rich, host = host, cut = cut)
}

# ---------------------------------------------------------------------
# Every style_node used inside text
# ---------------------------------------------------------------------

# Walk any nested list and return the style_node of each inline span, so
# a writer with a colour or font table can register them up front.
.inline_nodes <- function(x) {
  if (is_inline_ast(x)) {
    x <- x@runs
  }
  if (!is.list(x)) {
    return(list())
  }
  if (is_style_node(x$node)) {
    return(c(list(x$node), .inline_nodes(x$children)))
  }
  unlist(lapply(unname(x), .inline_nodes), recursive = FALSE)
}

# The style_nodes of every span in a grid: chrome, labels and cells.
.grid_inline_nodes <- function(pages, meta) {
  chrome <- meta[c(
    "titles_ast",
    "footnotes_ast",
    "col_labels_ast",
    "empty_text_ast",
    "pagehead_ast",
    "pagefoot_ast"
  )]
  cells <- lapply(pages, function(p) {
    rich <- if (is.null(p$cells_ast)) FALSE else .rich_cells(p$cells_ast)
    c(list(p$subgroup_line_ast), unclass(p$cells_ast)[rich])
  })
  .inline_nodes(c(
    chrome,
    list(meta$headers$ast),
    cells,
    list(lapply(pages, `[[`, "col_labels_ast"))
  ))
}

# ---------------------------------------------------------------------
# Inline CSS -> style_node
# ---------------------------------------------------------------------

# The CSS a span may carry, as the same style_node a cell uses. Anything
# outside this list is dropped, so no raw CSS ever reaches a file.
.css_to_node <- function(css, call = rlang::caller_env()) {
  names(css) <- tolower(names(css))
  css[] <- trimws(sub("!\\s*important\\s*$", "", css, ignore.case = TRUE))
  css <- css[!tolower(css) %in% c("inherit", "initial", "unset", "")]
  has <- function(k) k %in% names(css)
  val <- function(k) css[[k]]
  color <- function(k) .as_hex(val(k), call = call)
  args <- list()
  if (has("font-weight")) {
    w <- tolower(val("font-weight"))
    args$bold <- w %in%
      c("bold", "bolder") ||
      isTRUE(suppressWarnings(as.numeric(w)) >= 600)
  }
  if (has("font-style")) {
    args$italic <- tolower(val("font-style")) %in% c("italic", "oblique")
  }
  for (k in intersect(
    c("text-decoration", "text-decoration-line"),
    names(css)
  )) {
    lines <- strsplit(tolower(val(k)), "\\s+")[[1L]]
    # Lines add up, as in CSS: only `none` says that there is no line.
    off <- if ("none" %in% lines) FALSE else NA
    args$underline <- if ("underline" %in% lines) TRUE else off
    args$strike <- if ("line-through" %in% lines) TRUE else off
  }
  if (has("color")) {
    args$color <- color("color")
  }
  for (k in intersect(c("background", "background-color"), names(css))) {
    if (grepl("url\\(|gradient\\(", val(k), ignore.case = TRUE)) {
      cli::cli_warn(
        c(
          "Dropped the text background {.val {val(k)}}.",
          "i" = "Only a plain colour can go behind text."
        ),
        class = "tabular_warning_input"
      )
      next
    }
    args$highlight <- color(k)
  }
  if (has("font-size")) {
    size <- regmatches(
      val("font-size"),
      regexec("^([0-9.]+)\\s*(pt|px)$", val("font-size"))
    )[[1L]]
    if (length(size) == 3L) {
      args$font_size <- as.numeric(size[[2L]]) *
        if (size[[3L]] == "px") 0.75 else 1
    }
  }
  if (has("font-family")) {
    family <- strsplit(val("font-family"), ",", fixed = TRUE)[[1L]][[1L]]
    args$font_family <- gsub("[^A-Za-z0-9 ._-]", "", trimws(family))
  }
  do.call(style_node, args)
}

# ---------------------------------------------------------------------
# Links
# ---------------------------------------------------------------------

# TRUE for a link that is safe to put in a file: http(s), mailto, or a
# place in the same document. Everything else is refused.
.safe_href <- function(href) {
  grepl("^\\s*(https?://|mailto:|#)", href, ignore.case = TRUE)
}

# The markup of every cell on a page. `escape` turns plain cell text into
# markup (vectorised), `inline` renders one rich cell's runs.
.cell_markup <- function(body, escape, inline) {
  out <- body$text
  out[] <- escape(as.character(body$text))
  for (k in which(lengths(body$rich) > 0L)) {
    out[[k]] <- inline(body$rich[[k]])
  }
  out
}

# Wrap a span's markup so an explicit `bold = FALSE` / `italic = FALSE`
# turns off what the surrounding text turned on.
.inline_off <- function(markup, node, bold, italic) {
  if (isFALSE(node@bold)) {
    markup <- sprintf(bold, markup)
  }
  if (isFALSE(node@italic)) {
    markup <- sprintf(italic, markup)
  }
  markup
}
