node <- function(...) tabular:::style_node(...)
grid <- function() tabular:::.style_grid(3L, 2L, c("a", "b"))

test_that("a style grid is a matrix whose cells are style_nodes", {
  g <- grid()
  expect_true(is.matrix(g))
  expect_identical(dim(g), 3:2)
  expect_identical(colnames(g), c("a", "b"))
  expect_true(is_style_node(g[[2, "b"]]))
  expect_length(as.list(g), 6L)
})

test_that(".restyle() calls fn once per distinct style", {
  g <- grid()
  g[[1, 1]] <- node(bold = TRUE)
  calls <- 0L
  g <- tabular:::.restyle(g, 1:3, 1:2, function(n) {
    calls <<- calls + 1L
    S7::set_props(n, italic = TRUE)
  })
  expect_identical(calls, 2L)
  expect_true(g[[1, 1]]@bold)
  expect_true(g[[3, 2]]@italic)
  expect_identical(g[[3, 2]]@bold, NA)
  expect_identical(tabular:::.restyle(g, integer(), 1L, stop), g)
})

test_that("slices keep their styles", {
  g <- grid()
  g[[1, "b"]] <- node(bold = TRUE)
  s <- g[c(3, 1), "b", drop = FALSE]
  expect_identical(s[[1, 1]]@bold, NA)
  expect_true(s[[2, 1]]@bold)
  row <- g[1, ]
  expect_true(is.list(row))
  expect_true(row$b@bold)
})

test_that("rbind() keeps each part's styles apart", {
  x <- grid()
  x[[1]] <- node(bold = TRUE)
  y <- grid()
  y[[1]] <- node(italic = TRUE)
  z <- rbind(x, y)
  expect_identical(dim(z), c(6L, 2L))
  expect_true(z[[1, 1]]@bold)
  expect_true(z[[4, 1]]@italic)
  expect_identical(z[[4, 1]]@bold, NA)
})

test_that("a list-matrix converts; other cells take the default", {
  m <- matrix(list(node(bold = TRUE), NULL, 1), 1, 3)
  g <- tabular:::.as_style_grid(m)
  expect_true(g[[1, 1]]@bold)
  expect_identical(g[[1, 2]], node())
  expect_identical(g[[1, 3]], node())
  expect_identical(tabular:::.as_style_grid(g), g)
})
