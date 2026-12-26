# Choosing columns: the small language shared by define_cols() and friends.

pick <- function(x) {
  tabular:::.select_cols(
    rlang::enquo(x),
    c("a", "b", "c", "my col"),
    ".cols",
    rlang::caller_env()
  )
}

test_that("columns can be named, ranged, combined and left out", {
  expect_null(pick())
  expect_null(pick(NULL))
  expect_identical(pick(b), "b")
  expect_identical(pick("b"), "b")
  expect_identical(pick(`my col`), "my col")
  expect_identical(pick(c(c, a)), c("c", "a"))
  expect_identical(pick(c(a, a, "b")), c("a", "b"))
  expect_identical(pick(a:c), c("a", "b", "c"))
  expect_identical(pick(c:a), c("c", "b", "a"))
  expect_identical(pick((a)), "a")
  expect_identical(pick(-a), c("b", "c", "my col"))
  expect_identical(pick(!c(a, b)), c("c", "my col"))
  expect_identical(pick(c(-a, -b)), c("c", "my col"))
  expect_identical(pick(c(a:c, -b)), c("a", "c"))
  expect_identical(pick(2), "b")
  expect_identical(pick(1:2), c("a", "b"))
  expect_identical(pick(-1), c("b", "c", "my col"))
  expect_identical(pick(factor("c")), "c")
  expect_identical(pick(c(TRUE, FALSE, TRUE, FALSE) & TRUE), c("a", "c"))
})

test_that("a variable works, and a data column of the same name wins", {
  arms <- c("b", "c")
  a <- "c"
  expect_identical(pick(arms), c("b", "c"))
  expect_identical(pick(c(arms, a)), c("b", "c", "a"))
  expect_identical(pick(-arms), c("a", "my col"))
  expect_identical(pick(paste0("", arms)), c("b", "c"))
  expect_identical(pick(!!arms), c("b", "c"))
  wrap <- function(x) pick({{ x }})
  expect_identical(wrap(a), "a")
})

test_that("a wrong selection is an error that names the columns", {
  expect_snapshot(error = TRUE, {
    pick(zz)
    pick(c("a", "zz", "yy"))
    pick(9)
    pick(-(a:`my col`))
    pick(character())
    pick(list(1))
  })
  # A function of that name is not a column.
  expect_error(pick(mean), class = "tabular_error_input")
  expect_error(pick(NULL %in% 1), class = "tabular_error_input")
})

test_that("a wrapper that forgets {{ }} is told to use it", {
  spec <- tabular(data.frame(a = "1", b = "2"))
  bare <- function(spec, columns) define_cols(spec, columns, align = "right")
  held <- function(spec, columns) {
    define_cols(spec, {{ columns }}, align = "right")
  }
  expect_error(
    bare(spec, a:b),
    "{{ columns }}",
    fixed = TRUE,
    class = "tabular_error_input"
  )
  expect_identical(held(spec, a:b)@cols$b@align, "right")
  expect_identical(bare(spec, c("a", "b"))@cols$b@align, "right")
})

test_that("a variable that holds NULL adds no column", {
  arms <- c("a", "b")
  total <- NULL
  expect_identical(pick(c(arms, total)), pick(c("a", "b")))
  expect_identical(pick(c(a, NULL)), "a")
  expect_error(
    pick(total),
    "selects no column",
    class = "tabular_error_input"
  )
  expect_error(pick(c(a, totl)), "totl", class = "tabular_error_input")
})
