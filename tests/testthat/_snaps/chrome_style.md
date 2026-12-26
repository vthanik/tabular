# a spanner style that cannot work says why

    Code
      as_grid(style(spec, part = "spanner", rows = "Neither", bold = TRUE))
    Condition
      Error:
      ! `rows` names "Neither", which no spanner shows.
      i The spanners are "Both".
    Code
      as_grid(style(spec, part = "spanner", rows = 2, bold = TRUE))
    Condition
      Error:
      ! `rows` asks for spanner level 2.
      i The table has 1 level of spanners, counted from the column labels up.
    Code
      as_grid(style(spec, part = "spanner", cols = g, bold = TRUE))
    Condition
      Error:
      ! `rows` and `cols` choose no spanner.
      i Select every column under a spanner to reach it.

