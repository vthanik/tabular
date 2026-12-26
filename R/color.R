# color.R — one spelling for colours. Every colour that reaches a
# style_node is stored as "#RRGGBB", so no writer has to know names.

# Names R and CSS both have but paint differently, plus the CSS names R
# lacks. The documented contract is the CSS name.
.css_colors <- c(
  aqua = "#00FFFF",
  crimson = "#DC143C",
  fuchsia = "#FF00FF",
  gray = "#808080",
  green = "#008000",
  grey = "#808080",
  indigo = "#4B0082",
  lime = "#00FF00",
  maroon = "#800000",
  olive = "#808000",
  purple = "#800080",
  rebeccapurple = "#663399",
  silver = "#C0C0C0",
  teal = "#008080"
)

# Border tokens that a writer resolves itself.
.color_tokens <- c("ink", "muted", "currentColor")

# Convert colours to "#RRGGBB". Six-digit hex, tokens, NA and "" pass
# through. Paper has no transparency, so an alpha channel is blended onto
# white. An unknown name is an error: writers used to print it as black.
.as_hex <- function(x, call = rlang::caller_env()) {
  todo <- !is.na(x) &
    nzchar(x) &
    !x %in% .color_tokens &
    !grepl("^#[0-9A-Fa-f]{6}$", x)
  x[todo] <- vapply(x[todo], .one_hex, character(1L), call = call)
  x
}

.one_hex <- function(x, call) {
  value <- tolower(trimws(x))
  if (value %in% names(.css_colors)) {
    return(.css_colors[[value]])
  }
  rgba <- if (grepl("^rgba?\\(", value)) {
    .css_rgb(value)
  } else {
    if (grepl("^#[0-9a-f]{3,4}$", value)) {
      value <- gsub("([0-9a-f])", "\\1\\1", value)
    }
    # col2rgb() reads "2" as a palette index, never a colour name.
    tryCatch(
      if (!grepl("^[0-9]+$", value)) {
        as.vector(grDevices::col2rgb(value, alpha = TRUE))
      },
      error = function(e) NULL
    )
  }
  if (is.null(rgba)) {
    cli::cli_abort(
      c(
        "Unknown colour {.val {x}}.",
        "i" = "Use a hex code such as {.val #1F4E79} or a CSS colour name such as {.val navy}."
      ),
      class = "tabular_error_input",
      call = call
    )
  }
  alpha <- rgba[[4L]] / 255
  rgb <- round(rgba[1:3] * alpha + 255 * (1 - alpha))
  sprintf("#%02X%02X%02X", rgb[[1L]], rgb[[2L]], rgb[[3L]])
}

# "rgb(255, 0, 0)" / "rgba(100% 0% 0% / 50%)" as 0-255 channels plus
# alpha, or NULL when malformed.
.css_rgb <- function(value) {
  parts <- strsplit(
    trimws(gsub("^rgba?\\(|\\)$", "", value)),
    "[ ,/]+"
  )[[1L]]
  number <- "^[0-9]*\\.?[0-9]+%?$"
  if (!length(parts) %in% 3:4 || !all(grepl(number, parts))) {
    return(NULL)
  }
  pct <- endsWith(parts, "%")
  n <- as.numeric(sub("%", "", parts, fixed = TRUE))
  scale <- c(1, 1, 1, 255)[seq_along(n)]
  out <- ifelse(pct, n * 2.55, n * scale)
  pmin(c(out, if (length(out) == 3L) 255), 255)
}
