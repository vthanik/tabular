# fonts.R — cross-platform font handling for tabular's backends.
#
# Three input shapes for `preset@font_family` (and any other slot
# that takes a font specification):
#
#   1. Generic family   — `"serif"` / `"sans"` / `"mono"` (or the
#      CSS aliases `"sans-serif"` / `"monospace"`). The resolver
#      returns the canonical fallback chain for that category,
#      tailored to each backend.
#
#   2. Single named font — `"Courier New"`, `"Inter"`, etc. The
#      resolver returns just that name. The consuming app
#      (browser, LaTeX engine, Word) picks its own default if the
#      named font is missing on the consumer's machine.
#
#   3. Explicit stack    — `c("Courier New", "mono")` etc. The
#      user owns the chain (gt-style). The resolver returns the
#      stack verbatim, suitable for the backend's font-stack
#      syntax (CSS list, fontspec cascade, RTF font table, ...).
#
# No heuristic "is this a known mono font?" lookup — too fragile
# (Cascadia? Iosevka? PT Mono?). Either the user names the
# category (`"mono"`) or hands us the chain.

# ---------------------------------------------------------------------
# Generic-family identification
# ---------------------------------------------------------------------

# The five generic family keywords we recognise. CSS aliases
# `sans-serif` / `monospace` normalise to `sans` / `mono`. Anything
# else is treated as a specific font name.
.tabular_generic_families <- c(
  "serif",
  "sans",
  "sans-serif",
  "mono",
  "monospace"
)

# Normalise CSS aliases to the canonical short form used by the
# per-backend stack tables.
.normalize_generic <- function(name) {
  switch(
    name,
    `sans-serif` = "sans",
    monospace = "mono",
    name
  )
}

.is_generic_family <- function(name) {
  length(name) == 1L && name %in% .tabular_generic_families
}

# ---------------------------------------------------------------------
# Shared per-generic chains (consumer-desktop-first)
# ---------------------------------------------------------------------

# Chain priority for every generic family: lead with the Microsoft
# Office face (Times New Roman / Arial / Courier New) — installed on
# every Windows and macOS machine, i.e. wherever an RTF / DOCX / PDF
# is actually opened and reviewed — then the PostScript legacy name,
# then the two Linux-server fallbacks: the URW/Nimbus clone
# (ghostscript's Core-35 set — Nimbus Roman / Nimbus Sans / Nimbus
# Mono PS — shipped as OpenType on virtually every Linux distro, and
# often the ONLY Core-metric face a locked-down corporate compute
# image has), then the Liberation face (Red Hat's metric-compatible set,
# shipped on Posit Workbench, Citrix, RStudio Server). Every link is
# metric-compatible with the Office face by design, so whichever end
# of the chain resolves, the layout (line breaks, decimal alignment,
# page breaks) is identical. Leading with the Office face means Word
# shows a font the reviewer actually has in its font menu instead of
# a phantom "Nimbus Mono PS"; on a headless Linux box without the
# Office fonts the chain falls through with the same metrics.
#
# Per-backend tails are appended in `.resolve_font_stack`:
#   * HTML adds the CSS generic family (`serif` / `sans-serif` /
#     `monospace`) so the browser closes the chain with its own
#     class-appropriate default.
#   * LaTeX adds TeX Gyre (every TeX distribution ships it) and
#     Latin Modern (LaTeX always has it as the ultimate fallback).
#     The xelatex `\IfFontExistsTF` cascade walks the chain at
#     compile time.
#   * RTF appends nothing — the consuming app handles substitution
#     when the named face is missing (and we emit `\*\falt` so it
#     can pick the next chain entry explicitly).
.stack_serif <- c(
  "Times New Roman",
  "Times",
  "Nimbus Roman",
  "Liberation Serif"
)
.stack_sans <- c("Arial", "Helvetica", "Nimbus Sans", "Liberation Sans")
.stack_mono <- c(
  "Courier New",
  "Courier",
  "Nimbus Mono PS",
  "Liberation Mono"
)

# Backend tails — appended after the shared chain so the backend's
# native fallback layer always closes the chain. The LaTeX tail
# leads with TeX Gyre (ships with every TeX distribution including
# the minimal tinytex bundle) and ends with Latin Modern (LaTeX's
# guaranteed default — compile cannot fail with this leaf).
.latex_tail_serif <- c("TeX Gyre Termes", "Latin Modern Roman")
.latex_tail_sans <- c("TeX Gyre Heros", "Latin Modern Sans")
.latex_tail_mono <- c("TeX Gyre Cursor", "Latin Modern Mono")
.html_tail_serif <- "serif"
.html_tail_sans <- "sans-serif"
.html_tail_mono <- "monospace"
# Typst tails end in faces the typst compiler EMBEDS (no install needed
# anywhere): Libertinus Serif (>= 0.13; "Linux Libertine" is the same
# face's pre-0.13 name, listed second so older binaries resolve it too),
# New Computer Modern, and DejaVu Sans Mono. Typst bundles no sans face,
# so the sans chain has no guaranteed leaf; typst falls back to its
# global default (Libertinus Serif) silently — `.check_typst()` surfaces
# the gap loudly.
.typst_tail_serif <- c(
  "Libertinus Serif",
  "Linux Libertine",
  "New Computer Modern"
)
.typst_tail_sans <- character()
.typst_tail_mono <- "DejaVu Sans Mono"

# ---------------------------------------------------------------------
# Named-font alias table for the PS-era four
# ---------------------------------------------------------------------

# The four PostScript-era font names (Times / Arial / Helvetica /
# Courier) and their Microsoft `_New` variants are intent aliases
# for the corresponding generic family. When the user writes
# `font_family = "Times"` they mean "Times-like rendering" — and on
# a Linux server with no Times installed, the only way to honour
# that intent is to expand to the serif chain (Liberation Serif is
# metric-compatible, so the rendering is layout-identical).
#
# The alias path triggers ONLY for length-1 inputs. Users who
# genuinely mean "Times only, fail if absent" pass an explicit
# length>1 vector — `c("Times", "Times")` — which the resolver
# returns verbatim without consulting the alias table.
.font_name_aliases <- list(
  "Times" = "serif",
  "Times New Roman" = "serif",
  "Arial" = "sans",
  "Helvetica" = "sans",
  "Courier" = "mono",
  "Courier New" = "mono"
)

# Font names go into every file as they are, so they hold no character that
# a format gives a meaning to. No real font name has one.
.is_font_name <- function(x) {
  !grepl("[][\\\\{}\"<>;$%#&~^`|]|[[:cntrl:]]", x)
}

# Look up the generic family for a named font, or return NULL when
# the name has no alias entry.
.resolve_font_alias <- function(name) {
  if (length(name) != 1L) {
    return(NULL)
  }
  .font_name_aliases[[name]]
}

# Per-backend tail for a generic family. Appended after the shared
# core (generic path) or after a recognised named face + its
# fallback (named-face path), so the backend's native fallback layer
# always closes the chain.
.backend_tail <- function(fam, backend) {
  switch(
    backend,
    latex = switch(
      fam,
      serif = .latex_tail_serif,
      sans = .latex_tail_sans,
      mono = .latex_tail_mono
    ),
    html = switch(
      fam,
      serif = .html_tail_serif,
      sans = .html_tail_sans,
      mono = .html_tail_mono
    ),
    typst = switch(
      fam,
      serif = .typst_tail_serif,
      sans = .typst_tail_sans,
      mono = .typst_tail_mono
    ),
    # RTF + unknown backends: no tail (consuming app handles
    # substitution; RTF also gets explicit \*\falt in the font
    # table).
    character()
  )
}

# Compose the resolved chain for a generic family + backend. Shared
# core + per-backend tail. Used by `.resolve_font_stack` for both
# the generic-family path and the alias-hit path.
.compose_generic_chain <- function(fam, backend) {
  core <- switch(
    fam,
    serif = .stack_serif,
    sans = .stack_sans,
    mono = .stack_mono
  )
  c(core, .backend_tail(fam, backend))
}

# ---------------------------------------------------------------------
# Public resolver
# ---------------------------------------------------------------------

# Resolve a `font_family` input to the per-backend fallback chain.
# Returns a character vector of font names in priority order.
#
# Five branches, in dispatch order:
#   1. Empty / NULL  -> normalise to `"mono"`.
#   2. Length > 1    -> explicit stack; a generic family in it becomes
#                       its chain, every other name stays verbatim and
#                       the alias table is NOT consulted (escape hatch
#                       for users who want exact-name semantics).
#   3. Generic family (`serif` / `sans` / `mono` + CSS aliases) ->
#                       shared chain + backend tail.
#   4. Aliased name (Times / Arial / Helvetica / Courier and the
#      `_New` variants) -> resolve via alias to the generic chain
#      (same path as 3).
#   5. Any other named font (Inter / IBM Plex Mono / Source Code Pro
#      / sponsor-specific face) -> emit verbatim, no fallback. The
#      consuming app substitutes if the name is not installed.
.resolve_font_stack <- function(font_family, backend) {
  if (length(font_family) == 0L) {
    font_family <- "mono"
  }
  # Explicit stack: names stay as they are, without alias lookup. A generic
  # family stands for its chain, since no format has a font called "sans".
  if (length(font_family) > 1L) {
    font_family <- as.character(font_family)
    chain <- lapply(font_family, \(f) {
      if (!.is_generic_family(f)) {
        return(f)
      }
      setdiff(
        .compose_generic_chain(.normalize_generic(f), backend),
        font_family
      )
    })
    return(unlist(chain))
  }
  # Single value path.
  if (.is_generic_family(font_family)) {
    fam <- .normalize_generic(font_family)
    return(.compose_generic_chain(fam, backend))
  }
  alias <- .resolve_font_alias(font_family)
  if (!is.null(alias)) {
    return(.compose_generic_chain(alias, backend))
  }
  # Named font, no alias, no fallback fabricated.
  as.character(font_family)
}

# ---------------------------------------------------------------------
# Generic-class classifier — single source of truth for Word formats
# ---------------------------------------------------------------------

# Classify a font specification (a resolved stack, a generic keyword, or
# an alias-named PS face) into ONE of "mono" / "serif" / "sans". This is
# the SSOT both Word-family backends consult so RTF and DOCX classify a
# given `font_family` identically: RTF maps the result to its family
# class (`mono` -> `\fmodern`, `serif` -> `\froman`, `sans` -> `\fswiss`)
# and DOCX to its OOXML class (`modern` / `roman` / `swiss`).
#
# Resolution: membership in the shared metric-compatible cores wins
# first (mono before serif before sans, matching the package default) --
# and since every PS-era alias name is itself a core member, an aliased
# face classifies here too. A literal generic keyword anywhere in the
# stack is the next signal. A spec with no recognisable signal returns
# NA so each backend applies its own unclassified default (RTF ->
# `\froman`, the serif fallback; DOCX -> `swiss`) without this helper
# having to pick a class it cannot justify.
.font_generic_class <- function(stack) {
  if (any(stack %in% .stack_mono)) {
    return("mono")
  }
  if (any(stack %in% .stack_serif)) {
    return("serif")
  }
  if (any(stack %in% .stack_sans)) {
    return("sans")
  }
  generics <- vapply(
    stack,
    function(f) {
      if (.is_generic_family(f)) {
        return(.normalize_generic(f))
      }
      # A PS-era alias (Times / Arial / Courier and _New variants) is
      # already a member of a metric-compatible core above, so it is
      # caught by the membership checks and never reaches here. Anything
      # else is an arbitrary named font with no class signal -> NA, so
      # each backend applies its own unclassified default.
      NA_character_
    },
    character(1L)
  )
  generics <- generics[!is.na(generics)]
  if (length(generics) > 0L) {
    return(generics[[1L]])
  }
  NA_character_
}

# ---------------------------------------------------------------------
# CSS name quoting helper used by backend_html
# ---------------------------------------------------------------------

# Quote a CSS font-family name when it contains whitespace OR is a
# multi-word display name. CSS generics (`serif`, `sans-serif`,
# `monospace`, `system-ui`, `ui-monospace`, `-apple-system`) and
# single-word names render unquoted.
.html_quote_font <- function(name) {
  if (
    name %in%
      c(
        "serif",
        "sans-serif",
        "monospace",
        "cursive",
        "fantasy",
        "system-ui",
        "ui-monospace",
        "ui-serif",
        "ui-sans-serif",
        "-apple-system"
      )
  ) {
    return(name)
  }
  if (grepl("[[:space:]]", name)) {
    return(sprintf("\"%s\"", name))
  }
  name
}

# ---------------------------------------------------------------------
# The font part of check_setup()
# ---------------------------------------------------------------------

# The fonts of `preset` for each format that names fonts, and whether this
# computer has them. NULL without the systemfonts package.
.check_fonts <- function(preset, quiet = FALSE) {
  fam <- preset@font_family
  if (!quiet) {
    cli::cli_h3("Fonts for {.code font_family = {format(fam)}}")
  }
  if (!rlang::is_installed("systemfonts")) {
    if (!quiet) {
      cli::cli_text(
        "  ? Install the {.pkg systemfonts} package to check them."
      )
    }
    return(NULL)
  }
  out <- lapply(c("html", "latex", "rtf"), function(backend) {
    chain <- .resolve_font_stack(fam, backend)
    status <- lapply(chain, .font_status)
    if (!quiet) {
      cli::cli_text("{.strong {backend}}")
      for (k in seq_along(chain)) {
        cli::cli_text("  {status[[k]]$marker} {chain[[k]]}{status[[k]]$note}")
      }
    }
    data.frame(
      format = backend,
      font = chain,
      installed = vapply(status, \(x) x$marker != "x", NA)
    )
  })
  do.call(rbind, out)
}

# Report whether a single font name is locally available. Returns
# `list(marker, note)` for the cli printer.
.font_status <- function(name) {
  if (
    name %in%
      c(
        "serif",
        "sans",
        "sans-serif",
        "mono",
        "monospace",
        "system-ui",
        "ui-monospace",
        "ui-serif",
        "ui-sans-serif",
        "-apple-system",
        "cursive",
        "fantasy"
      )
  ) {
    return(list(marker = "o", note = " (generic, always available)"))
  }
  # systemfonts::system_fonts() returns a data frame of every
  # installed font on the machine; check the `family` column for
  # a case-insensitive exact match. Cheaper + more reliable than
  # match_fonts() (which always returns *some* path even when no
  # family matches — it falls back to a sensible default).
  installed <- tryCatch(
    systemfonts::system_fonts(),
    error = function(e) NULL
  )
  if (
    !is.null(installed) &&
      "family" %in% names(installed) &&
      tolower(name) %in% tolower(installed$family)
  ) {
    return(list(marker = "v", note = ""))
  }
  list(marker = "x", note = " (not on this machine)")
}
