# backend_typst_pdf.R — PDF backend via Typst. Composes a Typst
# document via `backend_typst` then compiles it through the typst
# binary (standalone `typst`, or the copy bundled inside Quarto >= 1.4
# as `quarto typst`).
#
# Why typst is the default PDF engine:
#
# * **Zero-install on Quarto machines.** Quarto bundles the typst
#   compiler, and Quarto ships with RStudio / Posit Workbench and most
#   analyst laptops — so `emit(spec, "out.pdf", format = "typst")`
#   works with no TeX installation at all.
# * **Locked-down images.** Corporate / containerised workspaces
#   (Domino, Posit Workbench, Databricks) often freeze TeX Live at a
#   kernel too old for tabularray and block CTAN behind proxies; the
#   Quarto-bundled typst sidesteps both.
# * **Fast compiles.** A typical TFL compiles in well under a second,
#   versus multi-second (cold-cache: much longer) xelatex runs.
#
# The LaTeX engine (`backend_pdf()`) is the backup for machines without
# a usable typst (`.pdf_default_format()`).

# Minimum typst release. Every construct the backend emits
# (`table.header(repeat:)`, `table.footer`, `table.hline(start:, end:)`,
# `table.cell(colspan:, fill:, stroke:)`, `context counter(page)`)
# exists from 0.11; Quarto 1.6 bundles 0.11.0, newer Quartos newer
# binaries.
.tabular_min_typst_version <- "0.11.0"

# ---------------------------------------------------------------------
# Binary discovery
# ---------------------------------------------------------------------

# Locate a typst compiler. A standalone `typst` on the PATH wins (no
# Quarto process overhead); otherwise Quarto's bundled copy runs as
# `quarto typst <args>`. Returns `list(cmd, args)` where `args` is the
# subcommand prefix to splice before `compile` / `fonts`, or NULL when
# neither binary is found. `.which` is an injected seam for tests
# (testthat's `local_mocked_bindings` does not engage under covr
# instrumentation, so seams are injected directly — the same pattern
# as `backend_pdf()`'s `.compile`).
.typst_bin <- function(.which = Sys.which) {
  typst <- .which("typst")
  if (nzchar(typst)) {
    return(list(cmd = unname(typst), args = character()))
  }
  quarto <- .which("quarto")
  if (nzchar(quarto)) {
    return(list(cmd = unname(quarto), args = "typst"))
  }
  NULL
}

# Version of the discovered typst binary, parsed from the
# `typst --version` banner ("typst 0.14.2 (b33de9de)" — identical for
# the Quarto-bundled copy). Returns a `numeric_version`, or NA when the
# binary is absent or the banner does not parse. `.version_line` is an
# injected seam for tests.
.typst_version <- function(bin = .typst_bin(), .version_line = NULL) {
  line <- .version_line
  if (is.null(line)) {
    if (is.null(bin)) {
      return(NA)
    }
    line <- tryCatch(
      suppressWarnings(
        system2(
          bin$cmd,
          c(bin$args, "--version"),
          stdout = TRUE,
          stderr = TRUE
        )
      )[1L],
      error = function(e) NA_character_
    )
  }
  version <- .parse_version_banner(line, "typst (\\d+\\.\\d+(\\.\\d+)?)")
  if (is.na(version)) {
    return(NA)
  }
  numeric_version(version)
}

# Font families the discovered typst binary can see (`typst fonts`
# prints one family name per line, including the faces embedded in the
# binary itself). Both streams are captured and merged: the standalone
# binary prints the list on stdout, but Quarto's `quarto typst fonts`
# wrapper relays it on stderr. Returns a character vector, or NULL
# when the binary is absent or the call fails. `.lines` is an injected
# seam for tests.
.typst_fonts <- function(bin = .typst_bin(), .lines = NULL) {
  lines <- .lines
  if (is.null(lines)) {
    if (is.null(bin)) {
      return(NULL)
    }
    lines <- tryCatch(
      suppressWarnings(
        system2(bin$cmd, c(bin$args, "fonts"), stdout = TRUE, stderr = TRUE)
      ),
      error = function(e) NULL
    )
    if (is.null(lines)) {
      return(NULL)
    }
  }
  lines <- trimws(as.character(lines))
  lines[nzchar(lines)]
}

# ---------------------------------------------------------------------
# Backend entry — receives the resolved grid + a writable file path
# ---------------------------------------------------------------------

# Render `grid` to a PDF file. Writes the Typst source to a tempfile
# (via backend_typst, which also writes any figure sidecars next to
# it — typst resolves relative paths against the SOURCE file, so no
# working-directory change is needed, unlike latexmk). Returns the
# file path invisibly.
backend_typst_pdf <- function(grid, file, .compile = .tabular_typst_compile) {
  # Force the target path BEFORE any directory bookkeeping: `file` may
  # arrive as an unevaluated promise over a relative path.
  force(file)
  bin <- .typst_bin()
  if (is.null(bin)) {
    .typst_missing_abort()
  }

  call <- rlang::caller_env()
  # typst falls back on a missing font family SILENTLY in the PDF and
  # only notes it on stderr; surface those notes loudly so a layout
  # rendered in the wrong face is never a quiet defect.
  compile <- function(typ_file, file) {
    out <- .compile(typ_file, file)
    .typst_warn_unknown_fonts(out, .typst_font_chains(typ_file))
    out
  }
  .compile_pdf_source(
    grid = grid,
    file = file,
    compile = compile,
    write_source = backend_typst,
    src_name = "tabular.typ",
    dir_pattern = "tabular_typst_",
    on_error = function(e) .typst_compile_abort(e, bin, call = call)
  )
  invisible(file)
}

# Internal compile seam over the typst binary, injected as the
# `.compile` default so tests can pass a fake without mocking (the
# covr-safe pattern shared with `backend_pdf()`). Captures the merged
# compiler output; a non-zero exit becomes an error carrying that
# output, and a clean exit returns it (the caller scans it for font
# warnings). The body only runs with a real typst install (exercised by
# the binary-gated end-to-end compile tests), so it is excluded from
# coverage.
.tabular_typst_compile <- function(typ_file, file) {
  # nocov start
  bin <- .typst_bin()
  out <- suppressWarnings(
    system2(
      bin$cmd,
      c(bin$args, "compile", shQuote(typ_file), shQuote(file)),
      stdout = TRUE,
      stderr = TRUE
    )
  )
  status <- attr(out, "status") %||% 0L
  if (!identical(as.integer(status), 0L)) {
    stop(paste(out, collapse = "\n"))
  }
  out
  # nocov end
}

# Extract the distinct family names from typst's
# "unknown font family: <name>" compiler notes and surface the
# USER-NAMED ones as ONE loud warning. Members of the fabricated
# generic fallback chains (the cross-OS mono / serif / sans stacks the
# resolver appends for `"mono"` etc.) are expected to be partially
# absent on any one OS — every backend silently walks past them to the
# next face, so a note about them is noise, not a defect. Only a
# family the user actually named (a custom face or an explicit stack
# entry) that typst cannot see warrants the warning. No matching
# lines -> silent. A family that stands in `chains` behind one that typst
# did find was never needed, and is left out as well.
.typst_warn_unknown_fonts <- function(output, chains = list()) {
  if (!is.character(output) || length(output) == 0L) {
    return(invisible(NULL))
  }
  m <- regmatches(
    output,
    regexpr("unknown font family: .+$", output)
  )
  fams <- unique(sub("^unknown font family: ", "", m))
  fams <- trimws(fams[nzchar(fams)])
  needed <- vapply(
    tolower(fams),
    function(f) {
      ahead <- lapply(chains, \(x) x[seq_len(match(f, x, nomatch = 0L))])
      ahead <- ahead[lengths(ahead) > 0L]
      length(ahead) == 0L ||
        any(vapply(ahead, \(x) all(x %in% tolower(fams)), NA))
    },
    NA
  )
  fams <- fams[needed]
  fams <- fams[!tolower(fams) %in% tolower(.typst_fallback_families())]
  if (length(fams) == 0L) {
    return(invisible(NULL))
  }
  cli::cli_warn(
    c(
      "Typst could not find {length(fams)} font famil{?y/ies}: {.val {fams}}.",
      "i" = "The PDF fell back to the next family in the chain (or typst's default face), so the layout may not match other backends.",
      "i" = "Run {.run tabular::check_setup()} to audit the typst toolchain and font chain."
    ),
    class = "tabular_warning_backend"
  )
  invisible(NULL)
}

# The font lists written into a Typst source file, in lower case.
.typst_font_chains <- function(file) {
  text <- readLines(file, encoding = "UTF-8", warn = FALSE)
  lists <- unique(unlist(regmatches(
    text,
    gregexpr("font: \\([^)]*\\)", text)
  )))
  lapply(lists, function(x) {
    tolower(gsub("\"", "", unlist(regmatches(x, gregexpr("\"[^\"]+\"", x)))))
  })
}

# Every family the resolver can FABRICATE as a fallback: the union of
# the generic mono / serif / sans chains for the typst backend. A
# missing member of these chains is normal cross-OS variance (the
# chains exist precisely so the next face steps in), never worth a
# warning.
.typst_fallback_families <- function() {
  unique(unlist(
    lapply(c("mono", "serif", "sans"), .compose_generic_chain, "typst"),
    use.names = FALSE
  ))
}

# Abort when no typst binary can be found at all.
.typst_missing_abort <- function(call = rlang::caller_env(2L)) {
  cli::cli_abort(
    c(
      "PDF compilation via Typst failed.",
      "x" = "No typst compiler found: neither {.code typst} nor {.code quarto} is on the {.envvar PATH}.",
      "i" = "Install Quarto (>= 1.4, which bundles typst) from {.url https://quarto.org}, or the standalone typst binary from {.url https://github.com/typst/typst}.",
      "i" = "With a TeX installation present you can compile via LaTeX instead: {.code emit(spec, \"out.pdf\", format = \"latex\")}.",
      "i" = "Fallback: render to HTML or RTF instead via {.code emit(spec, \"out.html\")} or {.code emit(spec, \"out.rtf\")}."
    ),
    class = "tabular_error_backend",
    call = call
  )
}

# Surface a friendly cli error when the typst compile fails. An old
# binary (below the 0.11 floor) is the one failure a source fix cannot
# remedy, so that branch wins; otherwise the compiler's own message
# (which carries file/line context) is surfaced verbatim. `.version`
# is an injected seam for tests.
.typst_compile_abort <- function(
  err,
  bin = NULL,
  .version = NULL,
  call = rlang::caller_env(2L)
) {
  msg <- conditionMessage(err)
  version <- .version %||% .typst_version(bin)
  min_version <- .tabular_min_typst_version
  too_old <- !identical(version, NA) &&
    version < numeric_version(min_version)

  hints <- if (too_old) {
    c(
      "x" = "The typst binary is version {version}; tabular requires typst >= {min_version}.",
      "i" = "Update Quarto to >= 1.6 (which bundles a newer typst), or install a current standalone typst from {.url https://github.com/typst/typst}."
    )
  } else {
    c(
      "x" = "The typst compiler reported:",
      " " = "{msg}"
    )
  }

  cli::cli_abort(
    c(
      "PDF compilation via Typst failed.",
      hints,
      "i" = "Run {.run tabular::check_setup()} to audit the typst toolchain.",
      "i" = "With a TeX installation present you can compile via LaTeX instead: {.code emit(spec, \"out.pdf\", format = \"latex\")}.",
      "i" = "Fallback: render to HTML or RTF instead via {.code emit(spec, \"out.html\")} or {.code emit(spec, \"out.rtf\")}."
    ),
    class = "tabular_error_backend",
    call = call
  )
}

# ---------------------------------------------------------------------
# The Typst part of check_setup()
# ---------------------------------------------------------------------

# Whether there is a typst compiler, its version, and which fonts of
# `preset` it can see. Typst replaces a missing font without an error.
.check_typst <- function(preset, quiet = FALSE) {
  bin <- .typst_bin()
  version <- .typst_version(bin)
  command <- if (is.null(bin)) {
    NA_character_
  } else {
    paste(c(basename(bin$cmd), bin$args), collapse = " ")
  }
  fonts <- .typst_fonts(bin)
  chain <- .resolve_font_stack(
    .effective_font_family(preset),
    "typst"
  )
  available <- if (is.null(fonts)) {
    rep(NA, length(chain))
  } else {
    tolower(chain) %in% tolower(fonts)
  }
  out <- data.frame(
    font = chain,
    available = available,
    row.names = NULL,
    stringsAsFactors = FALSE
  )
  attr(out, "typst_version") <- version
  attr(out, "typst_command") <- command

  if (!quiet) {
    .check_typst_report(out, version = version, command = command)
  }
  invisible(out)
}

# Print the cli report for a .check_typst() result data frame.
.check_typst_report <- function(out, version = NA, command = NA_character_) {
  min_version <- .tabular_min_typst_version
  too_old <- !identical(version, NA) &&
    version < numeric_version(min_version)
  cli::cli_h3("Typst toolchain for PDF output")
  bin_line <- if (is.na(command)) {
    "x typst compiler (neither {.code typst} nor {.code quarto} on the PATH)"
  } else if (too_old) {
    "x {command} {version} (tabular requires typst >= {min_version})"
  } else if (identical(version, NA)) {
    "? {command} (version could not be determined)"
  } else {
    "v {command} {version}"
  }
  cli::cli_text(paste0("  ", bin_line))
  .check_report_status_lines(out$font, out$available, prefix = "font ")

  if (is.na(command)) {
    cli::cli_alert_warning(
      "No typst compiler found; {.code emit(spec, \"out.pdf\", format = \"typst\")} cannot run."
    )
    cli::cli_text(
      "Install Quarto (>= 1.4, which bundles typst) from {.url https://quarto.org}, or the standalone typst binary from {.url https://github.com/typst/typst}."
    )
    return(invisible(NULL))
  }
  if (too_old) {
    cli::cli_alert_warning(
      "typst {version} is older than tabular's floor ({min_version}); compiles will fail on the table constructs the backend emits."
    )
    cli::cli_text(
      "Update Quarto to >= 1.6, or install a current standalone typst."
    )
  }
  # The chain is a FALLBACK chain: typst renders in the first family
  # it can see, so missing later (or earlier, already-skipped) members
  # are normal cross-OS variance, not defects. Ready as soon as any
  # family resolves; alarm only when none do or the list is unreadable.
  hit <- which(.is_true_vec(out$available))
  if (length(hit) > 0L) {
    if (!too_old) {
      cli::cli_alert_success(
        "Typst is ready; PDFs render in {.val {out$font[[hit[[1L]]]]}} (the first available family of the chain)."
      )
    }
    return(invisible(NULL))
  }
  if (anyNA(out$available)) {
    cli::cli_alert_warning(
      "The typst font list could not be read, so font availability is unknown; typst substitutes its embedded default face for any missing family."
    )
    return(invisible(NULL))
  }
  cli::cli_alert_warning(
    "No family of the configured chain is visible to typst; PDFs render in typst's embedded default face."
  )
  cli::cli_text(
    "Install one of the chain families, or point typst at a font directory via the {.envvar TYPST_FONT_PATHS} environment variable."
  )
  invisible(NULL)
}

# ---------------------------------------------------------------------
# Register with the backend dispatcher
# ---------------------------------------------------------------------

.register_backend("typst_pdf", backend_typst_pdf)
