hex <- function(x) tabular:::.as_hex(x)

test_that("a colour name means its CSS colour", {
  expect_identical(
    hex(c("red", "Navy", "slategray", "green", "gray", "purple", "teal")),
    c(
      "#FF0000",
      "#000080",
      "#708090",
      "#008000",
      "#808080",
      "#800080",
      "#008080"
    )
  )
})

test_that("hex and rgb() forms become six digits", {
  expect_identical(hex("#1f4e79"), "#1f4e79")
  expect_identical(hex("#f0a"), "#FF00AA")
  expect_identical(hex("rgb(255, 0, 10)"), "#FF000A")
  expect_identical(hex("rgb(100% 0% 0%)"), "#FF0000")
})

test_that("transparency is blended onto white", {
  expect_identical(hex("#FF000080"), "#FF7F7F")
  expect_identical(hex("#f008"), "#FF7777")
  expect_identical(hex("rgba(255, 0, 0, 0.5)"), "#FF8080")
  expect_identical(hex("rgb(255 0 0 / 50%)"), "#FF8080")
  expect_identical(hex("transparent"), "#FFFFFF")
})

test_that("NA, blanks and border tokens pass through", {
  x <- c(NA, "", "ink", "muted", "currentColor")
  expect_identical(hex(x), x)
})

test_that("an unknown colour is an error at the call that wrote it", {
  for (bad in c("rde", "2", "#12", "rgb(1,2)", "rgb(a,b,c)")) {
    expect_error(hex(bad), class = "tabular_error_input")
  }
  expect_error(brdr(color = "rde"), class = "tabular_error_input")
  expect_error(
    style(tabular(cdisc_saf_demo), color = "rde", .at = cells_body()),
    class = "tabular_error_input"
  )
  expect_snapshot(error = TRUE, brdr(color = "rde"))
})
