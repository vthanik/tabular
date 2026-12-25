# a table with rows but no visible column is an error that says so

    Code
      as_grid(spec)
    Condition
      Error:
      ! The table has no visible column.
      x All 2 columns of the data are hidden.
      i Show at least one with `define_cols(<column>, visible = TRUE)`.

