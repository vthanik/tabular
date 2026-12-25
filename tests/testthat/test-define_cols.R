# define_cols(): choose columns, then set their properties.

arms <- function() {
  tabular(data.frame(stat = "n", a = "86", b = "72", note = "x"))
}
prop <- function(spec, col, name) S7::prop(spec@cols[[col]], name)

test_that("one value goes to every chosen column", {
  s <- define_cols(arms(), c(a, b), align = "decimal", width = 1.5)
  expect_named(s@cols, c("a", "b"))
  expect_identical(prop(s, "a", "align"), "decimal")
  expect_identical(prop(s, "b", "width"), 1.5)
  expect_identical(prop(s, "b", "width_user"), 1.5)
  expect_identical(s@cols$a@name, "a")
})

test_that("without `.cols` one value goes to every column", {
  s <- define_cols(arms(), align = "center")
  expect_named(s@cols, c("stat", "a", "b", "note"))
})

test_that("a named vector sets one value per column, with or without `.cols`", {
  s <- define_cols(arms(), label = c(b = "B", a = "A"))
  expect_identical(prop(s, "a", "label"), "A")
  expect_identical(prop(s, "b", "label"), "B")
  s <- define_cols(
    arms(),
    c(a, b),
    align = "right",
    label = c(a = "A"),
    width = list(a = 1, b = "20%")
  )
  expect_identical(prop(s, "b", "align"), "right")
  expect_true(is.na(prop(s, "b", "label")))
  expect_identical(prop(s, "a", "width"), 1)
  expect_identical(prop(s, "b", "width"), "20%")
})

test_that("later calls win, property by property", {
  s <- arms() |>
    define_cols(a, label = "A", align = "right", visible = FALSE) |>
    define_cols(a, align = "decimal", visible = TRUE)
  expect_identical(prop(s, "a", "label"), "A")
  expect_identical(prop(s, "a", "align"), "decimal")
  expect_true(prop(s, "a", "visible"))
  # An argument that is not given changes nothing.
  s2 <- define_cols(
    define_cols(s, a, width = 2, format = toupper, na_text = "-"),
    a,
    indent = 1
  )
  expect_identical(prop(s2, "a", "width"), 2)
  expect_identical(prop(s2, "a", "format"), toupper)
  expect_identical(prop(s2, "a", "na_text"), "-")
  expect_identical(prop(s2, "a", "indent"), 1L)
  # A pinned width goes back to measured.
  expect_identical(
    prop(define_cols(s2, a, width = "auto"), "a", "width"),
    "auto"
  )
})

test_that("a call that sets nothing returns the table unchanged", {
  expect_identical(define_cols(arms()), arms())
  expect_length(define_cols(arms(), a)@cols, 0L)
})

test_that("`format` takes one function or a list of them", {
  s <- define_cols(arms(), c(a, b), format = \(x) paste0(x, "!"))
  expect_identical(
    as_grid(s)@pages[[1]]$cells_text[1, ],
    c(
      stat = "n",
      a = "86!",
      b = "72!",
      note = "x"
    )
  )
  s <- define_cols(arms(), format = list(a = \(x) "one", b = "%s mg"))
  expect_identical(
    unname(as_grid(s)@pages[[1]]$cells_text[1, 2:3]),
    c("one", "72 mg")
  )
})

test_that("`big_n` adds a line to the label, or to the column name", {
  n <- c(a = 86, b = 1000000)
  s <- arms() |>
    define_cols(a, label = "Arm A") |>
    define_cols(c(a, b), big_n = n)
  lab <- as_grid(s)@metadata$col_labels
  s_text <- arms() |>
    define_cols(label = c(a = "Arm A\nN=86", b = "b\nN=1000000"))
  expect_identical(lab, as_grid(s_text)@metadata$col_labels)
  # The label may come later, and an earlier N stays.
  s <- define_cols(
    define_cols(arms(), a, big_n = 5),
    a,
    label = text_md("**Arm**")
  )
  f <- withr::local_tempfile(fileext = ".html")
  emit(s, f)
  expect_match(
    paste(readLines(f), collapse = ""),
    "<strong>Arm</strong><br */?>N=5"
  )
  expect_error(
    define_cols(arms(), a, big_n = NA_real_),
    class = "tabular_error_input"
  )
  # A factor count or a formatted count is text already.
  expect_identical(
    prop(define_cols(arms(), a, big_n = "1,000"), "a", "big_n"),
    "1,000"
  )
})

test_that("a hidden column is not printed but still works", {
  s <- define_cols(arms(), note, visible = FALSE)
  expect_false("note" %in% colnames(as_grid(s)@pages[[1]]$cells_text))
})

test_that("an empty `na_text` wins over the preset", {
  s <- tabular(data.frame(a = NA_character_, b = NA_character_)) |>
    preset(na_text = "NC") |>
    define_cols(a, na_text = "")
  expect_identical(
    unname(as_grid(s)@pages[[1]]$cells_text[1, ]),
    c("", "NC")
  )
})

test_that("NULL and NA leave or clear a property", {
  s <- define_cols(arms(), a, label = "A", indent = 2)
  expect_identical(define_cols(s, a, label = NULL, indent = NULL), s)
  expect_true(is.na(prop(define_cols(s, a, indent = NA), "a", "indent")))
  expect_true(is.na(prop(
    define_cols(s, a, label = NA_character_),
    "a",
    "label"
  )))
})

test_that("old syntax and wrong selections say what to write", {
  expect_snapshot(error = TRUE, {
    define_cols(arms(), a = "A")
    define_cols(arms(), a, b, align = "right")
    define_cols(arms(), a, colour = "red")
    define_cols(arms(), zz, align = "right")
    define_cols(arms(), label = c(zz = "Z"))
    define_cols(arms(), a, label = c(b = "B"))
    define_cols(arms(), label = "One")
    define_cols(arms(), c(a, b), label = "One")
    define_cols(arms(), c(a, b), align = c("left", "right"))
    define_cols(arms(), align = c(a = "left", "right"))
    define_cols(arms(), align = c(a = "left", a = "right"))
  })
  expect_error(define_cols(arms(), a = "A"), class = "tabular_error_input")
  expect_error(define_cols(arms(), a, b), class = "tabular_error_input")
  expect_error(
    define_cols(data.frame(a = 1), a),
    class = "tabular_error_input"
  )
})

test_that("every property refuses a wrong value", {
  bad <- list(
    label = list(1, TRUE),
    align = list("justify", 1, NA_character_),
    width = list(0, -1, Inf, NA_real_, NA, "0in", "-1in", TRUE),
    format = list(1L, "no template", "%d %d"),
    visible = list("TRUE", 1),
    na_text = list(1, TRUE),
    indent = list("", -1, 1.5, Inf, TRUE),
    big_n = list(TRUE, NA)
  )
  for (p in names(bad)) {
    for (v in bad[[p]]) {
      args <- stats::setNames(list(arms(), "a", v), c("", "", p))
      expect_error(
        do.call(define_cols, args),
        class = "tabular_error_input",
        info = paste(p, format(v))
      )
    }
  }
})

labels_of <- function(spec, ...) {
  vapply(
    as_grid(spec)@metadata$col_labels[c(...)],
    tabular:::.ast_flatten_text,
    character(1L)
  )
}

test_that("preset(big_n_fmt) sets how N prints under every label", {
  spec <- tabular(data.frame(a = "1", b = "2")) |>
    define_cols(c(a, b), big_n = c(a = 86, b = 84))
  expect_identical(unname(labels_of(spec, "a")), "a\nN=86")
  expect_identical(
    unname(labels_of(preset(spec, big_n_fmt = "(N={n})"), "a", "b")),
    c("a\n(N=86)", "b\n(N=84)")
  )
  old <- set_preset(big_n_fmt = "(N = {n})")
  withr::defer(set_preset(old))
  session <- tabular(data.frame(a = "1")) |> define_cols(a, big_n = 86)
  expect_identical(unname(labels_of(session, "a")), "a\n(N = 86)")
})

test_that("big_n = FALSE takes N off again, for the chosen columns only", {
  spec <- tabular(data.frame(a = "1", b = "2")) |>
    define_cols(c(a, b), big_n = c(a = 86, b = 84)) |>
    define_cols(b, big_n = FALSE)
  expect_identical(unname(labels_of(spec, "a", "b")), c("a\nN=86", "b"))
})

test_that("big_n refuses text that is not a number, and says where the format goes", {
  spec <- tabular(data.frame(a = "1"))
  expect_error(
    define_cols(spec, a, big_n = "(N=86)"),
    "big_n_fmt",
    class = "tabular_error_input"
  )
  for (bad in list(
    "N={N}",
    "(N=)",
    "{n} {x}",
    1,
    c("{n}", "{n}")
  )) {
    expect_error(preset(spec, big_n_fmt = bad), class = "tabular_error_input")
  }
})

test_that("big_n on an empty label prints no blank line", {
  spec <- tabular(data.frame(a = "1")) |>
    define_cols(a, label = "", big_n = c(a = 86))
  label <- as_grid(spec)@metadata$col_labels[["a"]]
  expect_identical(tabular:::.ast_flatten_text(label), "N=86")
})

test_that("indent takes one value", {
  spec <- tabular(data.frame(a = "1"))
  expect_error(
    define_cols(spec, a, indent = list(1:2)),
    "length 1",
    class = "tabular_error_input"
  )
})
