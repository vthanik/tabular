# footnote() rejects bad text and symbols

    Code
      footnote(mk_fn_spec(), "x", symbol = "*")
    Condition
      Error:
      ! A note with a `symbol` needs something to mark.
      i Add `rows`, `cols` or `part`.

