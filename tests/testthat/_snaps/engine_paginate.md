# titles and notes that fill the page give a warning (#83)

    Code
      emit(x, file)
    Condition
      Warning:
      Titles and footnotes leave almost no room for the rows of the table.
      x With the header they need 64 lines; the page holds 36.
      i Shorten them, or print the footnotes once with `paginate(repeat_content = c("titles", "headers"))`.

# a row taller than the page gives a warning in LaTeX (#83)

    Code
      emit(x, tex)
    Condition
      Warning:
      A row is taller than the page, and LaTeX cuts off its end.
      x Column "a" needs more than 36 lines.
      i Use `format = "typst"`, RTF or DOCX, which carry such a row on to the next page, or make the column wider.

