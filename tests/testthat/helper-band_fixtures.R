# helper-band_fixtures.R — shared per-scenario tabular_spec builders
# for header-band rule-scope edge-case coverage. Six visible columns
# (`term`, `soc_n`, `placebo`, `drug_50`, `drug_100`, `Total`) so
# positions are predictable across all backend snapshots.
#
# Scenarios A–J cover the cmidrule(lr) edge-case matrix; scenario G
# is the user's reported bug (band over `drug_50` + `drug_100` only,
# with unmapped columns on both sides).

band_fixture <- function(
  scenario = c("A", "B", "C", "D", "E", "F", "G", "H", "I", "J")
) {
  scenario <- match.arg(scenario)
  base <- tabular(
    cdisc_saf_aesocpt,
    titles = "Band rule scope test",
    footnotes = "Fixture for header-band cmidrule(lr) coverage."
  ) |>
    define_cols(
      label = c(
        term = "SOC / PT",
        soc_n = "SOC N",
        placebo = "Placebo",
        drug_50 = "Drug 50",
        drug_100 = "Drug 100",
        Total = "Total"
      )
    ) |>
    define_cols(c(soc, row_type, indent_level, n_total), visible = FALSE)

  switch(
    scenario,
    A = spanners(base, "Var" = "term"),
    B = spanners(base, "Sum" = "Total"),
    C = spanners(base, "Arm" = "placebo"),
    D = spanners(
      base,
      "All" = c("term", "soc_n", "placebo", "drug_50", "drug_100", "Total")
    ),
    E = spanners(base, "Right" = c("drug_50", "drug_100", "Total")),
    F = spanners(base, "Left" = c("term", "soc_n", "placebo")),
    G = spanners(base, "Active Treatment" = c("drug_50", "drug_100")),
    H = spanners(
      base,
      "A" = "placebo",
      "B" = c("drug_50", "drug_100")
    ),
    I = spanners(
      base,
      "A" = "placebo",
      "B" = c("drug_50", "drug_100", "Total")
    ),
    J = spanners(
      base,
      "Treatment" = list(
        "Control" = "placebo",
        "Active" = c("drug_50", "drug_100")
      )
    )
  )
}

# Render one fixture to the named backend, returning the emitted bytes
# as a character scalar (HTML / LaTeX / RTF / MD) or the unzipped
# word/document.xml (DOCX). Keeps per-backend test code terse.
band_emit <- function(scenario, ext = c("html", "tex", "rtf", "md", "docx")) {
  ext <- match.arg(ext)
  spec <- band_fixture(scenario)
  path <- tempfile(fileext = paste0(".", ext))
  on.exit(unlink(path), add = TRUE)
  emit(spec, path)
  if (ext == "docx") {
    tmp <- tempfile()
    on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
    utils::unzip(path, files = "word/document.xml", exdir = tmp)
    paste(readLines(file.path(tmp, "word", "document.xml")), collapse = "\n")
  } else {
    paste(readLines(path, warn = FALSE), collapse = "\n")
  }
}

# Scenarios, exposed as a vector so per-backend tests can iterate.
band_scenarios <- function() {
  c("A", "B", "C", "D", "E", "F", "G", "H", "I", "J")
}
