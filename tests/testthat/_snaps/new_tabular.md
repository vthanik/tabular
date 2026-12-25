# new_tabular() messages say what to change

    Code
      new_tabular(list(txt = matrix("a")))
    Condition
      Error:
      ! `body` must be text, or a list with "text", "style", and "merge".
      x Unknown: "txt".
    Code
      new_tabular(list(text = matrix("a"), style = matrix(2)))
    Condition
      Error:
      ! `body`: "style" must hold whole numbers from 1 or `NA`.
      i `styles` has 0 rows.
    Code
      new_tabular(matrix("a"), styles = data.frame(colour = "red"))
    Condition
      Error:
      ! Unknown column in `styles`: "colour".
      i Known: "bold", "italic", "underline", "strike", "color", "background", "highlight", "font_family", "font_size", "align", "valign", "rotate", "wrap", "line_height", "row_height", "blank_above", "blank_below", "padding_top", ..., "border_left_color", and "decimal".
    Code
      new_tabular(matrix("a"), header = matrix("a", 1L, 2L))
    Condition
      Error:
      ! `header` must have a column for each of the 1 column of `body`.
      x It has 1 row and 2 columns.
    Code
      new_tabular(list(text = matrix(c("a", "b"), 1L), merge = matrix(1, 1L, 2L)))
    Condition
      Error:
      ! `body`: text "b" is under a merged cell and would not print.
      i Put the text in the first of the merged cells.
    Code
      new_tabular(matrix(list(list(list(text = "a", link = "javascript:x")))))
    Condition
      Error:
      ! A piece of text in `body` is not valid.
      x "javascript:x" is not a link.
      i Links start with "https://", "http://", "mailto:" or "#".
    Code
      style(new_tabular(matrix("a")), bold = TRUE)
    Condition
      Error:
      ! `style()` cannot change a table made from finished cells.
      i Change it in the package that made it.
      i `preset()`, `paginate()`, `footnote()` and `emit()` work on it.

