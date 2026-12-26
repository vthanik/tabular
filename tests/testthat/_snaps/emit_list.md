# emit() names the item of a list it cannot save

    Code
      emit(list(), "x.rtf")
    Condition
      Error:
      ! Every item of `.spec` must be a table or a figure.
      x The list is empty.
      i Build each one with `tabular()` or `figure()`.
    Code
      emit(list(.portrait(), mtcars), "x.rtf")
    Condition
      Error:
      ! Every item of `.spec` must be a table or a figure.
      x Item 2 is a data frame.
      i Build each one with `tabular()` or `figure()`.
    Code
      emit(list(.portrait(), .fig()), "x.rtf", data_file = "x.csv")
    Condition
      Error:
      ! `data_file` and `manifest` work for one table at a time.
      x You supplied a list of 2 tables and figures.
      i Save each item on its own with `emit()` to get these files.
    Code
      emit(list(.portrait(), .fig()), "x.rtf", manifest = TRUE)
    Condition
      Error:
      ! `data_file` and `manifest` work for one table at a time.
      x You supplied a list of 2 tables and figures.
      i Save each item on its own with `emit()` to get these files.

