# Per-dataset roxygen blocks for the 11 demo tables (cdisc_ namespace):
# - 7 pre-summarised wide tables tabular() consumes directly
# - 2 cards ARD companions covering the flat + hierarchical shapes
# - 2 BigN denominator tables (safety / efficacy populations)
# Source: data-raw/bundle-demo.R derives all 11 from `pharmaverseadam`.

#' Demographics summary, Safety Population
#'
#' Pre-summarised wide-format demographics suitable for direct
#' passing into [tabular()]. One row per displayed statistic. Three
#' parameter blocks — a deliberately minimal set covering both summary
#' shapes:
#'
#' - continuous: `Age (years)` — emitted as `n`, `Mean (SD)`,
#'   `Median`, `Q1, Q3`, `Min, Max`
#' - categorical: `Sex`, `Race` — each level rendered as `n (%)`
#'
#' Shaped for the display-only contract: every cell is the final
#' string that will appear in the rendered table.
#'
#' @format A data frame with 11 rows and 6 columns:
#' \describe{
#'   \item{`variable`}{Display-block label (`"Age (years)"`,
#'     `"Sex, n (%)"`, `"Race, n (%)"`). Driven by
#'     [`row_groups()`] to collapse repeat values at render.}
#'   \item{`stat_label`}{Statistic or level label
#'     (`"n"`, `"Mean (SD)"`, `"Median"`, `"M"`, `"WHITE"`, ...).}
#'   \item{`placebo`}{Placebo arm cell text.}
#'   \item{`drug_50`}{Xanomeline Low Dose (50 mg) arm cell text.}
#'   \item{`drug_100`}{Xanomeline High Dose (100 mg) arm cell text.}
#'   \item{`Total`}{Pooled-across-arms cell text.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::adsl` filtered to `SAFFL == "Y"` and the three
#'   CDISCPILOT01 treatment arms.
#'
#' @seealso [cdisc_saf_demo_ard] for the long-format ARD companion;
#'   [cdisc_saf_n] for the matching BigN denominators.
#'
#' @examples
#' # 95% safety pattern: demographics table with BigN-embedded
#' # column labels and CDISC-canonical statistic order.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' tabular(
#'   cdisc_saf_demo,
#'   titles = c(
#'     "Table 14.1.1",
#'     "Demographics and Baseline Characteristics",
#'     "Safety Population"
#'   )
#' ) |>
#'   define_cols(
#'     label = c(
#'       variable = "Parameter",
#'       stat_label = "Statistic",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(placebo:Total, align = "decimal", big_n = n)
"cdisc_saf_demo"

#' Overall adverse-event summary, Safety Population
#'
#' Pre-summarised wide-format AE overview. Two clinical blocks:
#' high-level flag rows (any TEAE, any SAE, any treatment-related,
#' any AE leading to death, any AE recovered / resolved) and
#' maximum-severity rows (mild / moderate / severe). Severity rows
#' are indented with two leading spaces in the data, so a plain
#' `tabular(cdisc_saf_ae)` renders a flat overview with the
#' severity rows nested under the flags, one row per category.
#'
#' @format A data frame with 8 rows and 5 columns:
#' \describe{
#'   \item{`stat_label`}{Row label
#'     (`"Any TEAE"`, `"Any Serious AE (SAE)"`,
#'     `"Any AE Related to Study Drug"`,
#'     `"Any AE Leading to Death"`,
#'     `"Any AE Recovered / Resolved"`,
#'     `"  Maximum severity: Mild"`, `"  Maximum severity: Moderate"`,
#'     `"  Maximum severity: Severe"`).}
#'   \item{`placebo`}{Placebo arm cell text (`"n (pct)"`).}
#'   \item{`drug_50`}{Drug 50 arm cell text.}
#'   \item{`drug_100`}{Drug 100 arm cell text.}
#'   \item{`Total`}{Pooled-across-arms cell text.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::adae` filtered to `SAFFL == "Y"` and
#'   `TRTEMFL == "Y"`.
#'
#' @seealso [cdisc_saf_n] for BigN denominators; [cdisc_saf_aesocpt] for the
#'   SOC / PT detail companion.
#'
#' @examples
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' tabular(
#'   cdisc_saf_ae,
#'   titles = c(
#'     "Table 14.3.0",
#'     "Adverse Event Overview",
#'     "Safety Population"
#'   )
#' ) |>
#'   define_cols(
#'     label = c(
#'       stat_label = "",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(placebo:Total, align = "decimal", big_n = n)
"cdisc_saf_ae"

#' Adverse events by System Organ Class and Preferred Term
#'
#' Pre-summarised AE-by-SOC/PT table. Interleaved row order: overall
#' "any TEAE" row first, then per-SOC blocks where each SOC row is
#' followed by its preferred-term detail rows. Top 10 SOCs and top
#' 5 PTs per SOC are kept; `row_type` marks the role of each row and
#' `indent_level` carries the canonical depth (0 for overall and SOC,
#' 1 for PT) so the downstream pipeline drives the SOC -> PT indent
#' via `define_cols(indent = "indent_level")` without reconstructing
#' it in every script. The overall row and the SOC rows count only the
#' preferred terms kept here, so they are lower than counts of all
#' adverse events. The richer SOC × PT slice exercises
#' [paginate()] and the engine's horizontal-panel splitter end-to-end
#' on a realistic submission shell.
#'
#' @format A data frame with 61 rows and 10 columns:
#' \describe{
#'   \item{`soc`}{System Organ Class label. Repeats across the SOC's
#'     PT rows; hide via `define_cols(visible = FALSE)` once `term`
#'     carries the same SOC text on SOC rows.}
#'   \item{`term`}{The row's display text. Equal to `soc` on the
#'     overall and SOC-summary rows; equal to the preferred-term name
#'     on PT detail rows. Promoted to the primary display column —
#'     pair with `indent = "indent_level"` to drive the SOC -> PT
#'     indent.}
#'   \item{`row_type`}{One of `"overall"`, `"soc"`, `"pt"`. Partition
#'     marker; hide via `define_cols(visible = FALSE)`.}
#'   \item{`indent_level`}{Integer depth (0 on overall and SOC rows,
#'     1 on PT rows). Consumed by `define_cols(indent = "indent_level")`
#'     on the `term` column; the engine auto-hides this column at
#'     resolve time.}
#'   \item{`n_total`}{Integer. The row's own subject count — overall
#'     TEAE count on the overall row, the SOC's count on each SOC row,
#'     the PT's count on each PT row. Inner sort key.}
#'   \item{`soc_n`}{Integer. The parent SOC's count, broadcast to every
#'     row in that SOC's cluster (SOC row + its PT children) so a
#'     descending sort on `soc_n` keeps PTs grouped under their parent.
#'     On the overall row, equal to the overall TEAE count. Outer sort
#'     key.}
#'   \item{`placebo`}{Placebo arm cell text (`"n (pct)"`).}
#'   \item{`drug_50`, `drug_100`}{Drug arms cell text.}
#'   \item{`Total`}{Pooled-across-arms cell text.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::adae`. Filtered to the top 10 SOCs by total
#'   incidence and the top 5 PTs per SOC. Body rows are pre-sorted
#'   with the cards-style two-level rule
#'   (`arrange(desc(soc_n), soc, desc(n_total))`) so the canonical
#'   render order is already baked in; the render-time
#'   `sort_rows(by = c("soc_n", "n_total"), descending = c(TRUE, TRUE))`
#'   reproduces it via stable sort.
#'
#' @seealso [cdisc_saf_aesocpt_ard] for the hierarchical long ARD;
#'   [cdisc_saf_n] for BigN denominators.
#'
#' @examples
#' # 95% safety pattern: SOC/PT table where `term` carries SOC text
#' # on SOC rows and PT text on PT rows, indented by `indent_level`.
#' # `soc` / `row_type` / `n_total` / `soc_n` ride along as hidden
#' # partition + sort keys. `sort_rows(soc_n, n_total)` clusters PTs
#' # under their parent SOC and orders both levels by descending count.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#'
#' tabular(
#'   cdisc_saf_aesocpt,
#'   titles = c(
#'     "Table 14.3.1",
#'     "Adverse Events by SOC and Preferred Term",
#'     "Safety Population"
#'   )
#' ) |>
#'   define_cols(
#'     label = c(
#'       term = "SOC / PT",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(term, align = "left", indent = "indent_level") |>
#'   define_cols(c(soc, row_type, n_total, soc_n), visible = FALSE) |>
#'   define_cols(placebo:Total, align = "decimal", big_n = n) |>
#'   sort_rows(
#'     by = c("soc_n", "n_total"),
#'     descending = c(TRUE, TRUE)
#'   )
"cdisc_saf_aesocpt"

#' Vital-signs summary
#'
#' Pre-summarised vital-signs stats. Four parameters (SYSBP, DIABP,
#' PULSE, TEMP) at four visits (Baseline, Week 8, Week 16, End of
#' Treatment), each producing four statistic rows (`n`, `Mean (SD)`,
#' `Median`, `Min, Max`). The 4 x 4 x 4 grid makes this dataset a
#' natural fit for [paginate()] examples — 64 rows comfortably exceed
#' a single page under typical clinical row-per-page settings.
#'
#' @format A data frame with 64 rows and 7 columns:
#' \describe{
#'   \item{`paramcd`}{CDISC parameter code (`SYSBP` / `DIABP` /
#'     `PULSE` / `TEMP`). Repeats across visit and statistic; use
#'     [`row_groups()`] to collapse.}
#'   \item{`param`}{Decoded parameter name.}
#'   \item{`visit`}{Analysis visit label (`"Baseline"` / `"Week 8"` /
#'     `"Week 16"` / `"End of Treatment"`).}
#'   \item{`stat_label`}{Statistic label.}
#'   \item{`placebo`, `drug_50`, `drug_100`}{Per-arm cell text.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::advs`.
#'
#' @seealso [cdisc_saf_n] for BigN denominators.
#'
#' @examples
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' tabular(
#'   cdisc_saf_vital,
#'   titles = c(
#'     "Table 14.4.1",
#'     "Vital Signs Summary at Baseline and End of Treatment",
#'     "Safety Population"
#'   )
#' ) |>
#'   define_cols(
#'     label = c(
#'       param = "Parameter",
#'       visit = "Visit",
#'       stat_label = "Statistic",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100"
#'     )
#'   ) |>
#'   define_cols(paramcd, visible = FALSE) |>
#'   define_cols(placebo:drug_100, align = "decimal", big_n = n[names(n) != "Total"])
"cdisc_saf_vital"

#' Vital-signs subgroup summary by Sex, by Visit
#'
#' Pre-summarised vital-signs stats partitioned by sex (`F` / `M`)
#' across four visits (`Baseline`, `Week 8`, `Week 16`,
#' `End of Treatment`). Two parameters (Systolic BP, Diastolic BP)
#' emit four statistic rows each (`n`, `Mean (SD)`, `Median`,
#' `Min, Max`). A partition-constant `sex_n` BigN column rides
#' alongside so banners can inline the denominator via
#' `subgroup(label = "Sex: {sex} (N = {sex_n})")` without reaching for
#' a separate lookup.
#'
#' Designed for [subgroup()] and [as_grid()] examples: partition by
#' sex (one page set per sex) and nest parameter then visit inside each
#' page for the canonical by-visit CSR shape, or cross sex with visit
#' for a multi-variable partition.
#'
#' @format A data frame with 64 rows and 10 columns:
#' \describe{
#'   \item{`sex`}{Factor (`F` / `M`).}
#'   \item{`sex_n`}{Integer BigN — number of subjects in the partition
#'     row's sex (partition-constant; rides into the banner via
#'     `{sex_n}` template tokens).}
#'   \item{`paramcd`}{CDISC parameter code (`SYSBP` / `DIABP`).}
#'   \item{`param`}{Decoded parameter name (`"Systolic BP (mmHg)"`,
#'     `"Diastolic BP (mmHg)"`).}
#'   \item{`visit`}{Analysis visit (`Baseline`, `Week 8`, `Week 16`,
#'     `End of Treatment`).}
#'   \item{`stat_label`}{Statistic label
#'     (`n`, `Mean (SD)`, `Median`, `Min, Max`).}
#'   \item{`placebo`, `drug_50`, `drug_100`, `Total`}{Per-arm cell
#'     text.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::advs` filtered to `SAFFL == "Y"`, the three
#'   CDISCPILOT01 arms, the `SYSBP` / `DIABP` parameters, and the four
#'   scheduled visits.
#'
#' @seealso [cdisc_saf_n] for BigN denominators; [subgroup()] for the verb
#'   this dataset is designed for.
#'
#' @examples
#' # 95% pattern: subgroup partition by sex with inline BigN, parameter
#' # nesting visit inside each sex page. `sex` and `sex_n` auto-hide
#' # from the body: `sex` because it is the partition `by` column;
#' # `sex_n` because the banner template references it. No explicit
#' # `define_cols(visible = FALSE)` needed.
#' tabular(cdisc_saf_subgroup, titles = "Vital Signs by Visit") |>
#'   define_cols(
#'     label = c(
#'       param = "Parameter",
#'       visit = "Visit",
#'       stat_label = "Statistic",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100",
#'       Total = "Total"
#'     )
#'   ) |>
#'   define_cols(paramcd, visible = FALSE) |>
#'   define_cols(placebo:Total, align = "decimal") |>
#'   subgroup(by = "sex", label = "Sex: {sex} (N = {sex_n})")
"cdisc_saf_subgroup"

#' Best Overall Response and Response Rates
#'
#' Pre-summarised efficacy table. Per-arm counts of best overall
#' response (BOR) per CDISC category, plus derived ORR, CBR, and DCR
#' rate rows each followed by an exact (Clopper-Pearson) 95% CI row.
#' Four sections (Best Overall Response, Objective Response Rate,
#' Clinical Benefit Rate, Disease Control Rate) are encoded via the
#' `groupid` + `group_label` pair so a single
#' `row_groups(by = "group_label")` synthesises one
#' bold section band per groupid block; the body rows render below
#' each band, auto-indented one level by the `"section"` display
#' itself (the stub needs no `indent` — the section supplies it).
#'
#' @format A data frame with 13 rows and 7 columns:
#' \describe{
#'   \item{`stat_label`}{Row label
#'     (`"CR"`, `"PR"`, `"SD"`, `"NON-CR/NON-PD"`, `"PD"`, `"NE"`,
#'     `"MISSING"`, `"ORR (CR + PR)"`, `"95% CI (Clopper-Pearson)"`,
#'     `"CBR (CR + PR + SD)"`, `"95% CI (Clopper-Pearson)"`,
#'     `"DCR (CR + PR + SD + NON-CR/NON-PD)"`,
#'     `"95% CI (Clopper-Pearson)"`).}
#'   \item{`row_type`}{`"category"` for BOR categorical rows,
#'     `"derived"` for ORR / CBR / DCR rate rows, `"ci"` for the
#'     paired confidence-interval rows. Hide via
#'     `define_cols(visible = FALSE)`.}
#'   \item{`placebo`, `drug_50`, `drug_100`}{Per-arm cell text
#'     (`"n (pct)"` on rate rows, `"(lower, upper)"` on CI rows).}
#'   \item{`groupid`}{Integer section id (1 = Best Overall Response,
#'     2 = Objective Response Rate, 3 = Clinical Benefit Rate,
#'     4 = Disease Control Rate). Hide via `define_cols(visible = FALSE)`;
#'     used as the section sort / partition key.}
#'   \item{`group_label`}{Character section label, repeating across
#'     every row of its groupid block ("Best Overall Response" x7,
#'     "Objective Response Rate" x2, ...). Drives the engine's
#'     [`row_groups()`] section-header synthesis.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::adrs_onco` filtered to `PARAMCD == "BOR"`.
#'
#' @seealso [cdisc_eff_n] for BigN denominators.
#'
#' @examples
#' # 95% efficacy pattern: four bold section bands (Best Overall
#' # Response / Objective Response Rate / Clinical Benefit Rate /
#' # Disease Control Rate), each followed by indented stat rows. The
#' # source already ships in the right display order, so no sort step
#' # is needed; `group_label` repeats across every row of its section
#' # so the engine's `section` mode emits exactly one band per
#' # section.
#' ne <- stats::setNames(cdisc_eff_n$n, cdisc_eff_n$arm_short)
#' tabular(
#'   cdisc_eff_resp,
#'   titles = c(
#'     "Table 14.2.1",
#'     "Best Overall Response and Response Rates",
#'     "Efficacy Evaluable Population"
#'   )
#' ) |>
#'   define_cols(
#'     label = c(
#'       stat_label = "Response",
#'       placebo = "Placebo",
#'       drug_50 = "Drug 50",
#'       drug_100 = "Drug 100"
#'     )
#'   ) |>
#'   define_cols(c(groupid, row_type), visible = FALSE) |>
#'   define_cols(placebo:drug_100, align = "decimal", big_n = ne[names(ne) != "Total"]) |>
#'   row_groups(by = "group_label")
"cdisc_eff_resp"

#' Treatment-effect estimates by model
#'
#' Four competing efficacy models with their treatment-effect point
#' estimate, 95% confidence-interval bounds, and nominal p-value.
#' Shaped as a numeric-cell table (one row per model) rather than the
#' usual pre-formatted character cells, so it exercises the
#' `define_cols(format = ...)` + `define_cols(na_text = ...)` cascade. One
#' row (`MMRM`) carries `NA` CI bounds to demonstrate `na_text`.
#'
#' @format A data frame with 4 rows and 5 columns:
#' \describe{
#'   \item{`model`}{Model name (`"ANCOVA"`, `"MMRM"`, `"Cox PH"`,
#'     `"Bootstrap (1000 reps)"`).}
#'   \item{`estimate`}{Numeric point estimate.}
#'   \item{`lower_ci`, `upper_ci`}{Numeric 95% CI bounds. The MMRM
#'     row has `NA` bounds.}
#'   \item{`p_value`}{Nominal p-value (numeric).}
#' }
#'
#' @source Synthetic estimates following the
#'   `_archive/.../arframe-examples/tables/tte-summary.qmd` and
#'   `efficacy-bor.qmd` shapes. Not derived from any patient-level
#'   data — illustrative values only.
#'
#' @seealso [define_cols()] for the formatting cascade these values
#'   exercise.
#'
#' @examples
#' # Numeric-cell efficacy table — format = "%.2f" pins precision,
#' # na_text = "--" renders the MMRM row's NA bounds as dashes.
#' tabular(cdisc_eff_estimates, titles = "Treatment-effect estimates by model") |>
#'   define_cols(
#'     label = c(
#'       model = "Model",
#'       estimate = "Estimate",
#'       lower_ci = "Lower\n95% CI",
#'       upper_ci = "Upper\n95% CI",
#'       p_value = "p-value"
#'     )
#'   ) |>
#'   define_cols(estimate:upper_ci, format = "%.2f", na_text = "--") |>
#'   define_cols(p_value, format = "%.4f") |>
#'   define_cols(-model, align = "decimal")
"cdisc_eff_estimates"

#' Cards ARD for demographics (flat ARD companion)
#'
#' The same demographics summary as `cdisc_saf_demo`, but in the long
#' Analysis Results Data (ARD) format produced by
#' `cards::ard_stack()`. One row per (treatment arm, variable,
#' statistic). Shipped as a teaching dataset that shows the upstream
#' shape users typically have when they start from `cards`. Convert
#' it to the wide form `tabular()` accepts via [pivot_ard()] —
#' tabular itself does **not** consume the long ARD format, since
#' pre-summarised wide data is the package boundary.
#'
#' Continuous variables: `AGE`, `WEIGHT`, `HEIGHT`, `BMI` (each
#' emitting `N`, `mean`, `sd`, `median`, `p25`, `p75`, `min`, `max`).
#' Categorical variables: `AGEGR1`, `SEX`, `RACE`, `ETHNIC`,
#' `BMI_CAT` (each emitting `n`, `N`, `p`).
#'
#' This is the package's canonical **flat ARD** demo. Its hierarchical
#' counterpart is [cdisc_saf_aesocpt_ard]; together they cover both shapes
#' [pivot_ard()] must handle.
#'
#' @format A `card`-classed tibble with columns `group1`,
#'   `group1_level`, `variable`, `variable_level`, `context`,
#'   `stat_name`, `stat_label`, `stat`. `group1 == "TRT01A"` and
#'   `group1_level` carries the original pharmaverseadam arm labels
#'   (`"Placebo"`, `"Xanomeline Low Dose"`, `"Xanomeline High Dose"`).
#'   `cards::ard_stack(.overall = TRUE)` adds overall rows with
#'   `group1_level = NA`; [pivot_ard()] renders those into a
#'   `Total` column.
#'
#' @source Derived in `data-raw/bundle-demo.R` via
#'   `cards::ard_stack(.by = "TRT01A", .overall = TRUE)` over
#'   `pharmaverseadam::adsl`.
#'
#' @seealso [pivot_ard()] for the long-to-wide bridge;
#'   [cdisc_saf_demo] for the wide companion.
#'
#' @examples
#' # 95% demographics pattern: cards ARD -> wide -> rendered table.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' cdisc_saf_demo_ard |>
#'   pivot_ard(
#'     statistic = list(
#'       continuous  = "{mean} ({sd})",
#'       categorical = "{n} ({p}%)"
#'     ),
#'     label = c(AGE = "Age (years)", SEX = "Sex", RACE = "Race")
#'   ) |>
#'   tabular(
#'     titles = c(
#'       "Table 14.1.1",
#'       "Demographics",
#'       "Safety Population"
#'     )
#'   )
"cdisc_saf_demo_ard"

#' Cards hierarchical ARD for AEs by SOC and PT
#'
#' Long-format companion to `cdisc_saf_aesocpt`. Produced by
#' `cards::ard_stack_hierarchical()` over `(AEBODSYS, AEDECOD)` with
#' adsl-level denominators, sorted by descending overall incidence
#' via `cards::sort_ard_hierarchical()`. Limited to the same top-10
#' SOC, top-5 PT subset as `cdisc_saf_aesocpt` so the two datasets describe
#' the same slice of the data.
#'
#' This is the package's canonical **hierarchical ARD** demo
#' (two grouping variables nested SOC -> PT). Its flat counterpart is
#' [cdisc_saf_demo_ard]; together they cover both shapes [pivot_ard()]
#' must handle.
#'
#' @format A `card`-classed tibble. Carries a hierarchical "overall"
#'   row (cards' internal `..ard_hierarchical_overall..` marker) that
#'   [pivot_ard()] relabels to `"Overall"` (overridable via its
#'   `label` argument) and emits as the table's top
#'   `row_type = "overall"` row.
#'
#' @source Derived in `data-raw/bundle-demo.R` via
#'   `cards::ard_stack_hierarchical()` over
#'   `pharmaverseadam::adae` filtered to the top SOC / PT subset.
#'
#' @seealso [pivot_ard()] for the long-to-wide bridge;
#'   [cdisc_saf_aesocpt] for the wide companion.
#'
#' @examples
#' # Hierarchical ARD pivot. pivot_ard() recognises the
#' # ard_stack_hierarchical shape and emits soc / term / row_type.
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' cdisc_saf_aesocpt_ard |>
#'   pivot_ard(statistic = "{n} ({p}%)") |>
#'   tabular(
#'     titles = c(
#'       "Table 14.3.1",
#'       "Adverse Events by SOC and PT",
#'       "Safety Population"
#'     )
#'   ) |>
#'   define_cols(term, label = "SOC / PT", align = "left") |>
#'   define_cols(c(soc, row_type), visible = FALSE) |>
#'   define_cols(
#'     c(Placebo, `Xanomeline Low Dose`, `Xanomeline High Dose`),
#'     align = "decimal"
#'   )
"cdisc_saf_aesocpt_ard"

#' Safety-population BigN per arm
#'
#' Per-arm subject counts (BigN) for the safety population, plus a
#' `Total` row. Turn it into a named vector and pass that to
#' `define_cols(big_n = )` to print the counts in the column headers.
#'
#' Two arm-naming columns are shipped side by side so the same table
#' can serve both the `_card` ARDs (raw pharmaverseadam labels in
#' `group1_level`) and the renamed wide datasets (snake-cased arm
#' column names).
#'
#' @format A data frame with 4 rows and 3 columns:
#' \describe{
#'   \item{`arm`}{Raw pharmaverseadam arm label
#'     (`"Placebo"`, `"Xanomeline Low Dose"`,
#'     `"Xanomeline High Dose"`, `"Total"`). Matches `group1_level`
#'     in the `_card` ARDs (so the pivot output's column names
#'     match a `setNames(cdisc_saf_n$n, cdisc_saf_n$arm)` lookup).}
#'   \item{`arm_short`}{Renamed label
#'     (`"placebo"`, `"drug_50"`, `"drug_100"`, `"Total"`). Matches
#'     the column names of `cdisc_saf_demo`, `cdisc_saf_ae`,
#'     `cdisc_saf_aesocpt`, and `cdisc_saf_vital`.}
#'   \item{`n`}{Integer subject count.}
#' }
#'
#' @source Derived in `data-raw/bundle-demo.R` from
#'   `pharmaverseadam::adsl` filtered to `SAFFL == "Y"` and the three
#'   CDISCPILOT01 arms.
#'
#' @seealso [cdisc_eff_n] for the efficacy-population counterpart.
#'
#' @examples
#' # Use cdisc_saf_n$arm_short when joining into the wide datasets
#' # (cdisc_saf_demo, cdisc_saf_ae, cdisc_saf_aesocpt, cdisc_saf_vital).
#' n <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm_short)
#' tabular(cdisc_saf_demo) |> define_cols(placebo:Total, big_n = n)
#'
#' # Use cdisc_saf_n$arm when joining into pivot_ard() output
#' # (column names match the raw pharmaverseadam arm labels).
#' n_arm <- stats::setNames(cdisc_saf_n$n, cdisc_saf_n$arm)
#' pivot_ard(cdisc_saf_demo_ard) |>
#'   tabular() |>
#'   define_cols(-variable, width = "1.4in") |>
#'   define_cols(names(n_arm), big_n = n_arm)
"cdisc_saf_n"

#' Efficacy-population BigN per arm
#'
#' Per-arm subject counts (BigN) for the efficacy population used by
#' `cdisc_eff_resp` / `eff_resp_card` — subjects with a `BOR` record in
#' `pharmaverseadam::adrs_onco`. Same two-column naming convention
#' as `cdisc_saf_n`; the totals differ from `cdisc_saf_n` because not every
#' safety-pop subject contributes a best-overall-response record.
#'
#' @format A data frame with 4 rows and 3 columns; same schema as
#'   [cdisc_saf_n] (`arm`, `arm_short`, `n`).
#'
#' @source Derived in `data-raw/bundle-demo.R` from the per-arm BOR
#'   denominator computed inside the `cdisc_eff_resp` pipeline.
#'
#' @seealso [cdisc_saf_n] for the safety-population counterpart.
#'
#' @examples
#' # Efficacy BigN joined into column headers.
#' ne <- stats::setNames(cdisc_eff_n$n, cdisc_eff_n$arm_short)
#' tabular(cdisc_eff_resp[c("stat_label", "placebo", "drug_50", "drug_100")]) |>
#'   define_cols(placebo:drug_100, big_n = ne[names(ne) != "Total"])
"cdisc_eff_n"
