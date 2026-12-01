# ROpenTOPAS API organization

The primary interface has three families. Objects connect the families without
conflating declarations with generated results.

| Family | Input/output boundary | Main object | Functions |
| --- | --- | --- | --- |
| Simulations | TOPAS parameter files and includes | topas_simulation | create/read/write/run_topas_simulation, get/set_topas_parameter |
| Scorers | Declarations extracted from simulations and supported output files | topas_scorer | get_topas_scorer(s), read/write_topas_scorer |
| Graphics | Existing objects; no simulation execution | Native plotly/ggplot | plot_topas_simulation, plot_topas_scorer, plot S3 methods |

A topas_simulation contains the parameter inventory and its provenance fields.
A topas_scorer always has name, quantity, kind, definition, data and metadata.
A definition-only scorer has data = NULL. get_topas_scorer(..., read = TRUE)
loads output explicitly. A topas_run records a launch plan or completed process,
including executable, arguments, working directory, input/log paths and status.

Create and edit return fresh simulation objects. Writers require explicit
overwrite permission. Graphics return native objects. Set details = TRUE on
plot_topas_simulation to obtain meshes, transforms, issues and assumptions.
Scorer raw tables are available through scorer$data. Spectrum-analysis,
particle/PDG, coordinate and inventory-table utilities remain public because
they provide distinct operations. Superseded entry points have been removed;
see the migration table in README.md.

See README.md for the support matrix and the current normalization/format limits.
The Python implementation will reproduce this organization and the same units,
weighting, metadata and declaration/data distinctions.

## Learning paths

The five source vignettes and installed tutorial index are listed in README.md.
Use `?ROpenTOPAS-tutorials`, `browseVignettes("ROpenTOPAS")`, or
`vignette("getting-started", package = "ROpenTOPAS")` after building vignettes.
Each public help topic includes examples and links to related operations.

Scorer names are distinct from their raw data columns. Plot a loaded scorer
with `plot(scorer)`; use `particle_spectra(scorer$data, ...)` for the detailed
histogram/totals result. Cleaned PHSP columns require explicit column arguments
for the latter; scorer plotting resolves them through header metadata.

`add_topas_particle_names()` returns a copied table by default. Its explicit
`by_reference = TRUE` mode updates the original scorer's data.table and aliases.
Generated names are analysis columns; preserve raw imports for native exports.
