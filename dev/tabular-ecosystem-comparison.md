# tabular vs. the R clinical TLF table ecosystem

Evidence-based comparison for internal adoption discussion. Method:
every core package was shallow-cloned and audited **from source**
(DESCRIPTION, NAMESPACE, R/, vignettes) on 2026-07-23 — README claims
were checked against code, not trusted. Adoption numbers were pulled the
same day from the GitHub API and CRAN package pages. Every cell cites
its source; anything not verifiable is marked **unconfirmed**. Cited
file paths are relative to each package’s repo.

Source-audited: tabular 0.3.2.9000, rtables 0.6.16.9003, tern
0.9.11.9000, tfrmt 0.4.0.9000, junco 0.1.6, flextable 0.10.0, gt
1.3.0.9000, huxtable 5.8.0.9000 (dev heads of each repo; CRAN releases
noted below).

## Step 0 — packages added to the scan

Checked the CRAN Clinical Trials task view, pharmaverse.org’s TLG page,
and CRAN reverse dependencies of rtables/tern. Five packages were added
(docs-verified only, **not** source-audited like the core eight — see
the secondary table):

- **r2rtf** (Merck) — the de-facto standard purpose-built clinical RTF
  emitter, used in the R Consortium FDA pilot line; the closest direct
  competitor to tabular’s RTF backend. CRAN 1.3.1 (2026-06).
- **gtsummary** (Sjoberg/community) — the highest-adoption clinical
  summary-table package; the “why not just use gtsummary?” question will
  come up. CRAN 2.5.1 (2026-05).
- **rlistings** (Roche) — the only dedicated, maintained clinical
  *listings* renderer (the “L” the original list didn’t cover). CRAN
  0.2.13 (2025-12).
- **tidytlg** (J&J, pharmaverse) — complete build+render TLG pipeline;
  also the actual RTF engine junco delegates to. CRAN 0.12.0 (2026-04).
- **clinify** (Atorus) — current-generation “clinical chrome on
  flextable/officer” DOCX layer, successor to the dormant pharmaRTF.
  CRAN 0.3.1 (2026-06).

Evaluated and excluded (reason in one line): pharmaRTF (dormant since
2021), Tplyr (data-prep, renders nothing), tables (no clinical chrome),
tinytable (general-purpose, no submission chrome), cards/cardx (ARD
only), officer + formatters + rtables.officer (infrastructure under
other rows), chevron (templates over rtables/tern), visR (figures),
teal/tidyCDISC (Shiny), dtlg (no adoption).

## Comparison table — core eight (source-audited)

Legend: ✅ native/in-package · ◐ partial or with caveats · ⬦ via a
separate package/tool · ✗ absent. Citations under the table.

| Dimension | tabular | rtables | tern | tfrmt | junco | flextable | gt | huxtable |
|----|----|----|----|----|----|----|----|----|
| **RTF** | ✅ native | ⬦ formatters (not re-exported) | ✗ (no rendering) | ⬦ via gt | ⬦ via tidytlg→huxtable | ✅ native | ✅ native | ✅ native |
| **LaTeX** | ✅ native | ✗ | ✗ | ⬦ via gt | ✗ | ◐ knit-time only, no save fn | ✅ native | ✅ native |
| **Typst** | ✅ native | ✗ | ✗ | ✗ | ✗ | ✅ native | ✗ | ✅ native |
| **HTML** | ✅ native | ✅ native | ✗ | ✅ via gt object | ✗ | ✅ native | ✅ native | ✅ native |
| **DOCX** | ✅ native OOXML, no pandoc/officer | ⬦ rtables.officer pkg | ✗ | ⬦ via gt (pandoc) | ⬦ flextable+officer+xml2 surgery | ✅ via officer | ◐ native OOXML, container needs pandoc | ⬦ via flextable+officer |
| **PDF** | ◐ compiled from LaTeX or Typst (external TeX/typst) | ✅ in-package (grid graphics, no LaTeX) | ✗ | ⬦ via gt | ✗ | ⬦ via Quarto/LaTeX or doconv | ◐ Chrome screenshot of HTML (webshot2) | ⬦ quick_pdf → LaTeX/typst |
| **PPTX** | ✗ | ⬦ rtables.officer | ✗ | ✗ | ✗ | ✅ native | ✗ | ⬦ via flextable |
| **XLSX** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ⬦ via openxlsx |
| **Single definition → multi-format** | ✅ one immutable spec, [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) registry dispatch by extension | ✅ for its set (text/HTML/PDF share one string matrix) | n/a | ◐ one metadata object → gt or feature-limited ggplot | ◐ one TableTree, two separate backend calls (RTF vs DOCX) | ✅ one object, `knit_print` dispatch; pagination props Word/RTF-only | ◐ real, but HTML privileged: `tab_style()` documented as HTML-only | ✅ one object, `to_*` family + knit dispatch |
| **Live preview** | ✅ HTML print/viewer/knit_print | ◐ console text + `Viewer()` HTML; no knit_print method found | ✗ (offloaded to teal) | ✅ gt preview + **no-data mock tables** | ✗ (external TLG Catalog) | ✅ HTML/RTF preview + knit_print | ✅ HTML viewer + knit_print | ◐ screen print + knitr; no explicit viewer call found |
| **Decimal alignment** | ✅ font-metric (bundled AFM advance widths + device fallback); metric-sized NBSP; siunitx on LaTeX | ◐ space padding in monospace string matrix (formatters) | via formatters | ◐ [`nchar()`](https://rdrr.io/r/base/nchar.html) padding on “.” → unicode spaces | via [`formatters::decimal_align`](https://insightsengineering.github.io/formatters/latest-tag/reference/decimal_align.html) | ✗ no decimal engine; fixed digits + right-align (gdtools metrics used for widths only) | ◐ figure-space (U+2007) glyph-count padding | ◐ char padding (`\hphantom`, NBSP, `\~`); optional siunitx (LaTeX) |
| **Multi-level headers + passthrough leaves** | ✅ incl. documented passthrough-leaf section | ✅ nested col splits (tree) | inherited | ✅ `span_structure()` | ✅ spanning + risk-diff columns | ✅ `add_header_row()` / `separate_header()` | ✅ nested `tab_spanner()` | ✅ colspan/merge + `column_to_header()` |
| **Predicate/rule-based cell styling** | ✅ `style(.at = cells_*(where = expr))`, all backends | ✗ structural regions only | ✗ (value formatting only) | ◐ predicate *formatting* (`frmt_when`); cosmetic styling delegated to gt | ◐ string-map markup; coarse region flags | ✅ formula selectors `i = ~ cond` | ◐ yes, but **HTML-only per its own docs**; dropped in RTF/Word/LaTeX | ✅ `map_*` + `by_*` mappers |
| **Footnotes** | ✅ auto-marked, deduped by id, byte-identical cross-backend | ✅ referential, by tree path, symbol+index | inherited | ✅ `footnote_plan()` (rendered by gt) | ✅ carried through exporters | ✅ [`footnote()`](https://vthanik.github.io/tabular/dev/reference/footnote.md) | ✅ referential mark engine | ◐ `add_footnote()` row (partial per its own comparison matrix) |
| **Group-aware pagination** | ✅ in-package page fitting: keep_together, repeat cols/content, panels, continuation | ✅ context-aware: repeats label/content rows per page | inherited | ◐ `page_plan()` → gt_group splits | ✅ formatters pagination + own DOCX vertical-pagination XML | ◐ hints only (`keep_with_next`, repeat header); Word/RTF do the splitting | ◐ keep-with-next + page chrome in RTF/Word; not a page-fitting engine | ◐ LaTeX longtable or manual `split_across()` |
| **Figures share table page chrome** | ✅ [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md): same titles/footnotes/pagehead/pagefoot, all backends | ✗ tables only | ◐ own graph chrome (`decorate_grob`/ggplot labs), separate from tables | ◐ table-as-ggplot for stacking with plots | ◐ DOCX only (`export_graph_as_docx`, shared title/footer/watermark) | ◐ images in cells; patchwork composition | ◐ in-cell nanoplots/images, HTML-biased | ✗ not found |
| **External deps** | 5 Imports (S7, cli, commonmark, rlang, xml2); TeX **or** typst only for PDF; no pandoc/officer/Java | light (formatters, checkmate, htmltools…); no SystemRequirements | **heavy**: 25 Imports incl. emmeans, car, MASS, ggplot2 stack | 15 Imports incl. gt, ggplot2, tidyverse layer | heavy: tidytlg, tern, rlistings, flextable, officer, mmrm, rbmi, emmeans… | officer, gdtools, ragg, data.table…; pandoc at knit time | 19 Imports incl. reactable, sass, htmlwidgets; webshot2/Chrome for PDF/PNG; pandoc for DOCX | 16 light Imports; flextable/officer/openxlsx/typst as soft deps |
| **Primary design intent** | display-only clinical TFL renderer (pre-summarised data in) | layout DSL + tree model for regulatory tables; stats-agnostic | stats/analysis layer + clinical graphs on rtables | display metadata over ARD; design shells before data | J&J shells: extended stats + RTF/DOCX export on rtables/tern | general-purpose grammar of tables, Word/PPT-centric | general-purpose HTML-first display tables | general styled tables, many formats + regression tables |
| **CRAN** | 0.3.2 (2026-07-23) | 0.6.16 (2026-04) | 0.9.11 (2026-07) | 0.4.0 (2026-07) | 0.1.6 (2026-05) | 0.10.0 (2026-07) | 1.3.0 (2026-01) | 5.8.0 (2025-11) |
| **Stars / revdeps / contributors** | 2 / 0 / 1 | 256 / 14 / 33 | 105 / 11 / 60 | 90 / 2 / 15 | 10 / 1 / 7 | 624 / 183 / 30 | 2,159 / 251 / 54 | 332 / 23 / 12 |
| **Backer** | individual (V. Thanikachalam) | F. Hoffmann-La Roche | F. Hoffmann-La Roche | GSK R&D + Atorus | J&J Innovative Medicine | D. Gohel / ArData | Posit (+2 GSK authors) | D. Hugh-Jones (individual) |
| **Pharmaverse listed** | ✗ | ✅ | ✅ | ✅ | ✗ | ✗ | ✗ (tfrmt is) | ✗ |
| **Documented FDA-facing use** | none found | ✅ Import of R Consortium FDA Pilot 1 pkg | indirect only (unconfirmed by name) | none found | J&J production TLGs (blog; not a cited filing) | none found | none found | none found |

### Citations (per row, by package)

- **Formats.** tabular: `R/backend_{rtf,latex,typst,html,docx,md}.R`;
  closed extension map `R/emit.R` (`.extension_format_map`); DOCX =
  hand-built OOXML zip, `R/backend_docx.R` header comment; PDF compiled
  via `tinytex::latexmk(engine="xelatex")` (`R/backend_pdf.R`) or typst
  binary/`quarto typst` (`R/backend_typst_pdf.R`). rtables: NAMESPACE
  has only `as_html`, `export_as_txt/pdf/tsv` (the txt/pdf pair are
  **re-exports from formatters**, `R/tt_export.R:71,91`); RTF: README
  “in development”, NEWS “Migrated `export_as_rtf` to formatters. Not
  re-exported”; DOCX/PPTX split to rtables.officer (NEWS); README format
  claims are stale vs NAMESPACE. tern: no export functions in NAMESPACE;
  `g_*` figure functions (`R/g_km.R` etc.). tfrmt: `print_to_gt()` →
  `cleaned_data_to_gt()` (`R/print_to_gt.R`); no gtsave/officer anywhere
  in R/ (grep clean); FAQ vignette: “tfrmt does not offer functionality
  to save the table directly to a document”. junco: `tt_to_tlgrtf()`
  calls `tidytlg::gentlg(format="rtf")` (`R/tt_to_tblfile.R:759-783`);
  DOCX via flextable + officer with raw-XML post-processing
  (`R/docx_exporter_functions.R`, `*_XML` family). flextable:
  `save_as_{docx,pptx,rtf,html,typst,image}` (`R/printers.R`,
  `R/typst_str.R:588`); LaTeX only through `knit_print` →
  `knit_to_latex` (`R/printers.R:747`), no exported save; no xlsx code
  (grep empty). gt: `as_raw_html/as_latex/as_rtf/as_word`
  (`R/export.R`); PDF/PNG = `gt_save_webshot()` (`R/gtsave.R:200-201`);
  DOCX wraps OOXML via
  [`rmarkdown::pandoc_convert()`](https://pkgs.rstudio.com/rmarkdown/reference/pandoc_convert.html)
  (`R/gtsave.R` `gt_save_docx`); no typst hit in R/. huxtable:
  `to_{html,latex,rtf,md,screen,typst}` (`R/html.R:45`, `R/latex.R:40`,
  `R/rtf.R:44`, `R/typst.R:26`); DOCX/PPTX via `as_flextable`
  (`R/flextable.R:52`, `R/quick-functions.R:280-313`); `quick_xlsx` →
  openxlsx (`:330`); `quick_pdf` → tinytex/LaTeX (`:73-90`).
- **Single definition.** tabular:
  [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md) +
  backend registry (`R/emit.R`, `R/aaa_backend_registry.R`). rtables:
  all outputs consume one `matrix_form` string matrix
  (`R/tt_toString.R`, `R/as_html.R:85`). tfrmt: ggplot path errors on
  spanners/col_style (`R/print_to_ggplot.R:55-65`). junco: separate RTF
  and DOCX calls through different backends. flextable: DESCRIPTION “The
  syntax is the same for the user regardless of the type of output”;
  `R/paginate.R` “only applies to Word and RTF”. gt:
  `R/tab_style.R:33-34` roxygen (verbatim): “this function is focused on
  the application of styles for HTML output only (as such, other output
  formats will ignore all `tab_style()` calls)”; also unimplemented
  LaTeX decorations (`R/utils_render_latex.R:2095,2110`). huxtable:
  `knit_print.huxtable` routing (`R/knitr.R:19-37`).
- **Preview.** tabular `R/print.R` (S7 print → htmltools, knit_print,
  viewer/pkgdown/Quarto paths). rtables `R/tt_showmethods.R:358`,
  `R/Viewer.R`; no `knit_print` found (grep). tfrmt `print_mock_gt()` +
  `make_mock_data()` (`R/print_to_gt.R:45`, `R/mock_tbl.R:27`).
  flextable `R/printers.R:511-534,720`. gt `R/print.R:36,87`,
  `R/gt_preview.R:93`. huxtable `R/misc.R:208`, `R/knitr.R:19,105`.
- **Decimal alignment.** tabular `R/font_metrics.R` (`.text_width_em`,
  AFM tables in `R/sysdata.rda`, device-metric fallback
  `.device_glyph_widths()`), `R/engine_decimal.R` (tokenize → measure →
  metric-sized NBSP render; note: metric-informed padding, not a
  backend-native tab stop, except siunitx on LaTeX per
  `R/backend_pdf.R:41`). rtables/junco:
  [`formatters::decimal_align`](https://insightsengineering.github.io/formatters/latest-tag/reference/decimal_align.html)
  (junco `R/docx_exporter_functions.R:1140-1144`); monospace model.
  tfrmt `apply_col_alignment()`
  [`nchar()`](https://rdrr.io/r/base/nchar.html) padding
  (`R/apply_col_style_plan.R:165-245`). flextable `colformat_double`
  (`R/formatters.R:117`);
  [`gdtools::strings_sizes()`](https://davidgohel.github.io/gdtools/reference/strings_sizes.html)
  used for **widths**, not decimals (`R/flextable_sizes.R:268`). gt
  `align_to_char()` `strrep("\U02007", ...)`
  (`R/cols_align_decimal.R:180`). huxtable `handle_decimal_alignment()`
  (`R/clean-contents.R:241-287`), siunitx path (`:251-253`).
- **Headers.** tabular `R/headers.R` (roxygen section “Passthrough
  leaves inside a nested band”), `R/engine_headers.R`. rtables
  `split_cols_by*` (NAMESPACE), `LayoutColTree/Leaf`
  (`R/tree_accessors.R:3685`). tfrmt `span_structure()`
  (`R/col_plan.R:134`). junco `R/span_var_map.R`,
  `R/risk_diff_col_struct.R`. flextable `R/augment_rows.R:727,1257`. gt
  `R/tab_create_modify.R:215`. huxtable `R/merge.R`,
  `R/column-to-header.R:48-67`.
- **Predicate styling.** tabular `R/style.R:171` (`.at =`, `where =`
  quosure predicate). rtables: `as_html(bold=)` region keywords only
  (`R/as_html.R:33-34,74`); no predicate API found. tfrmt `frmt_when()`
  (`R/frmt_plans.R:239`). junco `R/dps_markup_to_rtf.R`,
  `bold = "content_rows"` (`R/docx_exporter_functions.R:772-778`).
  flextable `R/doc-selectors.R:164-225` (row formulas body-only). gt
  `R/tab_style.R:25` + the HTML-only caveat above. huxtable
  `R/mapping-functions.R` (`by_values/by_ranges/by_regex/...`).
- **Footnotes / pagination.** tabular `R/engine_footnotes.R` (spec-level
  marker ladder, dedupe by id), `R/paginate.R` (keep_together, panels,
  repeat_content, continuation; README’s “eleven footnote lines” cap
  **unconfirmed** — not located in source). rtables `fnotes_at_path<-`
  (`R/tree_accessors.R:3522-3692`), `paginate_table`
  (`R/tt_paginate.R:670-756`: “label rows and row-group summaries … are
  repeated”). tfrmt `R/footnote_plan.R:37`, `R/page_plan.R:56` →
  `gt_group` (`R/print_to_gt.R:175-182`). junco
  [`formatters::paginate_to_mpfs`](https://insightsengineering.github.io/formatters/latest-tag/reference/paginate_indices.html)
  (`R/docx_exporter_functions.R:973`) + own
  `add_vertical_pagination_XML` (`:330`). flextable `R/footnote.R:83`,
  `R/paginate.R` (hints only), `<w:keepNext/>` (`R/captions.R:88`). gt
  `R/tab_footnote.R`, RTF page chrome + keep_with_next
  (`R/export.R:356-467,514`), `gt_split()`; HEAD commit is the GSK
  `keep_with_next` merge (PR \#2151). huxtable `add_footnote`
  (`R/misc.R:5-11`), `tabular_environment = "longtable"`
  (`R/properties-table.R:263`), `split_across` (vignette).
- **Figures.** tabular `R/figure.R` (roxygen: same chrome as
  [`tabular()`](https://vthanik.github.io/tabular/dev/reference/tabular.md);
  backend figure paths;
  [`style()`](https://vthanik.github.io/tabular/dev/reference/style.md)/[`preset()`](https://vthanik.github.io/tabular/dev/reference/preset.md)
  reach figure chrome surfaces). tern `R/decorate_grob.R:1`,
  `R/g_km.R:338`. junco `export_graph_as_docx` /
  `export_TLG_as_docx(tlgtype="Figure")`
  (`R/docx_exporter_functions.R:1931,2324`). flextable
  `R/chunk_images.R`, `R/patchwork.R`. gt `R/nanoplot.R`,
  `R/image.R:165,257` (“only useful for HTML”). rtables: grep for
  figure/ggplot in R/ empty.
- **Deps.** Verbatim DESCRIPTION Imports quoted in each package’s audit;
  tabular SystemRequirements names Quarto (vignettes only) and optional
  TeX/Typst for PDF; rtables and flextable declare no SystemRequirements
  field; huxtable’s SystemRequirements is a LaTeX package list.
- **Adoption row.** GitHub API + CRAN pages, 2026-07-23. FDA claims:
  rtables is in the Imports of the R Consortium FDA Submissions Pilot 1
  package DESCRIPTION (RConsortium/submissions-pilot1); Roche’s PHUSE
  2024 paper PAP_SA02 documents an end-to-end R NDA but does not name
  packages in extractable text (so per-package attribution beyond Pilot
  1 is **unconfirmed**); junco production use is a J&J Medium post, not
  a cited filing; tabular/tfrmt/flextable/gt/huxtable: no documented
  FDA-facing submission found.

## Secondary table — Step-0 additions (docs-verified, not source-audited)

| Package | Backer | Renders | Formats | CRAN | Why it matters here |
|----|----|----|----|----|----|
| r2rtf 1.3.1 | Merck | yes (own RTF writer) | RTF only (tables **and** figures, full page chrome, pagination) | 2026-06 | The incumbent submission-RTF path; used in the FDA pilot line. Direct competitor to tabular’s RTF backend. (merck.github.io/r2rtf) |
| gtsummary 2.5.1 | Sjoberg / community | computes + renders via gt (converts to flextable/huxtable/kableExtra) | HTML, Word, PDF, RTF via its render targets | 2026-05 | Highest-adoption clinical summary tables; ARD (cards) integration since 2.x. (danieldsjoberg.com/gtsummary) |
| rlistings 0.2.13 | Roche | yes (via formatters engine) | paginated TXT, RTF, PDF | 2025-12 | The only dedicated maintained listings renderer. (CRAN pagination vignette) |
| tidytlg 0.12.0 | J&J (pharmaverse) | yes (`gentlg()`, huxtable + own RTF writing) | RTF (default), HTML | 2026-04 | Complete sponsor-backed build+render pipeline; junco’s RTF engine. (pharmaverse.github.io/tidytlg) |
| clinify 0.3.1 | Atorus | yes (flextable + officer wrapper) | DOCX (`write_clindoc()`), HTML preview | 2026-06 | The live “clinical chrome on flextable” school; pharmaRTF’s successor. (atorus-research.github.io/clinify) |

## Where tabular is genuinely different

Only claims backed by the source audits above.

1.  **Broadest set of in-package emitters behind one definition.** One
    immutable spec renders to native RTF, LaTeX, Typst, HTML, DOCX and
    Markdown, plus PDF by compiling its own LaTeX/Typst
    (`R/backend_*.R`, `R/emit.R`). No other audited package covers that
    set in-package: rtables ships text/HTML/grid-PDF and has moved RTF
    and DOCX out to formatters/rtables.officer; gt has no Typst and its
    PDF is a Chrome screenshot; flextable has no standalone LaTeX
    writer; huxtable’s DOCX is a flextable+officer chain; tfrmt and
    junco render through other packages entirely. tabular’s DOCX is
    hand-built OOXML with no pandoc, no officer, no Office
    (`R/backend_docx.R`).
2.  **Font-metric decimal alignment.** Widths are measured from bundled
    Adobe AFM advance-width tables with a real-device fallback for
    unbundled faces (`R/font_metrics.R`, `R/engine_decimal.R`). Every
    other audited package aligns by character counting: gt repeats
    U+2007 figure spaces, huxtable and tfrmt pad by `nchar`, the
    rtables/formatters stack pads spaces in a monospaced string matrix,
    flextable has no decimal engine at all. Honest caveat: tabular’s
    mechanism is metric-*sized* NBSP padding (backend-native `siunitx`
    only on LaTeX), and CJK falls back to space-width
    (`R/font_metrics.R:497-505`).
3.  **Cross-format styling parity.** `style(.at = cells_*(where = ...))`
    predicates apply on every backend (`R/style.R`). The nearest
    general-purpose competitor with GSK backing, gt, documents its own
    `tab_style()` as HTML-only, silently dropped in RTF/Word/LaTeX
    (`R/tab_style.R:33-34`) — a material gap when RTF/Word *is* the
    deliverable. rtables has no predicate styling at all.
4.  **Figures under identical page chrome, all backends.**
    [`figure()`](https://vthanik.github.io/tabular/dev/reference/figure.md)
    routes ggplot/base plots/image files through the same
    titles/footnotes/pagehead/pagefoot chrome and the same
    [`emit()`](https://vthanik.github.io/tabular/dev/reference/emit.md)
    dispatch as tables (`R/figure.R`). junco has a DOCX-only equivalent;
    tern decorates graphs with a *separate* chrome system; r2rtf does
    this but for RTF only.
5.  **In-package pagination engine.** tabular computes page fitting
    itself (keep_together runs, repeated columns/content, horizontal
    panels, continuation text — `R/paginate.R`), where flextable and gt
    emit keep-with-next *hints* and let Word/RTF break pages, and
    huxtable needs longtable or manual splitting. rtables is the only
    peer with comparably strong in-package, context-aware pagination
    (`R/tt_paginate.R`).
6.  **Dependency footprint.** Five Imports (S7, cli, commonmark, rlang,
    xml2), no pandoc, no officer, no Java, no Chrome; external tooling
    (TeX **or** Typst) touched only for `.pdf` (DESCRIPTION;
    `R/emit.R`). Compare tern’s 25 Imports, junco’s stack (tidytlg +
    flextable + officer + mmrm + rbmi + …), gt’s webshot2/Chrome PDF
    path.
7.  **Live HTML preview and paginated paper output from one object.**
    Print/viewer/knit_print HTML preview (`R/print.R`) alongside paged
    RTF/PDF/DOCX from the same spec. rtables previews as monospaced
    text; junco has no preview; tfrmt previews well but delegates paper
    output to gt. (The README’s “only R table package that…” superlative
    is not defensible as stated — flextable also pairs HTML preview with
    Word/RTF output; the defensible form is the combination with
    in-package pagination and format breadth.)
8.  **ARD ingestion without the stats layer.**
    [`pivot_across()`](https://vthanik.github.io/tabular/dev/reference/pivot_across.md)
    (`R/pivot_across.R`) pivots cards-style stacked ARDs to the wide
    display shape, including hierarchical-overall sentinel handling — so
    tabular slots into an ARD workflow without owning statistics.

## Where tabular is behind or missing something

Honest list — these are the questions a skeptical director should ask.

1.  **Adoption is effectively zero.** 2 GitHub stars, 1 contributor, 0
    CRAN reverse dependencies, not listed on pharmaverse.org, no
    documented FDA-facing use (GitHub API + CRAN, 2026-07-23). Compare
    rtables (256 stars, 33 contributors, 14 revdeps, Import of the FDA
    Pilot 1 package) and gt (2,159 stars, 251 revdeps, Posit-funded).
    There is no external validation history to point at.
2.  **Single-maintainer risk.** One individual author, no company
    copyright holder or funder (CRAN Authors field). rtables/tern
    (Roche), tfrmt (GSK+Atorus), junco (J&J) and gt (Posit) all have
    institutional continuity. For a regulated environment doing package
    risk assessment, this is the biggest line item, and it is
    structural, not fixable by features.
3.  **No statistics layer — by design, but the gap is real.** tabular
    requires pre-summarised one-row-per-display-row input (DESCRIPTION;
    README “display-only”). Adopting it means the org supplies the
    summarisation layer elsewhere (Tplyr, cards, dplyr, or in-house),
    whereas rtables+tern, gtsummary, and tidytlg ship the stats and the
    table together. The comparison is renderer-vs-pipeline, and adopters
    must fund the missing half.
4.  **GSK already has skin in the gt path.** Confirmed from gt’s
    DESCRIPTION: Shannon Haughton and Ellis Hughes (both @gsk.com) are
    full authors; the repo’s HEAD at audit time was the merge of a GSK
    `keep_with_next` paged-RTF/Word PR (#2151); Posit’s gt 1.2.0 blog
    describes an ongoing Posit–GSK collaboration on clinical table needs
    (documented contributions: LaTeX and Word; a GSK-RTF link is
    unconfirmed). GSK also built and funds tfrmt on top of gt. “Why
    build another one” has a concrete internal answer to overcome; the
    counter-evidence is gt’s own documented limits (HTML-only
    `tab_style()`, screenshot PDF, no in-package page-fitting), but the
    investment asymmetry is real.
5.  **No mock/shell workflow.** tfrmt renders a fully styled table with
    *no data* (`print_mock_gt`/`make_mock_data`) — the design-shells-
    before-data workflow many biostat groups run. tabular has no
    equivalent.
6.  **No XLSX, no PPTX.** Closed extension map (`R/emit.R`). huxtable
    reaches XLSX via openxlsx; flextable owns PPTX. If ops teams want
    Excel review copies or slide decks, tabular can’t produce them.
7.  **PDF needs an external toolchain.** A TeX distribution or Typst
    binary is required (`R/backend_pdf*.R`); rtables produces PDF with
    zero external dependencies (grid graphics), and gt needs only
    Chrome. In locked-down corporate images (no TeX, no tlmgr),
    tabular’s PDF path depends on Typst being present.
8.  **Young release history.** First CRAN release 2026; 0.3.1→0.3.2
    within days to fix a CRAN macOS test error (cran-comments.md).
    Nothing wrong with that trajectory, but a validation-minded reviewer
    will note the churn against rtables’ multi-year record.
9.  **Known rendering limits, disclosed in-source:** decimal metrics
    degrade for CJK (space-width fallback, `R/font_metrics.R:497-505`);
    spanner underline trimming is approximated on RTF/DOCX
    (`R/headers.R:38-48`); HTML preview is continuous, not paginated
    (`R/paginate.R:136`) — fine for preview, but paged fidelity is only
    checkable in the paper outputs.
10. **Not part of any ecosystem.** No Shiny front-end (rtables has
    teal), no template catalogue (chevron, TLG Catalog), no pharmaverse
    listing, and no interop shims from other packages targeting it
    (flextable ships `as_flextable` converters *from* rtables/tables;
    nothing converts to or from tabular).

## Unconfirmed items (flagged, not assumed)

- tabular’s “eleven footnote lines” README cap — not located in source.
- Any GSK funding of gt’s **RTF** specifically (documented: LaTeX,
  Word).
- tern named in an FDA submission (Roche’s PHUSE paper doesn’t name
  packages in extractable text; only rtables is verifiable via Pilot 1).
- rtables’ README format matrix (flextable/PPTX/“rtf in development”) —
  contradicted by its own NAMESPACE/NEWS; NAMESPACE was trusted.
- Exact recent commit authorship for gt and huxtable (depth-1 clones).
