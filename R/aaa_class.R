# aaa_class.R — S7 class declarations for tabular's internal IR.
#
# Loaded first (aaa_ prefix) so subsequent files can register methods
# against these classes. The IR is display-side only: pre-summarised
# data in, rendered file out. We DO NOT model aggregation, filtering,
# weighting, or row-generating subtotals — users do that upstream.
#
# Conventions follow ggplot2 (rstudio/ggplot2/R/all-classes.R) and
# S7 best practice: one class per concept, typed properties, no
# methods on the class itself (dispatch via `S7::method(generic,
# class) <- ...` in dedicated files).
#
# Reference: ~/.claude/projects/.../memory/reference_proc_report_bible.md
# and the package boundary memo (feedback_package_boundary.md).

# ---------------------------------------------------------------------
# Helper enums (character vectors used by validators)
# ---------------------------------------------------------------------

# Cross-platform single-quote wrapper for values in error messages.
# Base R's `shQuote()` defaults to `type = "sh"` on Unix (single
# quotes) and `type = "cmd"` on Windows (double quotes), which makes
# snapshot tests fail on the Windows CI runner. Force "sh" here so
# every validator emits stable single-quoted output regardless of OS.
.sh_quote <- function(x) shQuote(x, type = "sh")

# Recognised values for `row_group_spec@display` (set table-wide via
# `group_rows(display = )`, a single value). Controls how the grouping
# keys' unique values render in the body:
#
#   "section" (default) — each unique value emits as a section
#                         header row spanning the visible columns;
#                         the source column is hidden from the body.
#                         Matches the canonical submission shape
#                         used by every clinical-TFL house template.
#   "collapse"          — column stays visible; repeated values are
#                         suppressed (only the first row of each
#                         value shows the label).
#   "repeat"            — column stays visible; every row repeats
#                         the value (no suppression).
#
# A break-only key (no header, hidden, contributes only group
# transitions -- skip spacers, decimal sections, panel-stub exclusion)
# is expressed by `col_spec(visible = FALSE)` on the key, NOT a display
# mode. This replaced the former "none" display value.
.col_group_display_values <- c(
  "section",
  "collapse",
  "repeat"
)
.align_values <- c("left", "center", "right", "decimal")

# Predicate for the "auto" width sentinel. `col_spec@width` is
# polymorphic: literal "auto" (default), positive numeric (inches),
# parseable dim string ("2.5in" / "60mm"), or percent string ("30%").
# NA / NULL are rejected by the validator — there is no NA-aware
# path anymore.
.is_auto_width <- function(x) {
  identical(x, "auto")
}
.orientation_values <- c("portrait", "landscape")
.paper_size_values <- c("letter", "a4")
.align_anchor_values <- c("left", "center", "right")
.valign_values <- c("top", "middle", "bottom")
# Decimal-padding metric. "afm" (default) counts pads via the bundled
# Core AFM em-widths so alignment is width-exact in proportional fonts;
# "chars" counts every glyph as one pad unit (exact in monospace only).
.decimal_metrics_values <- c("chars", "afm")
.chrome_onscreen_values <- c("auto", "off")
.whitespace_values <- c("preserve", "collapse")
.footnote_markers_values <- c("letters", "numbers", "symbols")

# Recognised values for `preset_spec@width_mode`. Table-level
# column-sizing policy that mirrors Word's Table Layout menu
# (Auto-fit Contents / Auto-fit Window / Fixed Column Width):
#
#   "content" (default) — Each column auto-sized to max(body, header).
#                         The table doesn't fill the page. Today's
#                         behavior; equivalent to Word's "Auto-fit
#                         Contents".
#   "window"            — Auto-sized columns are scaled proportionally
#                         to their natural width to fill the residual
#                         page width. Pinned and percent columns keep
#                         their pins; the rest share what's left in
#                         proportion to their content. Word's "Auto-fit
#                         Window".
#   "fixed"             — Use only explicit per-column widths.
#                         Auto-sized columns collapse to the minimum
#                         (`.min_auto_width_in`). The table doesn't
#                         auto-expand. Word's "Fixed Column Width".
.preset_width_mode_values <- c("content", "window", "fixed")

# Recognised line styles on the border_{side}_style scalars. "none"
# is the explicit clear-this-border sentinel. "dashdot" is the SAS-ODS
# extension we lift verbatim. Per-side triples are the sole border
# representation; there are no Boolean rule_*/border_left/right knobs.
.border_style_values <- c(
  "solid",
  "dashed",
  "dotted",
  "double",
  "dashdot",
  "none"
)

# Recognised surface keys on `preset_spec@fonts`. Each surface gets
# a named list (family / size / weight); the engine_style cascade
# applies it to the cells in that surface as a theme-default layer.
.preset_font_surfaces <- c(
  "body",
  "header",
  "titles",
  "footnotes",
  "subgroup"
)

# The `preset(colors = list(...))` knob is region-keyed: one entry per
# surface, each a named list of the two tokens below. Lowers through
# `.preset_args_to_layers()` to `color` / `background` attributes on
# the matching `cells_<surface>()` location.
.preset_color_surfaces <- c(
  "body",
  "header",
  "titles",
  "footnotes",
  "subgroup"
)
.preset_color_tokens <- c(
  "text",
  "background"
)

# Recognised surface keys on `preset_spec@padding`. Numeric points;
# a scalar applies symmetrically to all four sides; a named list of
# top/right/bottom/left gives granular control.
.preset_padding_surfaces <- c(
  "body",
  "header",
  "titles",
  "footnotes",
  "subgroup"
)

# Recognised keys for the `preset(alignment = list(...))` knob. Each
# entry pairs with a value-set drawn from `.align_anchor_values`
# (left/center/right) for `_halign` and `.valign_values`
# (top/middle/bottom) for `_valign`. Every key is scalar-only after
# the Task 4/5 cut — vector-form alignment (per-title-line halign)
# is no longer expressible at the cascade surface.
.preset_alignment_keys_halign <- c(
  "title_halign",
  "footnote_halign",
  "subgroup_halign",
  "header_halign",
  "body_halign"
)
.preset_alignment_keys_valign <- c(
  "title_valign",
  "footnote_valign",
  "subgroup_valign",
  "header_valign",
  "body_valign"
)
.preset_alignment_keys <- c(
  .preset_alignment_keys_halign,
  .preset_alignment_keys_valign
)

# Recognised inline-formatting run types. Each element of an
# `inline_ast@runs` list is a named-list record with a `type` field
# drawn from this set. Backends iterate the runs and emit
# destination-specific markup.
.inline_run_types <- c(
  "plain",
  "bold",
  "italic",
  "sup",
  "sub",
  "code",
  "link",
  "span",
  "newline"
)

# ---------------------------------------------------------------------
# col_spec — per-column display DSL (see properties below for the full
# field set; the user-facing args are documented on col_spec())
# ---------------------------------------------------------------------
#
# The S7 class binding is .col_spec_class (internal); the user-facing
# constructor `col_spec()` lives in R/col_spec.R and wraps this with
# cli-friendly tabular_error_input errors.

#' tabular S7 classes
#'
#' S7 class definitions backing tabular's display-side IR. Users do
#' not construct these directly except for [`col_spec()`]; every
#' other class is built and chained by the verb pipeline
#' ([`tabular()`] -> [`cols()`] -> [`headers()`] -> [`sort_rows()`]
#' -> [`style()`] -> [`paginate()`] -> [`preset()`] -> [`as_grid()`]
#' / [`emit()`]).
#'
#' @details
#'
#' The class set is intentionally small (~11 concepts) so the IR
#' fits in one mental model:
#'
#' | class               | role                                                  | constructor                       |
#' |---------------------|-------------------------------------------------------|-----------------------------------|
#' | `tabular_spec`      | root container; carries data + every other spec slot  | [`tabular()`]                     |
#' | `col_spec`          | per-column DSL (label, format, align, width, ...)     | [`col_spec()`]                    |
#' | `header_node`       | one node in the multi-level header tree               | internal — built by [`headers()`] |
#' | `sort_spec`         | sort keys + per-key direction                         | internal — built by [`sort_rows()`]|
#' | `row_group_spec`    | row-grouping plan (keys + per-key display / skip)     | internal — built by [`group_rows()`]|
#' | `style_node`        | one resolved style attribute set (per-cell)           | internal — built by [`style()`]   |
#' | `style_layer`       | one `tabular_location` + style_node                   | internal — built by [`style()`]   |
#' | `style_spec`        | the cascade root (defaults + cols + headers + layers) | internal — built by [`style()`]   |
#' | `pagination_spec`   | page-split policy (keep_together, panels, floors)     | internal — built by [`paginate()`]|
#' | `preset_spec`       | render geometry (paper, orientation, font, margins)   | internal — built by [`preset()`]  |
#' | `inline_ast`        | parsed inline-formatting AST (runs of bold / sup / …) | internal — built by `.parse_inline()`|
#' | `tabular_grid`      | resolved per-page cells + ASTs + styles + headers     | [`as_grid()`]                     |
#'
#' Every spec slot is typed: a verb that would mutate a slot to an
#' invalid value fails at construction time (the S7 validator runs
#' as a last-line defense behind the cli-friendly verb-level
#' validators).
#'
#' **Class predicates.** Each class has a matching `is_<name>()`
#' predicate; see [`tabular_predicates`] for the full list.
#'
#' @seealso
#' **Class predicates:** [`tabular_predicates`].
#'
#' **Pipeline entry verbs:** [`tabular()`], [`as_grid()`],
#' [`emit()`].
#'
#' @keywords internal
#' @name tabular_classes
NULL

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
.col_spec_class <- S7::new_class(
  "col_spec",
  package = "tabular",
  properties = list(
    name = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    label = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    # @label_deferred — internal flag. TRUE when `label` carries a
    # `{.name}` / `{.col}` token whose interpolation was deferred at
    # `col_spec()` construction (the column name is not yet bound).
    # `cols()` / `cols_apply()` resolve it per column at stamp time
    # (`.resolve_deferred_label()`), then clear the flag. Never TRUE on
    # a spec the user can observe after stamping.
    label_deferred = S7::new_property(
      S7::class_logical,
      default = FALSE
    ),
    format = S7::class_any,
    # @visible — NA (default) is the merge "unset" sentinel; the engine
    # finalize pass (.finalize_cols / .finalize_one) resolves it to TRUE
    # before any reader runs. TRUE / FALSE are explicit and mergeable, so
    # a later cols() call can re-show a hidden column with visible = TRUE.
    visible = S7::new_property(
      S7::class_logical,
      default = NA
    ),
    width = S7::new_property(
      S7::class_any,
      default = "auto"
    ),
    # Immutable snapshot of the user-supplied `width` value. Set
    # once by `col_spec()`; never mutated by `.resolve_col_widths()`
    # (which converts `width` to inch-resolved numeric for paper
    # backends). The HTML backend reads `width_user` to detect
    # percent-string intent (e.g. "40%") and emit responsive
    # `<col style="width:40%"/>` instead of the inch fallback.
    width_user = S7::new_property(
      S7::class_any,
      default = "auto"
    ),
    align = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    valign = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    # @na_text — per-column NA token. NA_character_ (default) means
    # "inherit the preset's table-wide na_text"; any string (including
    # "") is an explicit override that wins over the preset.
    na_text = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    # @indent — cosmetic indent depth on THIS column's cell text.
    # Two modes by type:
    #   * numeric scalar N >= 0 — every body row is indented N levels
    #     (each level = `preset@indent_size` space-widths).
    #   * character(1) — name of a column in `spec@data` whose per-row
    #     integer / logical values drive the depth; the engine reads
    #     `spec@data[[indent]]` at resolve time, coerces each row to a
    #     non-negative integer, and prefixes that row's text + AST with
    #     `strrep(" ", preset@indent_size * depth)`. The referenced
    #     column is auto-hidden unless the user set `visible = TRUE`.
    # `NA` (the default) means no indent. An explicit `indent` on the
    # host column of a `group_rows(display = "section")` section
    # suppresses the section auto-indent (the user takes control of
    # depth).
    indent = S7::new_property(
      S7::class_any,
      default = NA
    )
  ),
  validator = function(self) {
    if (!is.na(self@align) && !(self@align %in% .align_values)) {
      return(paste0(
        "@align must be one of ",
        paste(.sh_quote(.align_values), collapse = ", "),
        "; got ",
        .sh_quote(self@align)
      ))
    }
    if (!is.na(self@valign) && !(self@valign %in% .valign_values)) {
      return(paste0(
        "@valign must be one of ",
        paste(.sh_quote(.valign_values), collapse = ", "),
        "; got ",
        .sh_quote(self@valign)
      ))
    }
    if (!.is_auto_width(self@width)) {
      # Reject the dropped NA / NULL escape hatches up front so
      # S7's coercion path doesn't try to feed a wrong-type value
      # into `.parse_dim`.
      if (
        is.null(self@width) || (length(self@width) == 1L && is.na(self@width))
      ) {
        return(
          "@width cannot be NA or NULL; use \"auto\" (default) or pin a value"
        )
      }
      # `.parse_dim` validates type + bounds + unit; if it doesn't
      # error, the value is well-formed. Catch its cli_abort and
      # surface a validator-flavoured message so S7's wrapper says
      # "object is invalid" instead of a raw cli error.
      parsed <- tryCatch(
        .parse_dim(self@width, allow_percent = TRUE),
        tabular_error_input = function(e) e
      )
      if (inherits(parsed, "tabular_error_input")) {
        return(conditionMessage(parsed))
      }
      # Column widths must be strictly positive.
      if (parsed$value <= 0) {
        return(
          "@width must be positive when set; use visible = FALSE to hide"
        )
      }
    }
    if (length(self@na_text) != 1L) {
      return("@na_text must be length 1")
    }
    if (length(self@indent) != 1L) {
      return("@indent must be length 1 (a count, a column name, or NA)")
    }
    if (!(length(self@indent) == 1L && is.na(self@indent))) {
      if (is.numeric(self@indent)) {
        if (
          !is.finite(self@indent) ||
            self@indent < 0 ||
            self@indent != as.integer(self@indent)
        ) {
          return("@indent count must be a non-negative whole number")
        }
      } else if (is.character(self@indent)) {
        if (!nzchar(self@indent)) {
          return("@indent column name must be non-empty")
        }
      } else {
        return("@indent must be a non-negative count, a column name, or NA")
      }
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# header_node — recursive multi-level header hierarchy
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
header_node <- S7::new_class(
  "header_node",
  package = "tabular",
  properties = list(
    label = S7::new_property(S7::class_character, default = NA_character_),
    span = S7::new_property(S7::class_character, default = character()),
    children = S7::new_property(S7::class_list, default = list())
  )
)

# ---------------------------------------------------------------------
# sort_spec
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
sort_spec <- S7::new_class(
  "sort_spec",
  package = "tabular",
  properties = list(
    by = S7::new_property(S7::class_character, default = character()),
    descending = S7::new_property(S7::class_logical, default = FALSE)
  )
)

# ---------------------------------------------------------------------
# row_group_spec — the table-level row-grouping plan
# ---------------------------------------------------------------------
#
# Built by group_rows() and stored on tabular_spec@row_groups. `by` is
# the ordered (outer -> inner) set of structural grouping key columns.
# `display` is one mode recycled across every key (the verb takes a
# single value). `skip` is a parallel per-key logical, recycled to
# length(by) by the verb from the user's key-name input (NA = "derive
# from display / break-only"). Row grouping is a table-level
# row-structure fact, not a per-column cosmetic — this class replaces
# the former col_spec usage / group_display / group_skip trio.

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
row_group_spec <- S7::new_class(
  "row_group_spec",
  package = "tabular",
  properties = list(
    by = S7::new_property(S7::class_character, default = character()),
    display = S7::new_property(S7::class_character, default = character()),
    # skip — NA per key means "derive": TRUE for a "section" key or a
    # break-only (visible = FALSE) key, FALSE for the visible column
    # modes. Resolved by .effective_row_group_skip() at engine time
    # (where column visibility is known), kept raw here so a later
    # group_rows() replacement sees what the user actually asked for.
    skip = S7::new_property(S7::class_logical, default = logical())
  ),
  validator = function(self) {
    if (anyNA(self@by) || any(!nzchar(self@by))) {
      return("@by must not contain NA or empty strings")
    }
    if (anyDuplicated(self@by) > 0L) {
      return("@by must not contain duplicated column names")
    }
    if (length(self@display) != length(self@by)) {
      return("@display must have one value per @by key")
    }
    if (
      anyNA(self@display) ||
        !all(self@display %in% .col_group_display_values)
    ) {
      return(paste0(
        "@display values must be one of ",
        paste(.sh_quote(.col_group_display_values), collapse = ", ")
      ))
    }
    if (length(self@skip) != length(self@by)) {
      return("@skip must have one value per @by key (TRUE / FALSE / NA)")
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# subgroup_spec — partition the report by one or more variables
# ---------------------------------------------------------------------
#
# When set on a tabular_spec, the engine partitions @data by the
# crossing of `@vars`, runs the full pipeline per group, and
# concatenates the resulting page sets with a hard page break
# between groups. Each page descriptor of the merged grid carries
# the per-group subgroup_value_str / subgroup_label_str so backends
# can emit the centred banner row above the column-header rule.

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
subgroup_spec <- S7::new_class(
  "subgroup_spec",
  package = "tabular",
  properties = list(
    by = S7::new_property(S7::class_character, default = character()),
    label = S7::class_any,
    big_n = S7::class_any,
    big_n_fmt = S7::class_any,
    # keep_empty — when TRUE, the engine retains every `by` crossing
    # combination even when it has zero data rows, rendering each as an
    # empty-state page with its banner. Default FALSE drops zero-N combos
    # (the prior behaviour). Only multi-variable crossings can produce
    # empty combos; a single-var partition never does.
    keep_empty = S7::new_property(S7::class_logical, default = FALSE)
  ),
  validator = function(self) {
    if (anyNA(self@by)) {
      return("@by must not contain NA")
    }
    if (length(self@keep_empty) != 1L || anyNA(self@keep_empty)) {
      return("@keep_empty must be a single TRUE or FALSE")
    }
    if (length(self@by) > 0L && any(!nzchar(self@by))) {
      return("@by must not contain empty strings")
    }
    if (!is.null(self@label)) {
      if (
        !is.character(self@label) ||
          length(self@label) != 1L ||
          is.na(self@label)
      ) {
        return(
          "@label must be NULL or a length-1 non-NA character (glue-style template)"
        )
      }
    }
    if (!is.null(self@big_n) && !is.data.frame(self@big_n)) {
      return("@big_n must be NULL or a data frame")
    }
    if (!is.null(self@big_n_fmt)) {
      if (
        !is.character(self@big_n_fmt) ||
          length(self@big_n_fmt) != 1L ||
          is.na(self@big_n_fmt)
      ) {
        return("@big_n_fmt must be NULL or a length-1 non-NA character")
      }
      if (!grepl("{n}", self@big_n_fmt, fixed = TRUE)) {
        return("@big_n_fmt must contain the {n} placeholder")
      }
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# style_node — the flat attribute record applied to cells/rows/cols
# ---------------------------------------------------------------------

# A colour property. Its setter stores "#RRGGBB" whatever was given.
.color_property <- function(name) {
  force(name)
  S7::new_property(
    S7::class_character,
    default = NA_character_,
    setter = function(self, value) {
      if (is.character(value)) {
        value <- .as_hex(value, call = NULL)
      }
      S7::prop(self, name) <- value
      self
    }
  )
}

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
style_node <- S7::new_class(
  "style_node",
  package = "tabular",
  properties = list(
    bold = S7::new_property(S7::class_logical, default = NA),
    italic = S7::new_property(S7::class_logical, default = NA),
    underline = S7::new_property(S7::class_logical, default = NA),
    strike = S7::new_property(S7::class_logical, default = NA),
    color = .color_property("color"),
    background = .color_property("background"),
    # Fill behind the text only; `background` fills the whole cell.
    highlight = .color_property("highlight"),
    font_family = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    font_size = S7::new_property(S7::class_numeric, default = NA_real_),
    # Symmetric per-side padding in points (NA = inherit). Mirrors the
    # border_<side>_* convention. The preset `cell_padding` knob and a
    # per-cell `style(padding = ...)` both lower into these four slots.
    padding_top = S7::new_property(S7::class_numeric, default = NA_real_),
    padding_right = S7::new_property(S7::class_numeric, default = NA_real_),
    padding_bottom = S7::new_property(S7::class_numeric, default = NA_real_),
    padding_left = S7::new_property(S7::class_numeric, default = NA_real_),
    blank_above = S7::new_property(S7::class_integer, default = NA_integer_),
    blank_below = S7::new_property(S7::class_integer, default = NA_integer_),
    pretext = S7::new_property(S7::class_character, default = NA_character_),
    posttext = S7::new_property(S7::class_character, default = NA_character_),
    halign = S7::new_property(S7::class_character, default = NA_character_),
    valign = S7::new_property(S7::class_character, default = NA_character_),
    # `line_height` multiplies the height of a line; `row_height` is the
    # least height of the row in points; `wrap = FALSE` keeps one line.
    wrap = S7::new_property(S7::class_logical, default = NA),
    line_height = S7::new_property(S7::class_numeric, default = NA_real_),
    row_height = S7::new_property(S7::class_numeric, default = NA_real_),
    # Degrees counter-clockwise: 90 reads upwards, 270 downwards.
    rotate = S7::new_property(S7::class_numeric, default = NA_real_),
    # Neighbouring body cells with the same number print as one cell. It
    # travels with the style so that sorting, hiding and paging move it too.
    merge = S7::new_property(S7::class_integer, default = NA_integer_),
    # TRUE lines a body cell up on the decimal mark with the others of its
    # column, FALSE leaves it out, and NA follows the column. `halign`
    # places the lined-up block in the column.
    decimal = S7::new_property(S7::class_logical, default = NA),
    # Per-side line style / width / color for the four cell borders.
    # Default NA on every scalar. Per-side triples are the SOLE border
    # representation (no Boolean knobs). Width is numeric points
    # (0.25 / 0.5 / 1 / 1.5 are typical clinical settings); color is
    # hex / CSS-name / "currentColor".
    border_top_style = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    border_top_width = S7::new_property(
      S7::class_numeric,
      default = NA_real_
    ),
    border_top_color = .color_property("border_top_color"),
    border_bottom_style = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    border_bottom_width = S7::new_property(
      S7::class_numeric,
      default = NA_real_
    ),
    border_bottom_color = .color_property("border_bottom_color"),
    border_left_style = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    border_left_width = S7::new_property(
      S7::class_numeric,
      default = NA_real_
    ),
    border_left_color = .color_property("border_left_color"),
    border_right_style = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    border_right_width = S7::new_property(
      S7::class_numeric,
      default = NA_real_
    ),
    border_right_color = .color_property("border_right_color")
  ),
  validator = function(self) {
    if (
      length(self@halign) == 1L &&
        !is.na(self@halign) &&
        !(self@halign %in% c(.align_anchor_values, "justify"))
    ) {
      return(paste0(
        "@halign must be one of ",
        paste(.sh_quote(c(.align_anchor_values, "justify")), collapse = ", "),
        "; got ",
        .sh_quote(self@halign)
      ))
    }
    if (
      length(self@valign) == 1L &&
        !is.na(self@valign) &&
        !(self@valign %in% .valign_values)
    ) {
      return(paste0(
        "@valign must be one of ",
        paste(.sh_quote(.valign_values), collapse = ", "),
        "; got ",
        .sh_quote(self@valign)
      ))
    }
    for (side in c("top", "bottom", "left", "right")) {
      sty <- S7::prop(self, paste0("border_", side, "_style"))
      if (
        length(sty) == 1L &&
          !is.na(sty) &&
          !(sty %in% .border_style_values)
      ) {
        return(paste0(
          "@border_",
          side,
          "_style must be one of ",
          paste(.sh_quote(.border_style_values), collapse = ", "),
          "; got ",
          .sh_quote(sty)
        ))
      }
      wid <- S7::prop(self, paste0("border_", side, "_width"))
      if (length(wid) == 1L && !is.na(wid) && wid < 0) {
        return(paste0(
          "@border_",
          side,
          "_width must be non-negative; got ",
          wid
        ))
      }
    }
    if (length(self@rotate) == 1L && !(self@rotate %in% c(NA, 0, 90, 270))) {
      return(paste0("@rotate must be 0, 90 or 270; got ", self@rotate))
    }
    for (nm in c("line_height", "row_height")) {
      v <- S7::prop(self, nm)
      if (length(v) == 1L && !is.na(v) && v <= 0) {
        return(paste0("@", nm, " must be greater than 0; got ", v))
      }
    }
    for (side in c("top", "right", "bottom", "left")) {
      pad <- S7::prop(self, paste0("padding_", side))
      if (length(pad) == 1L && !is.na(pad) && pad < 0) {
        return(paste0(
          "@padding_",
          side,
          " must be non-negative; got ",
          pad
        ))
      }
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# style_layer — one tabular_location + style_node pair, accumulated
# by every `style()` call against the unified API.
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
style_layer <- S7::new_class(
  "style_layer",
  package = "tabular",
  properties = list(
    location = S7::class_any,
    style = style_node
  )
)

# ---------------------------------------------------------------------
# style_spec — container for the cascade
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
style_spec <- S7::new_class(
  "style_spec",
  package = "tabular",
  properties = list(
    layers = S7::new_property(S7::class_list, default = list())
  )
)

# ---------------------------------------------------------------------
# pagination_spec
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
# Chrome elements that may repeat on every display page. The
# `pagination_spec@repeat_content` subset selects which appear on
# continuation pages (vs page-1 / last-page only).
.repeat_content_values <- c("titles", "headers", "footnotes")

pagination_spec <- S7::new_class(
  "pagination_spec",
  package = "tabular",
  properties = list(
    keep_together = S7::new_property(
      S7::class_character,
      default = character()
    ),
    # Number of horizontal panels; a positive integer (default 1 = no
    # split). Validated by `.check_panels()` at `paginate()` call time.
    panels = S7::new_property(S7::class_any, default = 1L),
    # Stub columns repeated on every horizontal panel. NULL (default)
    # derives the stub from the group_rows() keys (excluding
    # break-only visible = FALSE keys); an explicit character vector
    # REPLACES that
    # default (character() = no stub). Validated at paginate() call
    # time.
    repeat_cols = S7::class_any,
    orphan_floor = S7::new_property(S7::class_integer, default = 3L),
    widow_floor = S7::new_property(S7::class_integer, default = 2L),
    # Which page chrome repeats on every page. Subset of
    # `c("titles", "headers", "footnotes")`; default all three (each
    # page self-contained per the regulatory layout contract).
    # `character()` repeats nothing (titles + headers page 1 only,
    # footnotes last page only). Footnotes are always page-anchored
    # (page foot) when present; membership only governs every-page
    # vs last-page-only.
    repeat_content = S7::new_property(
      S7::class_character,
      default = quote(c("titles", "headers", "footnotes"))
    ),
    continuation = S7::new_property(
      S7::class_character,
      default = character()
    )
  ),
  validator = function(self) {
    bad <- setdiff(self@repeat_content, .repeat_content_values)
    if (length(bad) > 0L) {
      return(paste0(
        "@repeat_content must be a subset of ",
        paste(.sh_quote(.repeat_content_values), collapse = ", "),
        "; got ",
        paste(.sh_quote(bad), collapse = ", ")
      ))
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# preset_spec
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
preset_spec <- S7::new_class(
  "preset_spec",
  package = "tabular",
  properties = list(
    font_size = S7::new_property(S7::class_numeric, default = 10),
    # font_family accepts three input shapes (handled by .resolve_font_stack):
    #   * generic family   — "mono" (default) / "serif" / "sans"
    #   * single named     — "Courier New", "Inter", ...
    #   * explicit stack   — c("Courier New", "mono"), ...
    # class_any so character vectors typecheck.
    font_family = S7::new_property(
      S7::class_any,
      default = "mono"
    ),
    orientation = S7::new_property(
      S7::class_character,
      default = "landscape"
    ),
    paper_size = S7::new_property(
      S7::class_character,
      default = "letter"
    ),
    margins = S7::new_property(S7::class_any, default = 1),
    pagehead = S7::new_property(S7::class_list, default = list()),
    pagefoot = S7::new_property(S7::class_list, default = list()),
    indent_size = S7::new_property(S7::class_integer, default = 2L),
    na_text = S7::new_property(S7::class_character, default = ""),
    # spacing — region-keyed blank-line control, resolved into the
    # five physical inter-section gaps by `gap_counts()` at render.
    # Default is the 1/1 blank line above and below the title block and
    # above and below the subgroup banner; body and footnote 0. Set via
    # the `spacing` knob. Literal here (not `.tabular_spacing_default()`)
    # because aaa_class.R collates before theme.R.
    spacing = S7::new_property(
      S7::class_list,
      default = quote(list(
        title = c(above = 1L, below = 1L),
        body = c(above = 0L, below = 0L),
        subgroup = c(above = 1L, below = 1L),
        footnote = c(above = 0L)
      ))
    ),
    # stripe — zebra body-row fills, NULL = off. A single colour or a
    # named c(odd, even). Resolved by `resolve_stripe()` at render.
    stripe = S7::new_property(S7::class_any, default = NULL),
    decimal_metrics = S7::new_property(
      S7::class_character,
      default = "afm"
    ),
    decimal_markers = S7::new_property(
      S7::class_character,
      default = quote(c("NR", "NE", "NC", "ND", "BLQ"))
    ),
    chrome_onscreen = S7::new_property(
      S7::class_character,
      default = "auto"
    ),
    # whitespace — how significant ASCII spaces in labels / cells are
    # rendered. "preserve" (default) rewrites leading / trailing /
    # interior runs into backend non-breaking tokens (WYSIWYG, still
    # wrap-safe via `.preserve_ws()`); "collapse" leaves the backend's
    # native run-folding in place. Never affects U+00A0 decimal padding.
    whitespace = S7::new_property(
      S7::class_character,
      default = "preserve"
    ),
    # footnote_markers — symbol scheme for auto-numbered footnotes
    # attached via `footnote()`. "letters" (a, b, ... aa), "numbers"
    # (1, 2, ...), or "symbols" (dagger, ddagger, section, ...). The
    # engine assigns markers once in reading order, deduped by id, and
    # they are byte-identical across every backend and page.
    footnote_markers = S7::new_property(
      S7::class_character,
      default = "letters"
    ),
    # footnote_label — template for the marked-footnote block line. The
    # `{m}` token is replaced with the assigned marker; default emits
    # just the marker (the superscript at the anchor disambiguates).
    footnote_label = S7::new_property(
      S7::class_character,
      default = "{m}"
    ),
    width_mode = S7::new_property(
      S7::class_character,
      default = "content"
    ),
    # empty_text — house-style wording for the empty-state message, the
    # preset-level fallback for `tabular(empty_text = ...)`. Default
    # NA_character_ is the "unset" sentinel: the resolver reads the spec
    # arg first, then this preset knob, then the built-in default string
    # (`.tabular_empty_text_default`). Lets a `set_preset()` house style
    # change the wording once for every table that sets none of its own.
    empty_text = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    # Cell padding in points, CSS shorthand length 1 / 2 / 4 (all |
    # vertical horizontal | top right bottom left), parsed by the same
    # `margins` length rule. SINGLE SOURCE OF TRUTH for column-width
    # measurement (`.compute_col_width` adds left + right) and for
    # every backend's cell-margin emitter. A body per-side `padding_*`
    # override (`preset(padding = list(body = N))` / `style(at =
    # cells_body(), padding = N)`) wins at both surfaces, so
    # measurement and render always agree. Default `c(0, 5.4)`:
    # vertical 0 (preserves the prior row height), horizontal 5.4pt
    # (matches Word's ~0.075in default and RTF's legacy `\trgaph 108`).
    cell_padding = S7::new_property(
      S7::class_numeric,
      default = quote(c(0, 5.4))
    ),
    # @style — ordered list of `style_layer` records that flow into
    # every spec rendered against this preset. Populated by:
    #   * `preset()` / `set_preset()` named-list knobs (`alignment` /
    #     `borders` / `fonts` / `colors` / `padding`), lowered through
    #     `.preset_args_to_layers()` at call time.
    #   * `preset(spec, style = style_template())` /
    #     `set_preset(style = …)`, which appends a user-built
    #     reusable house-style template.
    # The engine cascade applies these layers BEFORE per-spec
    # `style()` layers, so a house style sets defaults that an
    # individual table can still override per attribute.
    style = S7::new_property(S7::class_list, default = list())
  ),
  validator = function(self) {
    if (!(self@orientation %in% .orientation_values)) {
      return(paste0(
        "@orientation must be one of ",
        paste(.sh_quote(.orientation_values), collapse = ", ")
      ))
    }
    if (!(self@paper_size %in% .paper_size_values)) {
      return(paste0(
        "@paper_size must be one of ",
        paste(.sh_quote(.paper_size_values), collapse = ", ")
      ))
    }
    if (!(self@decimal_metrics %in% .decimal_metrics_values)) {
      return(paste0(
        "@decimal_metrics must be one of ",
        paste(.sh_quote(.decimal_metrics_values), collapse = ", ")
      ))
    }
    if (anyNA(self@decimal_markers)) {
      return("@decimal_markers must not contain NA")
    }
    if (!(self@chrome_onscreen %in% .chrome_onscreen_values)) {
      return("@chrome_onscreen must be auto or off")
    }
    if (
      !(length(self@whitespace) == 1L &&
        !is.na(self@whitespace) &&
        self@whitespace %in% .whitespace_values)
    ) {
      return(paste0(
        "@whitespace must be one of ",
        paste(.sh_quote(.whitespace_values), collapse = ", ")
      ))
    }
    if (
      !(length(self@footnote_markers) == 1L &&
        !is.na(self@footnote_markers) &&
        self@footnote_markers %in% .footnote_markers_values)
    ) {
      return(paste0(
        "@footnote_markers must be one of ",
        paste(.sh_quote(.footnote_markers_values), collapse = ", ")
      ))
    }
    if (!(length(self@footnote_label) == 1L && !is.na(self@footnote_label))) {
      return("@footnote_label must be a single non-NA string")
    }
    if (!(self@width_mode %in% .preset_width_mode_values)) {
      return(paste0(
        "@width_mode must be one of ",
        paste(.sh_quote(.preset_width_mode_values), collapse = ", "),
        "; got ",
        .sh_quote(self@width_mode)
      ))
    }
    if (
      !(length(self@cell_padding) %in% c(1L, 2L, 4L)) ||
        anyNA(self@cell_padding) ||
        any(self@cell_padding < 0)
    ) {
      return(paste0(
        "@cell_padding must be a non-negative numeric of length 1 (all ",
        "sides), 2 (vertical horizontal), or 4 (top right bottom left)"
      ))
    }
    # empty_text is length-1: NA (unset, fall back to spec arg / default)
    # or a non-empty string. Empty string is rejected so a typo cannot
    # silently blank the empty-state message.
    if (
      length(self@empty_text) != 1L ||
        (!is.na(self@empty_text) && !nzchar(self@empty_text))
    ) {
      return("@empty_text must be NA or a single non-empty string")
    }
    sp_err <- .spacing_shape_error(self@spacing)
    if (!is.null(sp_err)) {
      return(paste0("@spacing ", sp_err))
    }
    st_err <- .stripe_shape_error(self@stripe)
    if (!is.null(st_err)) {
      return(paste0("@stripe ", st_err))
    }
    if (
      length(self@indent_size) != 1L ||
        is.na(self@indent_size) ||
        self@indent_size < 0L
    ) {
      return("@indent_size must be a single non-negative integer")
    }
    if (!(length(self@margins) %in% c(1L, 2L, 4L))) {
      return(paste0(
        "@margins must be length 1 (all sides), 2 (vertical horizontal), ",
        "or 4 (top right bottom left)"
      ))
    }
    # Each element must parse as a dimension (numeric inches or
    # character with TeX unit suffix). Percent is rejected for
    # margins — it has no defined denominator on a print page.
    for (i in seq_along(self@margins)) {
      parsed <- tryCatch(
        .parse_dim(self@margins[[i]], allow_percent = FALSE),
        tabular_error_input = function(e) e
      )
      if (inherits(parsed, "tabular_error_input")) {
        return(conditionMessage(parsed))
      }
    }
    # Page bands — named list with slots from left / center / right.
    # `.page_band_shape_error` returns NULL or a message string,
    # which is exactly what an S7 validator returns.
    ph_err <- .page_band_shape_error(self@pagehead)
    if (!is.null(ph_err)) {
      return(paste0("@pagehead ", ph_err))
    }
    pf_err <- .page_band_shape_error(self@pagefoot)
    if (!is.null(pf_err)) {
      return(paste0("@pagefoot ", pf_err))
    }
    # `alignment` / `borders` / `fonts` / `colors` / `padding` knobs
    # live only as `preset()` / `set_preset()` arguments after the
    # Task 4/5 cut — they lower to `style_layer` records on `@style`
    # via `.preset_args_to_layers()` and never reach a `preset_spec`
    # slot. The corresponding shape validators run at call time
    # (`.validate_lowered_knobs()` in `R/preset.R`), not here.
    NULL
  }
)

# ---------------------------------------------------------------------
# tabular_spec — root user-facing IR
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
tabular_spec <- S7::new_class(
  "tabular_spec",
  package = "tabular",
  properties = list(
    data = S7::class_data.frame,
    cols = S7::new_property(S7::class_list, default = list()),
    headers = S7::new_property(S7::class_list, default = list()),
    # row_groups — NULL (no grouping) or a row_group_spec built by
    # group_rows(). The single source of truth for row structure:
    # section headers, repeat suppression, skip spacers, decimal
    # sections, and the default panel stub all derive from it.
    row_groups = S7::class_any,
    sort = S7::class_any,
    styles = S7::class_any,
    preset = S7::class_any,
    pagination = S7::class_any,
    titles = S7::new_property(
      S7::class_character,
      default = character()
    ),
    footnotes = S7::new_property(
      S7::class_character,
      default = character()
    ),
    # footnote_refs — auto-numbered footnotes attached via `footnote()`.
    # Each entry is list(text, id, symbol, location); the engine assigns
    # markers once in reading order (deduped by id) and renders the
    # marked-footnote block after any manual `footnotes`.
    footnote_refs = S7::new_property(S7::class_list, default = list()),
    subgroup = S7::class_any,
    # empty_text — the placeholder rendered in the data section when the
    # spec carries zero data rows. User-overridable wording: sponsors use
    # house phrasings ("No subjects met the criteria for this table."),
    # localized strings, or a protocol-qualified line — the default is
    # just a default, never hard-coded into a backend. Glue `{}` and
    # `md()` / `html()` are honoured, exactly like a title line. Rendered as
    # a single horizontally centred message row in the table body, where the
    # first data row would otherwise sit.
    #
    # Default NA_character_ is the "unset" sentinel: `.resolve_empty_text()`
    # reads this spec arg first, then `preset@empty_text` (a house-style
    # default via `set_preset()`), then the built-in
    # `.tabular_empty_text_default`. The wording is resolved to a concrete
    # string at render, so a backend never sees NA.
    empty_text = S7::new_property(
      S7::class_character,
      default = NA_character_
    ),
    # source: NULL until the engine sorts or splits the rows, then
    # list(data, rows): the table as the user passed it, and which of its
    # rows each current row is. Row numbers and `where` conditions always
    # refer to that input table; read it through `.spec_source()`.
    source = S7::class_any
  )
)

# Input table behind a spec, whatever the engine has done to its rows.
.spec_source <- function(spec) {
  spec@source %||%
    list(data = spec@data, rows = seq_len(nrow(spec@data)))
}

# Keep `rows` (positions in the current data) and remember their origin.
.spec_take_rows <- function(spec, rows, data) {
  src <- .spec_source(spec)
  src$rows <- src$rows[rows]
  S7::set_props(spec, data = data, source = src)
}

# Built-in fallback wording for the zero-row empty-state message, used
# when neither the spec arg (`tabular(empty_text = ...)`) nor the preset
# knob (`preset(empty_text = ...)`) is set. Single source of truth for
# the resolver in `.resolve_empty_text()` (R/as_grid.R).
.tabular_empty_text_default <- "No data available to report"

# ---------------------------------------------------------------------
# figure_spec — root IR for a clinical figure (the "F" in TFL)
# ---------------------------------------------------------------------
#
# Sibling of tabular_spec: shares the canonical submission chrome
# (titles, footnotes, page header / footer via the preset) but carries a
# plot or image instead of @data. Built by figure(); resolved by
# .resolve_figure_to_grid() into a one-page-per-plot tabular_grid whose
# metadata$content_type is "figure". The table build verbs (cols /
# headers / sort_rows / style / subgroup / pivot_across) do not apply and
# reject a figure_spec through their check_tabular_spec() guard.

# Recognised figure input kinds. "multi" is a list whose elements are
# each any of the single-input kinds (objects and file paths may mix).
.figure_source_kinds <- c(
  "ggplot",
  "recordedplot",
  "function",
  "file",
  "multi"
)

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
figure_spec <- S7::new_class(
  "figure_spec",
  package = "tabular",
  properties = list(
    source_kind = S7::new_property(
      S7::class_character,
      default = "ggplot"
    ),
    # Normalised per-page input list (length 1 for a single figure).
    plots = S7::new_property(S7::class_list, default = list()),
    # Per-page token data frame (one row per plot), or NULL.
    figure_meta = S7::class_any,
    titles = S7::new_property(S7::class_character, default = character()),
    footnotes = S7::new_property(
      S7::class_character,
      default = character()
    ),
    footnote_refs = S7::new_property(S7::class_list, default = list()),
    preset = S7::class_any,
    pagination = S7::class_any,
    # style() layers targeting the figure's chrome surfaces (title /
    # footnotes / page header / footer). A figure has no body, column
    # headers, or subgroup banner, so style() rejects those locations;
    # the cascade is resolved by engine_chrome_borders() at render.
    styles = S7::class_any,
    # Draw size in inches; NULL = fit (full printable width, 70% height).
    width = S7::class_any,
    height = S7::class_any,
    # Placement of the image in the body content-box (pure two-axis
    # anchors, the halign / valign pair shared with style() and preset()).
    halign = S7::new_property(S7::class_character, default = "center"),
    valign = S7::new_property(S7::class_character, default = "middle"),
    # Rasterisation resolution for plot inputs (ignored for file inputs).
    dpi = S7::new_property(S7::class_numeric, default = 300)
  ),
  validator = function(self) {
    if (!(self@source_kind %in% .figure_source_kinds)) {
      return(paste0(
        "@source_kind must be one of ",
        paste(.sh_quote(.figure_source_kinds), collapse = ", ")
      ))
    }
    if (!(self@halign %in% .align_anchor_values)) {
      return(paste0(
        "@halign must be one of ",
        paste(.sh_quote(.align_anchor_values), collapse = ", ")
      ))
    }
    if (!(self@valign %in% .valign_values)) {
      return(paste0(
        "@valign must be one of ",
        paste(.sh_quote(.valign_values), collapse = ", ")
      ))
    }
    if (length(self@dpi) != 1L || anyNA(self@dpi) || self@dpi <= 0) {
      return("@dpi must be a single positive number")
    }
    if (
      !is.null(self@width) &&
        (length(self@width) != 1L || anyNA(self@width) || self@width <= 0)
    ) {
      return("@width must be NULL or a single positive number")
    }
    if (
      !is.null(self@height) &&
        (length(self@height) != 1L || anyNA(self@height) || self@height <= 0)
    ) {
      return("@height must be NULL or a single positive number")
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# inline_ast — parsed inline-formatting AST consumed by backends
# ---------------------------------------------------------------------
#
# Holds a list of typed text "runs" produced by `.parse_inline()` (in
# R/inline_format.R) from plain strings, `md()`-wrapped Markdown, or
# `html()`-wrapped HTML. Backends iterate `@runs` and emit
# destination-specific markup. Each run is a plain R named-list
# record:
#   list(type = "plain",    text = "Hello")
#   list(type = "bold",     children = <list of runs>)
#   list(type = "italic",   children = <list of runs>)
#   list(type = "sup",      children = <list of runs>)
#   list(type = "sub",      children = <list of runs>)
#   list(type = "code",     children = <list of runs>)
#   list(type = "link",     href = ..., title = ..., children = ...)
#   list(type = "span",     style = <named char>, node = <style_node>,
#        children = <list of runs>)
#   list(type = "newline")

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
inline_ast <- S7::new_class(
  "inline_ast",
  package = "tabular",
  properties = list(
    runs = S7::new_property(S7::class_list, default = list())
  ),
  validator = function(self) {
    if (length(self@runs) == 0L) {
      return(NULL)
    }
    types <- vapply(
      self@runs,
      function(r) {
        if (!is.list(r) || is.null(r$type)) {
          return(NA_character_)
        }
        as.character(r$type)
      },
      character(1)
    )
    bad <- is.na(types) | !types %in% .inline_run_types
    if (any(bad)) {
      return(paste0(
        "@runs contain unknown type(s): ",
        paste(unique(types[bad]), collapse = ", "),
        "; recognised: ",
        paste(.inline_run_types, collapse = ", ")
      ))
    }
    NULL
  }
)

# ---------------------------------------------------------------------
# tabular_grid — resolved IR (post-engine, pre-backend)
# ---------------------------------------------------------------------

#' @rdname tabular_classes
#' @format NULL
#' @usage NULL
tabular_grid <- S7::new_class(
  "tabular_grid",
  package = "tabular",
  properties = list(
    pages = S7::new_property(S7::class_list, default = list()),
    metadata = S7::new_property(S7::class_list, default = list())
  )
)

# ---------------------------------------------------------------------
# Predicates
# ---------------------------------------------------------------------

#' Test for tabular S7 class instances
#'
#' Class predicates returning a single logical indicating whether
#' `x` inherits from the corresponding tabular S7 class. Use them
#' to gate user-side code that branches on what a verb has
#' returned, to write defensive helpers that wrap tabular pipelines,
#' or to assert intermediate shapes during pipeline debugging.
#'
#' @details
#'
#' Twelve predicates cover the full S7 surface:
#'
#' | predicate              | tests for          | produced by                       |
#' |------------------------|--------------------|-----------------------------------|
#' | `is_tabular_spec()`    | `tabular_spec`     | [`tabular()`] and every build verb|
#' | `is_tabular_grid()`    | `tabular_grid`     | [`as_grid()`]                     |
#' | `is_col_spec()`        | `col_spec`         | [`col_spec()`]                    |
#' | `is_header_node()`     | `header_node`      | [`headers()`] (internal nodes)    |
#' | `is_sort_spec()`       | `sort_spec`        | [`sort_rows()`]                   |
#' | `is_style_node()`      | `style_node`       | [`style()`] (per-cell style)      |
#' | `is_style_layer()`     | `style_layer`      | [`style()`] (one per call)        |
#' | `is_style_spec()`      | `style_spec`       | [`style()`] (the cascade root)    |
#' | `is_pagination_spec()` | `pagination_spec`  | [`paginate()`]                    |
#' | `is_preset_spec()`     | `preset_spec`      | [`preset()`], [`set_preset()`]    |
#' | `is_subgroup_spec()`   | `subgroup_spec`    | [`subgroup()`]                    |
#' | `is_inline_ast()`      | `inline_ast`       | `.parse_inline()` (post-format)    |
#'
#' Predicates never error — they return `FALSE` for `NULL`, vectors,
#' objects of any other class, and S7 objects from other packages.
#' Use them at any layer of a user's pipeline without a defensive
#' `tryCatch()`.
#'
#' @param x *Any R object.* The predicate inspects the S7 class
#'   chain via [`S7::S7_inherits()`]; no other introspection is
#'   performed.
#'
#' @return *A single `TRUE` / `FALSE`.* Use in `if` / `stopifnot`
#'   guards, or chain into validation helpers.
#'
#' @examples
#' # ---- Example 1: Gate user-side code on the spec class ----
#' #
#' # A user-side helper that pre-validates its input before piping
#' # into a downstream tabular chain. The predicate returns FALSE
#' # for any non-spec input without raising, so the helper can emit
#' # a friendlier error than tabular's own S7 validator would.
#' add_safety_footnote <- function(spec) {
#'   if (!is_tabular_spec(spec)) {
#'     stop("`spec` must be a tabular_spec; build one with tabular().")
#'   }
#'   spec
#' }
#'
#' demo <- tabular(cdisc_saf_demo, titles = "Demographics")
#' is_tabular_spec(demo)         # TRUE
#' is_tabular_spec("not a spec") # FALSE — does not raise
#' add_safety_footnote(demo)
#'
#' # ---- Example 2: Assert intermediate shapes during debugging ----
#' #
#' # When chaining many verbs, dropping `stopifnot()` between verbs
#' # gives a clear stack trace if a verb silently returns the wrong
#' # type. Predicates are cheap (single S7 dispatch each) and never
#' # error, so they are safe to leave in pipelines during dev.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#'
#' spec <- tabular(
#'   cdisc_saf_demo,
#'   titles = c("Table 14.1.1", "Demographics",
#'              "Safety Population")
#' ) |>
#'   cols(
#'     variable   = col_spec(label = "Characteristic"),
#'     stat_label = col_spec(label = "Statistic"),
#'     placebo  = col_spec(label = "Placebo\nN={n['placebo']}",  align = "decimal"),
#'     drug_50  = col_spec(label = "Drug 50\nN={n['drug_50']}",  align = "decimal"),
#'     drug_100 = col_spec(label = "Drug 100\nN={n['drug_100']}", align = "decimal"),
#'     Total    = col_spec(label = "Total\nN={n['Total']}",    align = "decimal")
#'   ) |>
#'   group_rows(by = "variable", display = "collapse") |>
#'   sort_rows(by = c("variable", "stat_label"))
#'
#' stopifnot(
#'   is_tabular_spec(spec),
#'   is_col_spec(spec@cols[["placebo"]]),
#'   is_sort_spec(spec@sort)
#' )
#'
#' grid <- as_grid(spec)
#' stopifnot(is_tabular_grid(grid))
#'
#' @param x *Object to test.* Any R value. Each predicate returns
#'   `TRUE` if `x` inherits from the named class, `FALSE` otherwise.
#'
#' @return *A length-1 `logical`* — `TRUE` or `FALSE`. Never `NA`.
#'
#' @seealso
#' **Class definitions:** [`tabular_classes`].
#'
#' **Verbs producing each class:** [`tabular()`], [`col_spec()`],
#' [`headers()`], [`sort_rows()`], [`style()`], [`paginate()`],
#' [`preset()`], [`as_grid()`].
#'
#' @keywords internal
#' @name tabular_predicates
NULL

#' @rdname tabular_predicates
#' @export
is_tabular_spec <- function(x) S7::S7_inherits(x, tabular_spec)

#' @rdname tabular_predicates
#' @export
is_figure_spec <- function(x) S7::S7_inherits(x, figure_spec)

#' @rdname tabular_predicates
#' @export
is_tabular_grid <- function(x) S7::S7_inherits(x, tabular_grid)

#' @rdname tabular_predicates
#' @export
is_col_spec <- function(x) S7::S7_inherits(x, .col_spec_class)

#' @rdname tabular_predicates
#' @export
is_header_node <- function(x) S7::S7_inherits(x, header_node)

#' @rdname tabular_predicates
#' @export
is_sort_spec <- function(x) S7::S7_inherits(x, sort_spec)

#' @rdname tabular_predicates
#' @export
is_row_group_spec <- function(x) S7::S7_inherits(x, row_group_spec)

#' @rdname tabular_predicates
#' @export
is_style_node <- function(x) S7::S7_inherits(x, style_node)

#' @rdname tabular_predicates
#' @export
is_style_layer <- function(x) S7::S7_inherits(x, style_layer)

#' @rdname tabular_predicates
#' @export
is_style_spec <- function(x) S7::S7_inherits(x, style_spec)

#' @rdname tabular_predicates
#' @export
is_pagination_spec <- function(x) S7::S7_inherits(x, pagination_spec)

#' @rdname tabular_predicates
#' @export
is_preset_spec <- function(x) S7::S7_inherits(x, preset_spec)

#' @rdname tabular_predicates
#' @export
is_subgroup_spec <- function(x) S7::S7_inherits(x, subgroup_spec)

#' @rdname tabular_predicates
#' @export
is_inline_ast <- function(x) S7::S7_inherits(x, inline_ast)
