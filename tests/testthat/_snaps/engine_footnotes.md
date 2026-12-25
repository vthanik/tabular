# two notes cannot share one symbol

    Code
      footnote(spec, "Body note.", rows = n_total >= 50, cols = label, symbol = "*")
    Condition
      Error:
      ! Symbol "*" already marks another note.
      i Use one symbol per note.

