# interpolation error messages are stable

    Code
      interp("a{b")
    Condition
      Error:
      ! Cannot read the braces in "a{b".
      x Braces hold a name, such as `{n}`, or one element of it, such as `{n['placebo']}`. Text is never run as code.
      i Work the value out first and give it a name, or double a brace to print it.

---

    Code
      interp("N={sum(n)}")
    Condition
      Error:
      ! Cannot read the braces in "N={sum(n)}".
      x Braces hold a name, such as `{n}`, or one element of it, such as `{n['placebo']}`. Text is never run as code.
      i Work the value out first and give it a name, or double a brace to print it.

---

    Code
      interp("{nope}")
    Condition
      Error:
      ! Cannot fill "{nope}".
      x There is no value named "nope".
      i Double the braces to print them as text.

---

    Code
      interp("{v['drug']}")
    Condition
      Error:
      ! Cannot fill "{v['drug']}".
      x `v` has no element "drug".

---

    Code
      interp("{many}")
    Condition
      Error:
      ! "{many}" must stand for a single value.
      x It is an integer vector of length 2.

