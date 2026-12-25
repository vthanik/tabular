# check_setup() refuses anything that is not a table or a setting

    Code
      check_setup("Arial")
    Condition
      Error:
      ! `.spec` must be a <tabular_spec> or <figure_spec>.
      x You supplied a string.
      i Build one with `tabular()` or `figure()`.

