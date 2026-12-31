# cell_image.R -- images that stand in text, as in a table cell.
#
# An image is a run of an `inline_ast`, so it sits among words like any
# other run and has no text of its own:
#   list(type = "image", name, bytes, ext, width, height, alt)
# `name` is made from the bytes, so one picture used in many cells is one
# file. Width and height are inches.

.image_run <- function(source, width = NULL, height = NULL, alt = "") {
  bytes <- if (is.raw(source)) {
    source
  } else {
    readBin(source, "raw", file.size(source))
  }
  ext <- .image_ext(bytes)
  if (is.na(ext)) {
    cli::cli_abort(
      c(
        "An image must be a PNG or JPEG file.",
        "x" = if (is.character(source)) "{.file {source}} is neither."
      ),
      class = "tabular_error_input",
      call = NULL
    )
  }
  # Browsers show 96 pixels to the inch. One given side keeps the shape.
  size <- .image_dims(bytes, ext) / 96
  if (is.null(width) && is.null(height)) {
    width <- size[["width"]]
    height <- size[["height"]]
  } else if (is.null(width)) {
    width <- height * size[["width"]] / size[["height"]]
  } else if (is.null(height)) {
    height <- width * size[["height"]] / size[["width"]]
  }
  if (
    !isTRUE(is.finite(width) && width > 0 && is.finite(height) && height > 0)
  ) {
    cli::cli_abort(
      "An image needs a width and a height greater than 0.",
      class = "tabular_error_input",
      call = NULL
    )
  }
  list(
    type = "image",
    name = sprintf(
      "tabular-img-%s.%s",
      substr(rlang::hash(bytes), 1L, 12L),
      ext
    ),
    bytes = bytes,
    ext = ext,
    width = width,
    height = height,
    alt = alt
  )
}

# The file type by its first bytes; a file name can be wrong.
.image_ext <- function(bytes) {
  starts <- function(x) {
    length(bytes) >= length(x) && identical(bytes[seq_along(x)], as.raw(x))
  }
  if (starts(c(0x89, 0x50, 0x4E, 0x47))) {
    "png"
  } else if (starts(c(0xFF, 0xD8, 0xFF))) {
    "jpeg"
  } else {
    NA_character_
  }
}

.image_mime <- function(ext) paste0("image/", ext)

# Every image run in a nested list of runs and inline_asts.
.image_runs <- function(x) {
  if (is_inline_ast(x)) {
    x <- x@runs
  }
  if (!is.list(x)) {
    return(list())
  }
  if (identical(x$type, "image")) {
    return(list(x))
  }
  unlist(lapply(unname(x), .image_runs), recursive = FALSE) %||% list()
}

# The distinct images in the text of a grid, as raw bytes by file name.
.grid_images <- function(grid) {
  meta <- grid@metadata
  text <- c(
    meta[c(
      "titles_ast",
      "footnotes_ast",
      "col_labels_ast",
      "pagehead_ast",
      "pagefoot_ast"
    )],
    list(meta$headers$ast),
    lapply(grid@pages, function(p) {
      if (length(p$cells_ast) > 0L) {
        unclass(p$cells_ast)[.rich_cells(p$cells_ast)]
      }
    })
  )
  runs <- .image_runs(text)
  names <- vapply(runs, `[[`, character(1L), "name")
  bytes <- lapply(runs, `[[`, "bytes")
  stats::setNames(bytes, names)[!duplicated(names)]
}

# Write the images of the grids beside `file`, for the formats that name
# their images instead of holding them.
.write_cell_images <- function(grids, file, label) {
  if (is.null(file)) {
    return(invisible())
  }
  images <- unlist(unname(lapply(grids, .grid_images)), recursive = FALSE)
  images <- images[!duplicated(names(images))]
  paths <- file.path(dirname(file), names(images))
  for (i in seq_along(images)) {
    writeBin(images[[i]], paths[[i]])
  }
  .figure_inform_sidecars(dirname(file), paths, label)
}

# Width in inches of the widest line of images in each text.
.image_width <- function(asts) {
  vapply(asts, \(ast) max(.image_line_widths(ast)), 0)
}

# Width in inches of the images on each line of one text.
.image_line_widths <- function(ast) {
  if (!.ast_is_rich(ast)) {
    return(0)
  }
  line <- cumsum(vapply(ast@runs, \(r) r$type == "newline", NA))
  own <- vapply(
    ast@runs,
    \(r) sum(0, vapply(.image_runs(list(r)), `[[`, 0, "width")),
    0
  )
  # A text that starts with a break has nothing on its first line.
  as.numeric(rowsum(c(0, own), c(0, line)))
}
