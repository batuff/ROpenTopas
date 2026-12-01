# ROpenTOPAS

Functions are organized into **simulations**, **scorers**, and **graphical output**.
The API uses `topas_simulation` and `topas_scorer` objects. Superseded input,
scorer and geometry entry points have been removed. The later Python package
will be named `POpenTOPAS`.

## Install

```r
install.packages("data.table")
install.packages("ROpenTOPAS_0.3.1.tar.gz", repos = NULL, type = "source")
library(ROpenTOPAS)
```

For graphics, install `ggplot2`, `scales` and `plotly`. The package itself contains
no compiled code. OpenTOPAS is needed only to launch transport, not to inspect files.

## Tutorials and worked examples

The source includes a learning path through the three API families:

| Tutorial | Topics |
| --- | --- |
| [Getting started](vignettes/getting-started.Rmd) | Standard DepthDose input, edit, save, dry run, explicit transport, scorer and plot |
| [Simulation workflows](vignettes/simulation-workflows.Rmd) | Includes, inventories, parameter types, raw expressions, environments and run logs |
| [Scorers and geometry](vignettes/scorers-and-geometry.Rmd) | Definitions versus data, CSV reports/bins, native exports, RDS and geometry details |
| [Phase-space analysis](vignettes/phase-space-analysis.Rmd) | Original/cleaned columns, particle names, reference mode, selections, ancestry and spectra |
| [Spectrum comparisons](vignettes/spectra-comparison.Rmd) | Shared bins, overlays, normalization, facets, axes, empty bins and troubleshooting |

All 27 exports have function-level examples. Start with `?ROpenTOPAS-tutorials`
or the help for a function, for example `?read_topas_simulation`.

After installing a package with built vignettes:

```r
browseVignettes("ROpenTOPAS")
vignette("getting-started", package = "ROpenTOPAS")
```

To build and install them from this source project, install the documentation
dependencies and use an R installation with Pandoc available (normally supplied
by RStudio):

```r
install.packages(c("knitr", "rmarkdown"))
# Requires devtools; install it separately if needed.
devtools::install(".", build_vignettes = TRUE)
```

Vignette recipes are deliberately not evaluated during rendering: building the
documentation never launches OpenTOPAS, requires no generated output files, and
does not claim to validate the illustrated results. Run the chunks manually.

Set `OPENTOPAS_EXAMPLES_DIR` to the complete standard example tree and
`OPENTOPAS_OUTPUT_DIR` to the actual standard DepthDose/WriteASCII output folder.
Companion parameter files and matching `.header`/`.phsp` pairs must be retained.
The tutorials use standard examples; user beamline and treatment-planning cases
are not validation fixtures.

Two runnable scripts are also installed:

```r
source(system.file("examples", "tutorial_depth_dose.R", package = "ROpenTOPAS"))
source(system.file("examples", "tutorial_phase_space.R", package = "ROpenTOPAS"))
```

Read their comments and set the input paths first. The depth-dose script only
launches transport if `ROPENTOPAS_RUN=true` is explicitly set. By default it
reads the standard input, saves an edited copy and prints a dry-run plan.
The phase-space script needs an existing standard WriteASCII output.

For source development, check without regenerating the shipped help files:
`devtools::check(document = FALSE)`. R CMD check builds the vignettes when the
documentation dependencies are available; integration tests still use only the
configured standard OpenTOPAS examples and optional standard outputs.

## 1. TOPAS simulations: input files

| Operation | Function | Result |
| --- | --- | --- |
| Read a main input and includes | `read_topas_simulation()` | `topas_simulation` |
| Create from typed parameters or an existing simulation | `create_topas_simulation()` | `topas_simulation` |
| Inspect a parameter | `get_topas_parameter()` | Value or raw expression |
| Edit a parameter in a new object | `set_topas_parameter()` | New `topas_simulation` |
| Write effective declarations | `write_topas_simulation()` | Input file path |
| Launch OpenTOPAS or preview the launch | `run_topas_simulation()` | `topas_run` |

A simulation has class `topas_simulation`. Its `parameters`,
`definitions`, `includes`, `files`, `entities` and `metadata` retain provenance.
Arithmetic, time features and unknown compiled defaults remain explicit rather
than being guessed. The reader defaults to resolving includes relative to
its recorded working directory; `include_base = "file"` is available explicitly.

```r
examples_dir <- "/path/to/OpenTOPAS/examples"
input_file <- file.path(examples_dir, "Scoring", "DepthDose.txt")
sim <- read_topas_simulation(input_file, include_base = "file")

# Edits create a new object; sim and the distribution example remain unchanged.
edited <- set_topas_parameter(sim, "Ge/Phantom/HLZ", value = 15, unit = "cm")
get_topas_parameter(edited, "Ge/Phantom/HLZ")
write_topas_simulation(edited, "DepthDose-edited.txt")

# A dry run writes no files and launches no process.
plan <- run_topas_simulation(edited, dry_run = TRUE)
plan

# Explicitly launch only when ready:
# run <- run_topas_simulation(edited, executable = "/path/to/topas")
# run$status
# run$files
```

To create parameter declarations directly:

```r
sim <- create_topas_simulation(list(
  "Ts/Seed" = 42L,
  "So/Example/Type" = "Beam",
  "So/Example/BeamEnergy" = list(value = 100, unit = "MeV"),
  "So/Example/NumberOfHistoriesInRun" = 1000L,
  "So/Example/BeamEnergySpread" = list(type = "u", value = 0.5)
))
```

Dimensioned literals carry a unit; raw references/expressions can be supplied as
`list(type = "d", raw = "Tf/Energy/Value MeV")`. Double numeric values infer `u`,
integers infer `i`, logicals infer `b`, strings infer `s`, and vectors infer the
corresponding vector type. Explicit `type` is preferable when matching an existing
OpenTOPAS declaration. A collection of parameters is not a complete physics or
geometry validator; installed OpenTOPAS defaults and extensions still apply.

The current writer produces a **normalized flat input**, preserving raw RHS
expressions and available comments. It does not reproduce include layout or
original physical formatting. `inheritedValue` and self-inheritance expressions
are rejected because flattening would change their meaning. Untyped inherited
declarations require sufficient source type/changeability history. A full
simulation object retains that history; an isolated parameter table may not.
External data paths stay unchanged, so the recorded working directory matters.

Runs are synchronous and retain separate stdout/stderr logs and the exit status.
A nonzero exit status warns and is returned for inspection. Files are not replaced
unless `overwrite = TRUE` is supplied. The R working directory is restored after
execution. A run writes its input/logs, and OpenTOPAS may write the configured
simulation outputs in the chosen run directory.

## 2. TOPAS scorers: declarations and output files

| Operation | Function | Result |
| --- | --- | --- |
| Get all declared scorers | `get_topas_scorers(sim)` | Named list of scorer objects |
| Get one declared scorer | `get_topas_scorer(sim, name)` | `topas_scorer` |
| Get and load an existing output | `get_topas_scorer(sim, name, read = TRUE)` | Definition plus data |
| Read an output directly | `read_topas_scorer()` | `topas_scorer` |
| Write a supported output or cache | `write_topas_scorer()` | Paths written |

Every scorer has the same fields:

| Field | Meaning |
| --- | --- |
| `name`, `quantity`, `kind` | Scorer identity and output category |
| `definition` | Original scorer parameter declarations, when extracted from a simulation |
| `data` | Imported data.table, or NULL while only the definition is known |
| `metadata` | Format, source paths, layout and available units/provenance |

The simulation's `scorers` inventory table contains parameter declarations.
Use `get_topas_scorers()` to obtain scorer objects.
Definitions do not imply that results have already been generated.

```r
sim <- read_topas_simulation(input_file, include_base = "file")
scorers <- get_topas_scorers(sim)
definition <- get_topas_scorer(sim, "DoseAtPhantom")

# Once the standard example has produced its output:
# dose <- get_topas_scorer(sim, "DoseAtPhantom", read = TRUE,
#                          directory = "/path/to/standard-example-outputs")
# dose <- read_topas_scorer("DoseAtPhantom.csv")
# particles <- read_topas_scorer("ASCIIOutput.header", clean_names = TRUE)
# write_topas_scorer(dose, "DoseAtPhantom-copy.csv")
# write_topas_scorer(particles, "ASCIIOutput-copy")
# write_topas_scorer(dose, "DoseAtPhantom.rds")
```

`format` selects the file codec (`auto`, `binned_csv`, `phsp_ascii`, `rds`).
`layout` independently selects wide/long Cartesian data, avoiding confusion
between file format and table representation. Reader options such as units,
rotations, filters, `member`, `clean_names` and `nrows` go through `...` to the
internal format readers. These options are documented under `?read_topas_scorer`.

| Format | Read | Write |
| --- | --- | --- |
| Cartesian TOPAS CSV | Yes, including CSV in ZIP and wide/long data | Yes, when the full original spatial/bin/report layout is retained |
| ASCII PHSP/header pair | Yes, with optional columns | Yes, with retained column order and a consistent header |
| RDS cache | Yes | Yes; retains the entire R object |
| Binary/Limited PHSP, ROOT, XML, DICOM | Not yet | Not yet |

CSV writing retains component indices, scores, the original header and index
layout. A filtered/reduced selection must use RDS. World placement metadata
supplied during reading is not represented by native TOPAS CSV; RDS retains it.
PHSP header history counts are never inferred from particle rows. A partial read
or changed record count requires an explicit replacement `header`; the caller
must keep all header counts consistent after other particle/history edits too.
Existing output files require explicit `overwrite = TRUE`.

Output names that are expressions or run-dependent are not guessed. ROOT and XML
histogram containers and generated run suffixes need dedicated handling later.

## 3. Graphical output

| Input | Function | Display |
| --- | --- | --- |
| Simulation | `plot_topas_simulation(sim)` or `plot(sim)` | Interactive supported geometry via plotly |
| Binned scorer | `plot_topas_scorer(scorer)` or `plot(scorer)` | Local spatial profile/slice, or an energy-binned spectrum |
| PHSP scorer | `plot_topas_scorer(scorer)` or `plot(scorer)` | Weighted particle energy spectra |

```r
# Geometry, with the original viewer's options:
# plot(sim, colour_by = "material", opacity = 0.3)

# A depth-dose profile:
# plot(dose, type = "profile", axis = "z", report = "Mean")

# For a 3D scorer, a particular local slice:
# plot(dose, type = "slice", axis = "z", at = list(iz = 10))

# Original spectrum options also work with a PHSP object:
# plot(particles, separate_energy = TRUE, log_bins = TRUE)
```

Plots return the native `ggplot` or plotly object so themes/layers can be added.
Use `view <- plot_topas_simulation(sim, details = TRUE)` to inspect the full
reconstruction: `view$plot`, `view$meshes`, `view$transforms`, `view$issues`,
`view$assumptions`, `view$components` and `view$sources`.
`particle_spectra()` and `compare_particle_spectra()` return their full analysis
lists, including histograms and totals as well as plots.

Spatial plots use component-local coordinates. A 3D auto-slice identifies its
central index. Profiles, time/energy selections and spatially resolved spectra
require explicit selections when multiple cells/bins remain; values are not
silently summed or averaged. Binned energy plots show the selected report's
values without implicit energy-width normalization. PHSP spectra retain the
existing statistical-weight and linear-bin-width definitions.

## Migration from 0.2.0

| Removed helper | Replacement |
| --- | --- |
| `read_topas_input()` | `read_topas_simulation()` |
| `topas_get()` | `get_topas_parameter()` |
| `read_topas_phsp()`, `read_topas_binned_csv()` | `read_topas_scorer()`; raw table is now `scorer$data` |
| `plot_topas_geometry()` | `plot_topas_simulation(sim, details = TRUE)` for the full result; omit `details` for the plot |
| `print.topas_input()` | `print(sim)` dispatches to `print.topas_simulation()` |
| `topas_input_self_test()`, `topas_geometry_self_test()` | Standard-example checks in `tools/check.R` and `tests/default-examples.R` |

The removed names have no exported compatibility aliases. Re-read old
`topas_input` objects with `read_topas_simulation()` to obtain the current class.
The CSV and PHSP parsing algorithms remain internal to `read_topas_scorer()`.

Distinct utilities remain available: `particle_spectra()`,
`compare_particle_spectra()`, `add_A()`, `pdg_to_name()`, `pdg_to_particle`,
`topas_wide()`, `topas_parameter_dictionary()`, `topas_input_references()` and
`make_world_to_ct()`. The coordinate helper is still specific to its original
fixed patient arrangement. General coordinate transforms are future work.

## Validation: standard examples only

```sh
Rscript tools/check.R --examples-dir=/path/to/OpenTOPAS/examples
```

The nine actual standard example inputs are read from a local installation or
source tree. The suite checks the new object interfaces, declared scorers, and
creation/edit/write/read-back/dry-run operations based on DepthDose. Source files
are not modified and particle transport is not launched by validation.

Optionally set `OPENTOPAS_OUTPUT_DIR` to outputs generated by the standard
DepthDose and WriteASCII examples. It must contain `DoseAtPhantom.csv`,
`ASCIIOutput.header`, and `ASCIIOutput.phsp`. This enables native output read/write
round trips, cache checks and available plotting checks. No simulation case data
are bundled, and no uploaded cases are used as validation fixtures.

R CMD check runs the same suite when `OPENTOPAS_EXAMPLES_DIR` is set; otherwise
it reports a skip. The standalone checker requires the path and stops if absent.
Missing optional plotting packages are reported as skips.

**R execution, installation, transport and native-format compatibility have not
been verified in the creation workspace, which has no R interpreter.** Static
source/structure and archive checks are recorded under `inst/validation`.
The current target is OpenTOPAS 4.3.1; the upstream full commit remains unresolved.

## Optional dependencies and maintainer

| Feature | Dependencies |
| --- | --- |
| Core objects and file I/O | `data.table` |
| Scorer plots/spectra | `ggplot2`; `scales` for the original comparison helper |
| Geometry graphics | `plotly` |
| Saving geometry as HTML | `htmlwidgets` |
| Extended PDG lookup | R package `reticulate` plus Python package `particle` |

Maintainer: Andrea Attili. The contact email is a marked placeholder, and a
distribution license has not yet been selected. See ROADMAP.md for later work.
