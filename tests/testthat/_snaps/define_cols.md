# old syntax and wrong selections say what to write

    Code
      define_cols(arms(), a = "A")
    Condition
      Error:
      ! `define_cols()` cannot use `a`.
      i Name the column first, then its settings: `define_cols(a, label = "...", align = "...")`.
    Code
      define_cols(arms(), a, b, align = "right")
    Condition
      Error:
      ! `define_cols()` cannot use `b`.
      i Put several columns in one `c()`, as in `define_cols(c(a, b), ...)`.
    Code
      define_cols(arms(), a, colour = "red")
    Condition
      Error:
      ! `define_cols()` cannot use `colour`.
      i The settings are `label`, `align`, `width`, `format`, `visible`, `na_text`, `indent` and `big_n`.
    Code
      define_cols(arms(), zz, align = "right")
    Condition
      Error:
      ! "zz" is not a column of the data.
      x `.cols` can use: "stat", "a", "b", and "note".
      i Make derived columns before `tabular()`.
    Code
      define_cols(arms(), label = c(zz = "Z"))
    Condition
      Error:
      ! "zz" is not a column of the data.
      x `label` can use: "stat", "a", "b", and "note".
      i Make derived columns before `tabular()`.
    Code
      define_cols(arms(), a, label = c(b = "B"))
    Condition
      Error:
      ! `label` names "b", which `.cols` does not choose.
      i Add it to `.cols`, or leave `.cols` out.
    Code
      define_cols(arms(), label = "One")
    Condition
      Error:
      ! `label` needs to know its column.
      i Name the column first, as in `define_cols(age, label = "Age")`, or name the labels, as in `label = c(age = "Age")`.
    Code
      define_cols(arms(), c(a, b), label = "One")
    Condition
      Error:
      ! One `label` cannot serve 2 columns.
      i Name the labels, as in `label = c(a = "...", b = "...")`.
    Code
      define_cols(arms(), c(a, b), align = c("left", "right"))
    Condition
      Error:
      ! `align` must be one value, or a vector named by column.
      x You supplied 2 values without names.
    Code
      define_cols(arms(), align = c(a = "left", "right"))
    Condition
      Error:
      ! Every value of `align` needs the name of its own column.
    Code
      define_cols(arms(), align = c(a = "left", a = "right"))
    Condition
      Error:
      ! Every value of `align` needs the name of its own column.

