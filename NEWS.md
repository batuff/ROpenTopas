# ROpenTOPAS 0.3.1

* Add five vignettes and two runnable standard-example tutorial scripts.
* Add examples and cross-references for all 27 exported functions/methods/data.
* Document particle names and reference mode, primary/secondary selection,
  spectrum comparisons, axes, empty bins, normalization and troubleshooting.
* Add a tutorial index and vignette-building instructions.
* Documentation recipes never launch transport during vignette rendering.
* No executable package algorithms or integration-test inputs are changed.

# ROpenTOPAS 0.3.0

* Remove eight superseded public functions and their help pages: read_topas_input,
  topas_get, print.topas_input, read_topas_phsp, read_topas_binned_csv,
  plot_topas_geometry, topas_input_self_test and topas_geometry_self_test.
* Use a single simulation class and implement reading, parameter lookup,
  printing and geometry plotting directly through the canonical API.
* Retain CSV/PHSP codecs internally; document their options on read_topas_scorer.
* Add details = TRUE to plot_topas_simulation for meshes, transforms and issues.
* Keep distinct spectrum, particle, coordinate and table-inspection utilities.
* Preserve the scorer plotting lookup fix and standard-example-only checks.

# ROpenTOPAS 0.2.0

* Organize the primary API into simulations, scorers and graphical output.
* Add consistent simulation, scorer and run objects while retaining legacy helpers.
* Add simulation creation, parameter editing, normalized writing and synchronous
  execution with dry-run plans and separate process logs.
* Add scorer extraction, unified readers, supported native writers and RDS caches.
* Add native plotly/ggplot entry points and S3 plot methods, with explicit bin/cell
  selections rather than implicit physical aggregation.
* Reorganize source files by family and extend standard-example-only validation.
* Runtime validation remains pending in an R-enabled environment.

# ROpenTOPAS 0.1.2

* Restrict automatic validation to actual standard OpenTOPAS example inputs
  supplied through OPENTOPAS_EXAMPLES_DIR or --examples-dir.
* Require a complete local example tree for the standalone validation command;
  report a skip during R CMD check when that external input is absent.
* Remove case-specific validation data, checks, audits and demonstrations.
* Record future function ideas separately from validation.
* Preserve existing computational functions and public interfaces.

# ROpenTOPAS 0.1.1

* Development snapshot adding reference-input checks, superseded by the
  standard-example-only suite in 0.1.2.

# ROpenTOPAS 0.1.0

* Package the existing R helper functions with namespace imports, registered
  printing, installed documentation, and optional plotting/Python dependencies.
