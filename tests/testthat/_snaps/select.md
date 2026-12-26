# a wrong selection is an error that names the columns

    Code
      pick(zz)
    Condition
      Error:
      ! "zz" is not a column of the data.
      x `.cols` can use: "a", "b", "c", and "my col".
      i Make derived columns before `tabular()`.
    Code
      pick(c("a", "zz", "yy"))
    Condition
      Error:
      ! "zz" is not a column of the data.
      x `.cols` can use: "a", "b", "c", and "my col".
      i Make derived columns before `tabular()`.
    Code
      pick(9)
    Condition
      Error:
      ! `.cols` is out of bounds.
      x You asked for 9; the data has 4 columns.
    Code
      pick(-(a:`my col`))
    Condition
      Error:
      ! `.cols` selects no column.
      i Columns of the data: "a", "b", "c", and "my col".
    Code
      pick(character())
    Condition
      Error:
      ! `.cols` selects no column.
      i Columns of the data: "a", "b", "c", and "my col".
    Code
      pick(list(1))
    Condition
      Error:
      ! `.cols` must select columns by name.
      x You supplied a list.
      i Write `a`, `c(a, b)`, `a:d`, `-a`, or a character vector.

