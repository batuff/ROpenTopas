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
