# row_groups() snapshot errors

    Code
      row_groups(spec, by = "nope")
    Condition
      Error:
      ! `by` references 1 column not in `data`.
      x Missing: "nope".
      i Available: "variable", "stat_label", and "placebo".

---

    Code
      row_groups(spec, by = "variable", display = "none")
    Condition
      Error:
      ! `display` must be one of "section", "collapse", and "repeat".
      x You supplied "none".
      i For a hidden break-only key use `define_cols(visible = FALSE)`.

---

    Code
      row_groups(spec, by = "variable", skip = "stat_label")
    Condition
      Error:
      ! `skip` must name columns listed in `by`.
      x Not in `by`: "stat_label".
      i Grouping keys: "variable".

---

    Code
      row_groups(spec, by = "variable", skip = NA)
    Condition
      Error:
      ! `skip` must be TRUE, FALSE, or a character vector of `by` keys.
      x You supplied `NA`.

