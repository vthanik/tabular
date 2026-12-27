## Submission

This is an update from 0.3.2 to 0.4.0. It has breaking changes: many functions
were renamed, merged or removed, and the package now has 21 exported functions.
There are no reverse dependencies on CRAN. `NEWS.md` lists every change, and
the package website has a page that shows each old call with its replacement.

S7 1.0.1 or later is now required.

## R CMD check results

0 errors | 0 warnings | 1 note

* Local `R CMD check --as-cran`: the only NOTE says that the HTML Tidy on this
  computer is too old to check the HTML manual.

## Test environments

* local macOS (arm64), R release, `R CMD check --as-cran`
* GitHub Actions: Windows and macOS (R release), Ubuntu (R devel, release and
  oldrel-1)
* win-builder: R devel and R release (4.6.2)

TO DO before submission: run win-builder again on the final build. The run of
2026-12-26 gave 1 NOTE on both versions (the `check_setup()` example took just
over 10 seconds). That example now does the slow step once, not twice.

## Notes for the reviewer

* Vignettes are built with Quarto, declared in `SystemRequirements`
  (`Quarto command line tool`). They build only when Quarto is
  available; the package itself has no runtime dependency on Quarto.
* PDF output is optional and needs either a TeX distribution or Typst,
  both declared in `SystemRequirements`. Tests and examples that compile
  a real PDF are guarded with `skip_on_cran()` plus a tool-presence check,
  so no PDF is compiled on the CRAN check farm.
* Some technical terms and file-format abbreviations in the
  `Description` (for example RTF, DOCX, ADaM) may be flagged as possibly
  misspelled. These are intentional.
