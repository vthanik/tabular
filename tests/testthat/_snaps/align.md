# alignment rejects unknown key

    Code
      preset(tabular(data.frame(x = 1)), alignment = list(weird_align = "left"))
    Condition
      Error:
      ! Invalid `alignment` value for `preset()`.
      x @alignment contains unknown key(s): 'weird_align'; recognised: 'body_align', 'header_align', 'spanner_align', 'group_align', 'subgroup_align', 'title_align', 'footnote_align', 'body_valign', 'header_valign', 'spanner_valign'

# alignment rejects bad halign value

    Code
      preset(tabular(data.frame(x = 1)), alignment = list(body_align = "diagonal"))
    Condition
      Error:
      ! Invalid `alignment` value for `preset()`.
      x @alignment key 'body_align' value must be one of 'left', 'center', 'right'; got 'diagonal'

# alignment rejects bad valign value

    Code
      preset(tabular(data.frame(x = 1)), alignment = list(body_valign = "side"))
    Condition
      Error:
      ! Invalid `alignment` value for `preset()`.
      x @alignment key 'body_valign' value must be one of 'top', 'middle', 'bottom'; got 'side'

