# new_tabular.R -- a table from cells that are already formatted.
#
# `tabular()` takes data and works out what each cell shows. This
# constructor takes the finished cells: runs of text, one table of styles,
# and a style number per cell. The engine then uses them as they are. No
# text is parsed, so text from another package can never act as markup.
#
# `spec@imported` holds what the engine reads instead of working it out:
#   cells_ast, labels_ast, titles_ast, footnotes_ast   parsed text
#   headers     the frame `engine_headers()` returns, one row per header
#               cell above the column labels, plus its text in `ast`
#   body, header   style grids; a header row for each row, top first
#   header_lines   lines of text in the header, for the page estimate
#   keep        TRUE for a row that stays with the next one
#   from_session   page settings taken from `set_preset()`

#' Build a table from finished cells, for package authors
#'
#' Turn cells that another package has already formatted into a table that
#' [`emit()`] can save. Text, styles and merged cells go in as they are:
#' nothing is parsed, computed or restyled. To make a table from a data
#' frame, use [`tabular()`].
#'
#' @details
#'
#' **Parts.** `body`, `header`, `titles` and `footnotes` are each either the
#' text alone or a list with up to three entries of the same shape:
#'
#' * `text`: a character matrix (`body`, `header`) or vector (`titles`,
#'   `footnotes`). Use a list, or a matrix made from a list, where some
#'   texts have several pieces.
#' * `style`: row numbers of `styles`, `NA` for none.
#' * `merge`: whole numbers, `NA` for none. Neighbouring cells with the same
#'   number print as one cell, with the text and style of the first. Only
#'   `body` and `header` can merge cells.
#'
#' **Text.** A string prints exactly as written, so `**`, `<b>` and `{x}`
#' have no meaning. `"\n"` starts a new line. A text with several looks is a
#' list of pieces, each a list with
#'
#' * `text`, and optionally `style` (a row number of `styles`),
#'   `script` (`"super"` or `"sub"`) and `link` (a web or mail address, or
#'   `#` and a place in the file); or
#' * `image`: the path of a PNG or JPEG file, or its bytes as a raw vector,
#'   and optionally `width` and `height` in inches and `alt`, a description.
#'
#' **Styles.** `styles` has one row per distinct look and a column for each
#' property it uses, named as in [`style()`]: `bold`, `italic`, `underline`,
#' `strike`, `color`, `background`, `highlight`, `font_family`, `font_size`,
#' `align`, `valign`, `rotate`, `wrap`, `line_height`, `row_height`,
#' `blank_above` and `blank_below`. Padding is `padding_top`,
#' `padding_right`, `padding_bottom` and `padding_left` in points. A border
#' is `border_top_style`, `border_top_width` and `border_top_color`, and the
#' same for the other sides. `decimal = TRUE` lines numbers up on their
#' decimal mark; `align` then places the numbers as a block. `NA` leaves a
#' property unset. A piece of text uses the first five, `highlight` and the
#' font.
#'
#' **The table's own look wins.** The session style from [`set_preset()`] and
#' the default rules of `tabular()` are not used. Page settings are taken one
#' by one: from `page`, else from [`set_preset()`], else the default.
#' `spec@imported$from_session` names those that came from the session.
#'
#' **What works next.** [`preset()`], [`paginate()`], [`footnote()`],
#' [`as_grid()`] and [`emit()`] take the result. The other verbs work on
#' data and give an error.
#'
#' @param body *The rows of the table.* `<matrix | data.frame | list>: required`.
#'   One column of text per table column; column names are optional.
#'
#' @param header *The rows above the body.* `<matrix | list> | NULL`. The last
#'   row holds the column labels. `NULL` prints no header.
#'
#' @param titles,footnotes *Lines above and below the table.*
#'   `<character | list> | NULL`.
#'
#' @param styles *One row per distinct look.* `<data.frame> | NULL`.
#'
#' @param width *Column widths in inches.* `<numeric> | NULL`. `NA`, or `NULL`
#'   for all columns, fits the text.
#'
#' @param keep *Rows that stay on one page with the next row.*
#'   `<logical> | NULL`. One value per body row.
#'
#' @param font_family,font_size *Font of all text without its own.*
#'   `<character> | NULL` and `<numeric(1)> | NULL`.
#'
#' @param page *Page settings of the source table.* `<list>`. Any of
#'   `orientation`, `paper_size`, `margins`, `pagehead` and `pagefoot`, as in
#'   [`preset()`].
#'
#' @return *A `tabular_spec`.* Pass it to [`emit()`].
#'
#' @examples
#' # ---- Example 1: Demographics with a spanner and a red cell ----
#' #
#' # The cells are ready to print. `styles` holds three looks, and each cell
#' # names the one it uses. The two cells numbered 1 print as one spanner.
#' looks <- data.frame(
#'   bold = c(TRUE, NA, NA),
#'   color = c(NA, NA, "red"),
#'   align = c("center", "center", "center"),
#'   border_bottom_style = c("solid", NA, NA)
#' )
#' new_tabular(
#'   body = list(
#'     text = rbind(
#'       c("Age, mean (SD)", "75.2 (8.6)", "73.8 (7.9)"),
#'       c("Female, n (%)", "53 (61.6)", "35 (41.7)")
#'     ),
#'     style = rbind(c(NA, 2, 2), c(NA, 2, 3))
#'   ),
#'   header = list(
#'     text = rbind(
#'       c("", "Treatment", ""),
#'       c("", "Placebo", "Drug 50")
#'     ),
#'     style = matrix(1, 2, 3),
#'     merge = rbind(c(NA, 1, 1), NA)
#'   ),
#'   titles = "Table 14.1.1 Demographics",
#'   styles = looks
#' )
#'
#' # ---- Example 2: Text in pieces, and a group row over all columns ----
#' #
#' # The group heading is one merged cell. The label of the first row has
#' # two pieces: plain text and a raised note mark.
#' looks <- data.frame(bold = c(TRUE, NA), decimal = c(NA, TRUE))
#' adverse <- matrix(
#'   list(
#'     "Cardiac disorders", "", "",
#'     list(list(text = "Bradycardia"), list(text = "a", script = "super")),
#'     "4 (4.7)", "12 (14.3)",
#'     "Palpitations", "10 (11.6)", "9 (10.7)"
#'   ),
#'   nrow = 3, byrow = TRUE
#' )
#' new_tabular(
#'   body = list(
#'     text = adverse,
#'     style = rbind(1, c(NA, 2, 2), c(NA, 2, 2)),
#'     merge = rbind(c(1, 1, 1), NA, NA)
#'   ),
#'   header = rbind(c("Preferred term", "Placebo", "Drug 50")),
#'   footnotes = "a Heart rate below 50 beats per minute.",
#'   styles = looks,
#'   keep = c(TRUE, FALSE, FALSE)
#' )
#'
#' @seealso
#' **From a data frame:** [`tabular()`].
#'
#' **Works on the result:** [`preset()`], [`paginate()`], [`footnote()`],
#' [`emit()`], [`as_grid()`].
#'
#' @export
new_tabular <- function(
  body,
  header = NULL,
  titles = NULL,
  footnotes = NULL,
  styles = NULL,
  width = NULL,
  keep = NULL,
  font_family = NULL,
  font_size = NULL,
  page = list()
) {
  call <- rlang::caller_env()
  nodes <- .styles_to_nodes(styles, call)
  .fidelity_warn_reset()

  body <- .cell_part(body, "body", nodes, call)
  nr <- nrow(body$text)
  nc <- ncol(body$text)
  names <- .cell_names(body$text, call)

  no_header <- is.null(header)
  header <- .cell_part(header %||% matrix("", 1L, nc), "header", nodes, call)
  if (nrow(header$text) == 0L || ncol(header$text) != nc) {
    cli::cli_abort(
      c(
        "{.arg header} must have a column for each of the {nc} column{?s} of {.arg body}.",
        "x" = "It has {nrow(header$text)} row{?s} and {ncol(header$text)} column{?s}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  titles <- .cell_part(titles %||% character(), "titles", nodes, call)
  footnotes <- .cell_part(
    footnotes %||% character(),
    "footnotes",
    nodes,
    call
  )

  width <- .check_import_width(width, nc, call)
  if (!is.null(keep) && !(rlang::is_logical(keep, nr) && !anyNA(keep))) {
    .bad_prop("keep", "TRUE or FALSE for each body row", keep, call)
  }

  plain <- .part_strings(body)
  dimnames(plain) <- list(NULL, names)
  dimnames(body$ast) <- list(NULL, names)
  labels <- .part_strings(header)
  labels_ast <- stats::setNames(header$ast[nrow(header$text), ], names)
  cols <- lapply(seq_len(nc), function(j) {
    args <- list(name = names[[j]], label = labels[[nrow(labels), j]])
    if (!is.na(width[[j]])) {
      args$width <- width[[j]]
    }
    do.call(.col_spec_class, args)
  })

  preset <- .import_preset(page, font_family, font_size, call)
  title_text <- as.vector(.part_strings(titles))
  note_text <- as.vector(.part_strings(footnotes))
  tabular_spec(
    data = as.data.frame(plain, stringsAsFactors = FALSE, optional = TRUE),
    cols = stats::setNames(cols, names),
    titles = title_text,
    footnotes = note_text,
    preset = preset$preset,
    styles = style_spec(
      layers = c(
        .line_layers(titles, "title"),
        .line_layers(footnotes, "footnotes")
      )
    ),
    imported = list(
      cells_ast = body$ast,
      labels_ast = labels_ast,
      titles_ast = as.list(titles$ast),
      footnotes_ast = as.list(footnotes$ast),
      headers = .import_headers(header, names),
      body = .part_grid(body, names),
      header = .part_grid(header, names, .chrome_defaults),
      no_header = no_header,
      header_lines = if (no_header) {
        0L
      } else {
        sum(apply(labels, 1L, \(x) {
          1L + max(lengths(regmatches(x, gregexpr("\n", x, fixed = TRUE))))
        }))
      },
      keep = keep,
      from_session = preset$from_session
    )
  )
}

.is_imported <- function(spec) {
  is_tabular_spec(spec) && !is.null(spec@imported)
}

# Refuse a verb that works on data.
.check_not_imported <- function(spec, verb, call) {
  if (.is_imported(spec)) {
    cli::cli_abort(
      c(
        "{.fn {verb}} cannot change a table made from finished cells.",
        "i" = "Change it in the package that made it.",
        "i" = "{.fn preset}, {.fn paginate}, {.fn footnote} and {.fn emit} work on it."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
}

# ---------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------

# Writers print these parts bold or centred when nothing is said. A source
# table that says nothing means plain text on the left.
.chrome_defaults <- function(node) {
  S7::set_props(
    node,
    bold = isTRUE(node@bold),
    halign = if (is.na(node@halign)) "left" else node@halign
  )
}

# One part as matrices of equal shape: `text` (list or character), `ast`,
# `style`, `merge`. Titles and notes have one column.
.cell_part <- function(x, arg, nodes, call) {
  lines <- arg %in% c("titles", "footnotes")
  fields <- c("text", "style", if (!lines) "merge")
  part <- if (
    rlang::is_bare_list(x) && is.null(dim(x)) && !is.null(names(x))
  ) {
    x
  } else {
    list(text = x)
  }
  unknown <- setdiff(names(part), fields)
  if (length(unknown) > 0L || is.null(part$text)) {
    cli::cli_abort(
      c(
        "{.arg {arg}} must be text, or a list with {.val {fields}}.",
        "x" = if (length(unknown) > 0L) {
          "Unknown: {.val {unknown}}."
        } else {
          "{.val text} is missing."
        }
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  text <- part$text
  if (is.data.frame(text)) {
    text <- vapply(text, .as_text, character(nrow(text)))
    text <- matrix(
      text,
      nrow(part$text),
      ncol(part$text),
      dimnames = list(NULL, names(part$text))
    )
  } else if (lines && is.null(dim(text)) && is.vector(text)) {
    text <- matrix(text, ncol = 1L)
  }
  if (!is.matrix(text) || !(is.character(text) || is.list(text))) {
    .bad_prop(
      arg,
      if (lines) "text or a list of texts" else "a matrix of text",
      part$text,
      call
    )
  }
  if (is.character(text)) {
    text[is.na(text)] <- ""
    for (j in seq_len(ncol(text))) {
      text[, j] <- .clean_text(text[, j], colnames(text)[j])
    }
  }
  number <- function(field, most) {
    v <- part[[field]]
    if (is.null(v)) {
      return(matrix(NA_integer_, nrow(text), ncol(text)))
    }
    if (lines && is.null(dim(v))) {
      v <- matrix(v, ncol = 1L)
    }
    if (!identical(dim(v), dim(text))) {
      cli::cli_abort(
        "{.arg {arg}}: {.val {field}} must have the shape of {.val text}.",
        class = "tabular_error_input",
        call = call
      )
    }
    # A matrix of NA only is logical.
    ok <- is.numeric(v) || all(is.na(v))
    if (!ok || any(v != trunc(v) | v < 1 | v > most, na.rm = TRUE)) {
      cli::cli_abort(
        c(
          "{.arg {arg}}: {.val {field}} must hold whole numbers from 1 or {.code NA}.",
          "i" = if (field == "style") {
            "{.arg styles} has {length(nodes)} row{?s}."
          }
        ),
        class = "tabular_error_input",
        call = call
      )
    }
    storage.mode(v) <- "integer"
    v
  }
  out <- list(
    text = text,
    ast = .part_asts(text, arg, nodes, call),
    style = number("style", length(nodes)),
    merge = number("merge", .Machine$integer.max),
    nodes = nodes
  )
  .check_merged_text(out, arg, call)
  out
}

# Only the first of the merged cells prints, so text in another one would
# be lost without a word.
.check_merged_text <- function(part, arg, call) {
  merge <- part$merge
  text <- .part_strings(part)
  id <- match(merge, unique(as.vector(merge)))
  nodes <- lapply(unique(as.vector(merge)), \(m) style_node(merge = m))
  dim(id) <- dim(merge)
  for (one in .merged_cells(nodes, id, rep(TRUE, nrow(merge)))) {
    own <- text[one$rows, one$cols]
    lost <- setdiff(own[-1L], c("", own[[1L]]))
    if (length(lost) > 0L) {
      cli::cli_abort(
        c(
          "{.arg {arg}}: text {.val {lost[[1L]]}} is under a merged cell and would not print.",
          "i" = "Put the text in the first of the merged cells."
        ),
        class = "tabular_error_input",
        call = call
      )
    }
  }
}

# The text of every cell as an `inline_ast`; equal strings share one.
.part_asts <- function(text, arg, nodes, call) {
  if (is.character(text)) {
    uniq <- unique(as.vector(text))
    asts <- lapply(uniq, .parse_plain)[match(text, uniq)]
  } else {
    asts <- lapply(unname(as.list(text)), .import_text, arg, nodes, call)
  }
  dim(asts) <- dim(text)
  asts
}

.import_text <- function(x, arg, nodes, call) {
  if (is.null(x)) {
    return(.parse_plain(""))
  }
  if (is.atomic(x) && length(x) == 1L) {
    return(.parse_plain(if (is.na(x)) "" else .clean_text(.as_text(x))))
  }
  if (!is.list(x) || !all(vapply(x, is.list, NA))) {
    cli::cli_abort(
      c(
        "Each text of {.arg {arg}} must be one string or a list of pieces.",
        "x" = "You supplied {.obj_type_friendly {x}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  runs <- lapply(unname(x), .import_piece, arg, nodes, call)
  inline_ast(runs = unlist(runs, recursive = FALSE) %||% list())
}

# One piece of a text as runs. A line break stays outside the look of its
# piece, because the engine splits lines at the top level only.
.import_piece <- function(x, arg, nodes, call) {
  refuse <- function(...) {
    cli::cli_abort(
      c("A piece of text in {.arg {arg}} is not valid.", ...),
      class = "tabular_error_input",
      call = call,
      .envir = parent.frame()
    )
  }
  image <- !is.null(x$image)
  known <- if (image) {
    c("image", "width", "height", "alt", "link")
  } else {
    c("text", "style", "script", "link")
  }
  unknown <- setdiff(names(x), known)
  if (length(unknown) > 0L || is.null(names(x))) {
    refuse("i" = "It can hold {.val {known}}.")
  }
  link <- x$link
  if (!is.null(link) && !(rlang::is_string(link) && .safe_href(link))) {
    refuse(
      "x" = "{.val {link}} is not a link.",
      "i" = "Links start with {.val https://}, {.val http://}, {.val mailto:} or {.val #}."
    )
  }
  if (image) {
    if (
      !is.raw(x$image) &&
        !(rlang::is_string(x$image) && file.exists(x$image))
    ) {
      refuse("x" = "{.val image} must be a file that exists, or its bytes.")
    }
    runs <- list(.image_run(x$image, x$width, x$height, x$alt %||% ""))
  } else {
    text <- x$text
    if (!is.atomic(text) || length(text) != 1L) {
      refuse("x" = "{.val text} must be one string.")
    }
    runs <- .plain_runs_with_newlines(
      if (is.na(text)) {
        ""
      } else {
        .clean_text(.as_text(text))
      }
    )
  }
  style <- x$style %||% NA
  if (!is.na(style) && !(style %in% seq_along(nodes))) {
    refuse(
      "x" = "There is no style {.val {style}}.",
      "i" = "{.arg styles} has {length(nodes)} row{?s}."
    )
  }
  if (!is.null(x$script) && !(x$script %in% c("super", "sub"))) {
    refuse("x" = "{.val script} must be {.val super} or {.val sub}.")
  }
  lapply(runs, function(run) {
    if (run$type == "newline") {
      return(run)
    }
    if (!is.null(x$script)) {
      type <- if (x$script == "super") "sup" else "sub"
      run <- list(type = type, children = list(run))
    }
    if (!is.na(style)) {
      run <- list(
        type = "span",
        style = character(),
        node = .letters_only(nodes[[style]]),
        children = list(run)
      )
    }
    if (!is.null(link)) {
      run <- list(
        type = "link",
        href = link,
        title = NA_character_,
        children = list(run)
      )
    }
    run
  })
}

# The part of a style that a piece of text can have.
.letters_only <- function(node) {
  letters <- setdiff(.text_props, "background")
  do.call(style_node, S7::props(node, letters))
}

.cell_names <- function(text, call) {
  names <- colnames(text) %||% rep("", ncol(text))
  blank <- is.na(names) | !nzchar(names)
  names[blank] <- paste0("V", seq_along(names))[blank]
  if (length(names) == 0L || anyDuplicated(names)) {
    cli::cli_abort(
      "{.arg body} must have at least one column, and no two with one name.",
      class = "tabular_error_input",
      call = call
    )
  }
  names
}

.check_import_width <- function(width, nc, call) {
  if (is.null(width) || (all(is.na(width)) && length(width) == nc)) {
    return(rep(NA_real_, nc))
  }
  if (
    !is.numeric(width) ||
      length(width) != nc ||
      any(!is.finite(width[!is.na(width)]) | width[!is.na(width)] <= 0)
  ) {
    .bad_prop(
      "width",
      "a number of inches greater than 0, or NA, for each column",
      width,
      call
    )
  }
  as.numeric(width)
}

# ---------------------------------------------------------------------
# Styles
# ---------------------------------------------------------------------

.import_style_cols <- function() {
  c(
    .text_props,
    "align",
    "valign",
    "rotate",
    "wrap",
    "line_height",
    "row_height",
    "blank_above",
    "blank_below",
    paste0("padding_", c("top", "right", "bottom", "left")),
    paste0(rep(.border_props, each = 3L), c("_style", "_width", "_color")),
    "decimal"
  )
}

# One style_node per row of `styles`.
.styles_to_nodes <- function(styles, call) {
  if (is.null(styles)) {
    return(list())
  }
  if (!is.data.frame(styles)) {
    .bad_prop("styles", "a data frame", styles, call)
  }
  known <- .import_style_cols()
  unknown <- setdiff(names(styles), known)
  if (length(unknown) > 0L) {
    cli::cli_abort(
      c(
        "Unknown column{?s} in {.arg styles}: {.val {unknown}}.",
        "i" = "Known: {.val {known}}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  lapply(seq_len(nrow(styles)), function(i) {
    set <- lapply(styles, `[[`, i)
    set <- set[!vapply(set, is.na, NA)]
    set <- lapply(set, \(v) if (is.factor(v)) as.character(v) else v)
    sides <- startsWith(names(set), "padding_")
    if (any(sides)) {
      pad <- unlist(set[sides])
      names(pad) <- sub("padding_", "", names(pad), fixed = TRUE)
      set$padding <- pad
    }
    for (side in .border_props) {
      own <- set[paste0(side, c("_style", "_width", "_color"))]
      names(own) <- c("style", "width", "color")
      own <- own[lengths(own) > 0L]
      if (length(own) > 0L) {
        if (!is.null(own$color)) {
          own$color <- .as_hex(own$color, call = call)
        }
        set[[side]] <- if (identical(own$style, "none")) {
          "none"
        } else {
          do.call(brdr, own)
        }
      }
    }
    node <- .props_to_node(set, "body", call)
    if (!is.null(set$decimal)) {
      if (!rlang::is_bool(set$decimal)) {
        .bad_prop("decimal", "TRUE or FALSE", set$decimal, call)
      }
      node <- S7::set_props(node, decimal = set$decimal)
    }
    node
  })
}

# The style grid of a part: a node per distinct pair of style and merge.
.part_grid <- function(part, names, finish = identity) {
  key <- paste(part$style, part$merge)
  uniq <- unique(key)
  nodes <- lapply(match(uniq, key), function(k) {
    style <- part$style[[k]]
    node <- if (is.na(style)) .blank_style() else part$nodes[[style]]
    finish(S7::set_props(node, merge = part$merge[[k]]))
  })
  structure(
    matrix(
      match(key, uniq) + 1L,
      nrow(part$text),
      ncol(part$text),
      dimnames = list(NULL, names)
    ),
    nodes = c(list(.blank_style()), nodes),
    class = "style_grid"
  )
}

# One layer per title or note line.
.line_layers <- function(part, surface) {
  lapply(seq_along(part$style), function(i) {
    id <- part$style[[i]]
    node <- if (is.na(id)) .blank_style() else part$nodes[[id]]
    style_layer(
      location = .new_location(surface, i = i),
      style = .chrome_defaults(node)
    )
  })
}

# `top` laid over `under`, cell by cell; a property that `top` leaves unset
# shows the one below.
.overlay_grid <- function(under, top) {
  a <- as.vector(unclass(under))
  b <- as.vector(unclass(top))
  key <- paste(a, b)
  uniq <- match(unique(key), key)
  nodes <- lapply(uniq, function(k) {
    .merge_style_node(
      attr(under, "nodes")[[a[[k]]]],
      attr(top, "nodes")[[b[[k]]]]
    )
  })
  out <- under
  out[] <- match(key, key[uniq]) + 1L
  attr(out, "nodes") <- c(list(.blank_style()), nodes)
  out
}

# ---------------------------------------------------------------------
# Header and page
# ---------------------------------------------------------------------

# Plain text of a part, for data, widths and page estimates.
.part_strings <- function(part) {
  if (is.character(part$text)) {
    return(part$text)
  }
  out <- vapply(part$ast, .ast_flatten_text, character(1L))
  dim(out) <- dim(part$text)
  out
}

# One row per header cell above the column labels. A merged cell has a row
# at each level it covers.
.import_headers <- function(header, names) {
  out <- .empty_header_grid()
  out$ast <- I(list())
  text <- .part_strings(header)
  rows <- lapply(seq_len(nrow(text) - 1L), function(r) {
    number <- header$merge[r, ]
    alone <- is.na(number)
    number[alone] <- -seq_along(number)[alone]
    runs <- rle(number)
    end <- cumsum(runs$lengths)
    start <- end - runs$lengths + 1L
    # The text stands in the top left cell of a merged one.
    first <- vapply(
      start,
      function(j) {
        top <- r
        while (
          !alone[[j]] &&
            top > 1L &&
            number[[j]] %in% header$merge[top - 1L, j]
        ) {
          top <- top - 1L
        }
        top
      },
      1L
    )
    frame <- data.frame(
      depth = r,
      label = text[cbind(first, start)],
      col_start = start,
      col_end = end,
      leaf = r == nrow(text) - 1L,
      stringsAsFactors = FALSE
    )
    frame$span_cols <- I(Map(\(a, b) names[a:b], start, end))
    frame$ast <- I(header$ast[cbind(first, start)])
    frame
  })
  do.call(rbind, c(list(out), rows))
}

.page_fields <- c(
  "orientation",
  "paper_size",
  "margins",
  "pagehead",
  "pagefoot"
)

# The preset of an imported table: page settings field by field, and no
# style from the session.
.import_preset <- function(page, font_family, font_size, call) {
  if (
    !rlang::is_bare_list(page) ||
      !all(names(page) %in% .page_fields) ||
      (length(page) > 0L && is.null(names(page)))
  ) {
    cli::cli_abort(
      "{.arg page} must be a list with any of {.val {(.page_fields)}}.",
      class = "tabular_error_input",
      call = call
    )
  }
  page <- page[lengths(page) > 0L]
  base <- preset_spec()
  session <- .tabular_session$preset
  from_session <- character()
  for (nm in setdiff(.page_fields, names(page))) {
    if (is_preset_spec(session)) {
      value <- S7::prop(session, nm)
      if (!identical(value, S7::prop(base, nm))) {
        S7::prop(base, nm) <- value
        from_session <- c(from_session, nm)
      }
    }
  }
  # The cells say how much room they want; no blank lines are added.
  none <- list(title = c(above = 0L, below = 0L))
  own <- c(
    page,
    list(font_family = font_family, font_size = font_size, spacing = none)
  )
  own <- Filter(Negate(is.null), own)
  list(
    preset = .compose_preset(base, own, call = call) %||% base,
    from_session = from_session
  )
}
