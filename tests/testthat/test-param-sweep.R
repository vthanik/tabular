# test-param-sweep.R — parameter coverage sweep across the main
# user-facing verbs. For each parameter of each verb, this file
# walks the input space (every accepted enum value, length-0 / NULL,
# scalar / vector forms, valid edge cases) and verifies the verb
# accepts the value without error. Complements the per-verb
# semantic tests in test-<verb>.R: those check correctness of one
# scenario; this file checks input-space coverage for regressions
# in parameter validation and default handling.

# ---------------------------------------------------------------------
# define_cols() — every accepted parameter value
# ---------------------------------------------------------------------

test_that("row_groups() accepts every documented display value", {
  df <- data.frame(g = c("a", "a", "b"), x = c("1", "2", "3"))
  for (d in c("section", "collapse", "repeat")) {
    expect_silent(tabular(df) |> row_groups(by = "g", display = d))
  }
})

test_that("define_cols() accepts every documented value", {
  spec <- tabular(data.frame(x = "a"))
  for (a in c("left", "center", "right", "decimal")) {
    expect_silent(define_cols(spec, x, align = a))
  }
  for (v in c(TRUE, FALSE)) {
    expect_silent(define_cols(spec, x, visible = v))
  }
  for (w in list("auto", 2, "1.5in", "20%")) {
    expect_silent(define_cols(spec, x, width = w))
  }
  for (l in c("Arm A", NA_character_, "")) {
    expect_silent(define_cols(spec, x, label = l))
  }
  for (n in c("", "-", "NA")) {
    expect_silent(define_cols(spec, x, na_text = n))
  }
})

# ---------------------------------------------------------------------
# brdr() — width keywords + numeric, style enums, color formats
# ---------------------------------------------------------------------

test_that("brdr() accepts every documented width keyword", {
  for (w in c("hairline", "thin", "medium", "thick")) {
    expect_silent(brdr(width = w))
  }
})

test_that("brdr() accepts numeric width including zero", {
  expect_silent(brdr(width = 0))
  expect_silent(brdr(width = 0.5))
  expect_silent(brdr(width = 2))
})

test_that("brdr() accepts every documented style value", {
  for (s in c("solid", "dashed", "dotted", "double", "dashdot", "none")) {
    expect_silent(brdr(style = s))
  }
})

test_that("brdr() accepts hex / CSS name / 'currentColor' colors", {
  expect_silent(brdr(color = "#000000"))
  expect_silent(brdr(color = "#abc"))
  expect_silent(brdr(color = "red"))
  expect_silent(brdr(color = "currentColor"))
})

# ---------------------------------------------------------------------
# preset_spec() — scalar enums + every named-list knob shape
# ---------------------------------------------------------------------

test_that("preset_spec() accepts every paper_size value", {
  for (p in c("letter", "a4")) {
    expect_silent(preset_spec(paper_size = p))
  }
})

test_that("preset_spec() accepts every orientation value", {
  for (o in c("portrait", "landscape")) {
    expect_silent(preset_spec(orientation = o))
  }
})

test_that("resolve_rules() accepts every string-sugar preset", {
  for (r in c("booktabs", "grid", "frame", "none")) {
    expect_silent(tabular:::resolve_rules(r))
  }
})

test_that("preset_spec() accepts every cell_padding shorthand length", {
  for (cp in list(4, c(0, 5), c(1, 2, 3, 4))) {
    expect_silent(preset_spec(cell_padding = cp))
  }
})

test_that("preset_spec() accepts margins length 1 / 2 / 4", {
  expect_silent(preset_spec(margins = 1))
  expect_silent(preset_spec(margins = c(1, 1.25)))
  expect_silent(preset_spec(margins = c(1, 1, 1, 1)))
  expect_silent(preset_spec(margins = "0.75in"))
})

# The five named-list knobs (alignment / rules / fonts / colors /
# padding) live only as `preset()` /
# `set_preset()` arguments — they lower to `style_layer` records on
# `preset@style` and never reach a `preset_spec` slot. The sweep
# tests below confirm `preset()` accepts every documented surface /
# region / token key end-to-end.

test_that("preset() keys are the parts of style()", {
  spec <- tabular(data.frame(x = 1))
  sheet <- tabular:::.style_parts
  parts <- setdiff(names(sheet), "table")
  takes <- function(part, prop) prop %in% sheet[[part]]
  ok <- function(allowed, ...) {
    if (allowed) {
      expect_silent(preset(spec, ...))
    } else {
      expect_error(preset(spec, ...), class = "tabular_error_input")
    }
  }
  for (part in parts) {
    key <- function(value, suffix = "") {
      stats::setNames(list(value), paste0(part, suffix))
    }
    ok(TRUE, fonts = key(c(family = "Inter", size = 9, weight = "normal")))
    ok(TRUE, colors = key(c(text = "#212529")))
    ok(TRUE, colors = key(c(background = "#212529")))
    ok(takes(part, "padding"), padding = key(3))
    ok(takes(part, "padding"), padding = key(c(top = 2, left = 4)))
    ok(takes(part, "align"), alignment = key("center", "_align"))
    ok(takes(part, "valign"), alignment = key("middle", "_valign"))
  }
  # The old words are errors, not silently ignored.
  ok(FALSE, fonts = list(titles = c(size = 9)))
  ok(FALSE, colors = list(footnotes = c(text = "red")))
  ok(FALSE, alignment = list(title_halign = "left"))
})

test_that("preset() styles group headings and page bands", {
  df <- data.frame(g = c("A", "B"), x = c("1", "2"))
  look <- function(...) {
    out <- withr::local_tempfile(fileext = ".html")
    tabular(df) |>
      row_groups(by = "g") |>
      preset(
        pagehead = list(left = "HEAD"),
        pagefoot = list(left = "FOOT"),
        ...
      ) |>
      emit(out)
    paste(readLines(out), collapse = "\n")
  }
  expect_no_match(look(), "#123456", fixed = TRUE)
  for (part in c("group", "pagehead", "pagefoot")) {
    ink <- stats::setNames(list(c(text = "#123456")), part)
    expect_match(look(colors = ink), "#123456", fixed = TRUE)
  }
})

test_that("preset() rules knob accepts every rule name", {
  spec <- tabular(data.frame(x = 1))
  for (k in tabular:::.tabular_rule_keys) {
    arg <- stats::setNames(list(brdr()), k)
    expect_silent(preset(spec, rules = arg))
  }
})

test_that("preset() rules knob accepts 'none' sentinel and NULL", {
  spec <- tabular(data.frame(x = 1))
  expect_silent(preset(spec, rules = list(midrule = "none")))
  expect_silent(preset(spec, rules = list(midrule = NULL)))
})

# ---------------------------------------------------------------------
# tabular() — titles / footnotes shapes
# ---------------------------------------------------------------------

test_that("tabular() accepts titles / footnotes of any length >= 0", {
  df <- data.frame(x = 1)
  expect_silent(tabular(df, titles = character()))
  expect_silent(tabular(df, titles = "Single title"))
  expect_silent(tabular(
    df,
    titles = c("Line 1", "Line 2", "Line 3", "Line 4")
  ))
  expect_silent(tabular(df, footnotes = character()))
  expect_silent(tabular(df, footnotes = paste("Footnote", 1:5)))
})

# ---------------------------------------------------------------------
# subgroup() — single var / multi var with label, by-clear path
# ---------------------------------------------------------------------

test_that("subgroup() accepts single var with default label", {
  df <- data.frame(g = c("A", "A", "B"), x = 1:3)
  expect_silent(tabular(df) |> subgroup("g"))
})

test_that("subgroup() accepts single var with explicit template label", {
  df <- data.frame(g = c("A", "A", "B"), x = 1:3)
  expect_silent(tabular(df) |> subgroup("g", label = "Group: {g}"))
})

test_that("subgroup() accepts multi var when a label is provided", {
  df <- data.frame(g = c("A", "A"), h = c("X", "Y"), x = 1:2)
  expect_silent(
    tabular(df) |> subgroup(c("g", "h"), label = "{g} / {h}")
  )
})

test_that("subgroup(by = character()) clears the partition", {
  df <- data.frame(g = c("A", "B"), x = 1:2)
  spec <- tabular(df) |> subgroup("g") |> subgroup(character())
  expect_null(spec@subgroup)
})

# ---------------------------------------------------------------------
# style() — every recognised attribute
# ---------------------------------------------------------------------

test_that("style() accepts rows and cols", {
  df <- data.frame(x = 1:3)
  # `where = <pred>` predicate (replaces old .scope = "row" path)
  expect_silent(
    tabular(df) |> style(rows = x == 1, bold = TRUE)
  )
  # `i = <int>` row index (covers numeric / integer rows)
  expect_silent(
    tabular(df) |> style(rows = 1L, bold = TRUE)
  )
  # `j = <col>` column scoping
  expect_silent(
    tabular(df) |> style(cols = x, bold = TRUE)
  )
})

test_that("style() accepts every bool attribute toggle", {
  df <- data.frame(x = 1:2)
  expect_silent(
    tabular(df) |> style(rows = x == 1, bold = TRUE)
  )
  expect_silent(
    tabular(df) |> style(rows = x == 1, italic = TRUE)
  )
  expect_silent(
    tabular(df) |> style(rows = x == 1, underline = TRUE)
  )
})

test_that("style() accepts align / valign enum values", {
  df <- data.frame(x = 1:2)
  # Per-cell halign is left / center / right only — decimal alignment is
  # a column-level surface that lives on col_spec via the engine_decimal
  # pre-padding phase and is not addressable per cell.
  for (h in c("left", "center", "right")) {
    expect_silent(
      tabular(df) |> style(rows = x == 1, align = h)
    )
  }
  for (v in c("top", "middle", "bottom")) {
    expect_silent(
      tabular(df) |> style(rows = x == 1, valign = v)
    )
  }
})

test_that("style() accepts a border on every side", {
  df <- data.frame(x = 1:2)
  for (side in c("top", "bottom", "left", "right")) {
    arg <- stats::setNames(list(brdr()), paste0("border_", side))
    expect_silent(do.call(
      style,
      c(list(tabular(df), rows = 1), arg)
    ))
  }
})
