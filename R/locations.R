# locations.R: the *where* half of a style or a footnote.
#
# `style()`, `footnote()` and the preset knobs all describe their target
# with one record. Rows are already row numbers of the input data and
# columns are names, so the engine only has to look them up.

.location_band_slots <- c("left", "center", "right")

#   surface        body, headers, group_headers, subgroup_labels, title,
#                  footnotes, pagehead, pagefoot, table
#   i              rows of the input data; lines of a title or note
#   j              column names
#   level          header rows counted from the column labels up, 1 first
#   labels         header cells by their text
#   slot           left / center / right of a page band
#   side           which rule of the table: outer, outer_top, ..., rows, cols
#   chrome_region  the exact rule a preset sets, such as "header_between"
#
# NULL means "no filter".
.new_location <- function(
  surface,
  i = NULL,
  j = NULL,
  level = NULL,
  labels = NULL,
  slot = NULL,
  side = NULL,
  chrome_region = NULL
) {
  list(
    surface = surface,
    i = i,
    j = j,
    level = level,
    labels = labels,
    slot = slot,
    side = side,
    chrome_region = chrome_region
  )
}
