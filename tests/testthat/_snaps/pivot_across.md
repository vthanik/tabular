# pivot_across: per-row-group decimals with row_group = NULL errors

    Code
      pivot_across(mk_keyed_meansd(), column = "TRTA", statistic = list(continuous = "{mean} ({sd})"),
      decimals = list(SYSBP = c(mean = 0), WEIGHT = c(mean = 1)))
    Condition
      Error:
      ! `decimals` keys match no variable in `data`.
      x Names "SYSBP" and "WEIGHT" look like `row_group` values.
      i Pass `row_group` to format decimals per row group.

# half_up rounds halves as SAS does, in every part (#82)

    Code
      pivot_across(ard, half_up = NA)
    Condition
      Error:
      ! `half_up` must be a single `TRUE` or `FALSE`.
      x You supplied `NA` of length 1.

