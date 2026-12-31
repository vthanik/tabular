# style() rejects a property it does not know

    Code
      style(spec, part = "title", rotate = 90)
    Condition
      Error:
      ! `rotate` does not apply to `part = "title"`.
      i This part takes `bold`, `italic`, `underline`, `strike`, `color`, `background`, `highlight`, `font_family`, `font_size`, `align`, `border_top`, `border_bottom`, `blank_above`, and `blank_below`.

---

    Code
      style(spec, part = "table", bold = TRUE)
    Condition
      Error:
      ! `bold` does not apply to `part = "table"`.
      i This part takes `border_top`, `border_right`, `border_bottom`, and `border_left`.
      i Leave `part` out to style the body cells.

---

    Code
      style(spec, part = "heading", bold = TRUE)
    Condition
      Error:
      ! `part` must be one of "body", "header", "spanner", "group", "subgroup", "title", "footnote", "pagehead", "pagefoot", and "table".
      x You supplied "heading".

# style() rejects rows and columns that do not exist

    Code
      style(spec, part = "header", rows = "Active", bold = TRUE)
    Condition
      Error:
      ! `rows` can only be 1, the column labels, in `part = "header"`.
      i For the labels above them use `part = "spanner"`, for one column `cols`.

---

    Code
      style(spec, rows = nope == 1, bold = TRUE)
    Condition
      Error:
      ! Cannot evaluate `rows`.
      Caused by error:
      ! object 'nope' not found

# style() error snapshots

    Code
      style(tabular(cdisc_saf_demo))
    Condition
      Error:
      ! `style()` needs at least one property.
      i For example `bold = TRUE` or `color = "red"`.

# style() takes several parts in one call (#74)

    Code
      style(spec, part = c("body", "title"), rows = 1, bold = TRUE)
    Condition
      Error:
      ! `rows` needs one `part`.
      x You supplied "body" and "title", and each counts its own rows.
      i Call `style()` once for each part.

# style(cells =) says what is wrong (#90)

    Code
      style(spec, cells = c(TRUE, FALSE), bold = TRUE)
    Condition
      Error:
      ! `cells` must be a function of one column.
      x You supplied a logical vector.
      i For example `cells = is.na` or `cells = \(x) x < 0`. A condition such as `n > 10` goes in `rows`.
    Code
      style(spec, cells = function(x) nchar(x), cols = b, bold = TRUE)
    Condition
      Error:
      ! `cells` must give `TRUE` or `FALSE` for each of the 2 rows.
      x For column "b" it gave an integer vector of length 2.
    Code
      style(spec, cells = function(x) stop("no"), cols = b, bold = TRUE)
    Condition
      Error:
      ! `cells` failed for column "b".
      Caused by error in `cells()`:
      ! no
    Code
      style(spec, cells = is.na, part = "header", bold = TRUE)
    Condition
      Error:
      ! `cells` works for `part = "body"` only.

