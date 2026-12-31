#' Check that this computer can make PDFs, and with which fonts
#'
#' Looks for the two programs that make PDFs, Typst and LaTeX, and for the
#' fonts a table asks for, and prints what is missing and how to get it.
#' Run it on a new computer, or when a PDF fails or comes out in another
#' font than you expect. It installs nothing.
#'
#' @details
#' **One PDF engine is enough.** [`emit()`] uses Typst first and LaTeX when
#' Typst is missing. RTF, DOCX, HTML and Markdown need neither.
#'
#' **Fonts.** A file holds the names of its fonts, and Word or the browser
#' looks them up on the reader's computer. Each `font_family` is a list of
#' names to try in order, so a font missing from this computer matters only
#' if the ones before it are missing too. Typst replaces a missing font
#' without an error, so the report names the font its PDFs really use.
#'
#' **Typst.** The `typst` program on the `PATH` is used, or else the copy
#' that comes with Quarto.
#'
#' **LaTeX.** It must be from TeX Live 2023 or later. A TinyTeX in its
#' standard folder goes before the `PATH`, as it does in [`emit()`]. The
#' package brings its own copies of `tabularray` and `ninecolors`, marked
#' `bundled copy used`. When `tlmgr` is locked, as on many servers, do not
#' force it: install your own TinyTeX with
#' [`tinytex::install_tinytex()`]`(bundle = "TinyTeX")` or, where the CTAN
#' servers are blocked, `quarto install tinytex`. If an install hangs, name
#' one server first with [`tinytex::tlmgr_repo()`]`("auto")`.
#'
#' **Marks in the report:** `v` found, `x` missing, `o` a general name such
#' as `mono` that always works, `?` could not be found out.
#'
#' @param .spec *The table or figure to check the fonts of.*
#'   `<tabular_spec | figure_spec> | NULL: default NULL`. When `NULL`, the
#'   fonts of the session preset are checked, see [`set_preset()`].
#'
#' @param quiet *Return the result without printing it.*
#'   `<logical(1)>: default FALSE`.
#'
#' @return *A list of three data frames, invisibly.* `fonts` has the columns
#'   `format`, `font` and `installed`, or is `NULL` when the systemfonts
#'   package is not installed. `typst` has `font` and `available`, with the
#'   attributes `typst_version` and `typst_command`. `latex` has `package`,
#'   `installed` and `bundled`, with the attribute `texlive_year`.
#'
#' @examples
#' # ---- Example 1: Can this computer make the PDF of this table? ----
#' #
#' # A table that asks for a font by name may look different on another
#' # computer, so check the table before you send it. Without a table,
#' # `check_setup()` looks for the fonts every new table starts with.
#' demo <- tabular(
#'   cdisc_saf_demo,
#'   titles = c("Table 14.1.1", "Demographics"),
#'   footnotes = "Percentages are based on N per treatment group."
#' ) |>
#'   define_cols(label = c(variable = "Characteristic", stat_label = "Statistic")) |>
#'   preset(font_family = c("Inter", "Arial", "sans"))
#' found <- check_setup(demo)
#'
#' # ---- Example 2: Use the result in a script ----
#' #
#' # The result holds the same facts as data frames. Add `quiet = TRUE` to
#' # get them without the printed report.
#' found$typst
#'
#' @seealso
#' **Uses the engines:** [`emit()`].
#'
#' **Sets the fonts:** [`preset()`], [`set_preset()`].
#'
#' @export
check_setup <- function(.spec = NULL, quiet = FALSE) {
  call <- rlang::caller_env()
  quiet <- .check_scalar_lgl(quiet, arg = "quiet", call = call)
  preset <- if (is.null(.spec)) {
    .tabular_session$preset %||% preset_spec()
  } else {
    check_renderable_spec(.spec, call = call)
    .effective_preset(.spec)
  }
  invisible(list(
    fonts = .check_fonts(preset, quiet),
    typst = .check_typst(preset, quiet),
    latex = .check_latex(quiet)
  ))
}
