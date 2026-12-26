# style() error snapshot on unknown column in predicate

    Code
      style(tabular(resp), rows = no_such_col == 1, bold = TRUE)
    Condition
      Error:
      ! Cannot evaluate `rows`.
      Caused by error:
      ! object 'no_such_col' not found

