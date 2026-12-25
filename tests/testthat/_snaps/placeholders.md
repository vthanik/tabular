# the messages say what to do instead

    Code
      tabular(df, titles = "N={n['placebo']}")
    Condition
      Error:
      ! "{n['placebo']}" cannot be filled in.
      i Text is used as typed: build it first with `paste0()`, or add header counts with `define_cols(big_n = )`.
      i Double a brace to print it.

---

    Code
      figure(plots, titles = "{amr}", meta = data.frame(arm = c("A", "B"), n = 1))
    Condition
      Error:
      ! "{amr}" cannot be filled in.
      i This text may hold "{arm}" or "{n}".
      i Double a brace to print it.

