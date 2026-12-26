# Used by the example pages: show the first pages of a table as printed.
# The PDF is made with the Typst that comes with Quarto.
show_pages <- function(x, pages = 1L, dpi = 110) {
  pdf <- tempfile(fileext = ".pdf")
  suppressMessages(suppressWarnings(emit(x, pdf, format = "typst")))
  pages <- intersect(pages, seq_len(pdftools::pdf_info(pdf)$pages))
  png <- sub(
    "-1.-",
    "-",
    knitr::fig_path(sprintf("-%d.png", pages)),
    fixed = TRUE
  )
  dir.create(dirname(png[[1L]]), showWarnings = FALSE, recursive = TRUE)
  pdftools::pdf_convert(
    pdf,
    pages = pages,
    dpi = dpi,
    filenames = png,
    verbose = FALSE
  )
  knitr::include_graphics(png)
}
