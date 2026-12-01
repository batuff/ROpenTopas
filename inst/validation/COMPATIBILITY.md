# Compatibility record

Date: 2026-12-01

Package organization: simulations, scorers, graphical output.

Target upstream: https://github.com/OpenTOPAS/OpenTOPAS

Target version/reference: 4.3.1 / refs/tags/v4.3.1

Resolved full commit: not available in this workspace.

## Implemented scope

The API uses consistent simulation and scorer objects. Simulation operations
include creation, reading, typed editing,
normalized writing and explicit synchronous process execution. Scorer operations
separate declarations from loaded data and support Cartesian CSV, ASCII PHSP and
RDS caches. Plot methods return native plotly or ggplot objects. Version 0.3.0
removes eight superseded public functions. Reading, parameter lookup, printing
and geometry rendering use the canonical API directly; CSV/PHSP codecs remain
internal. Distinct analysis and coordinate utilities remain public. Geometry
meshes, transforms and issues are available with details = TRUE.

Simulation writing is normalized, not a lossless include-graph editor. Inherited
expressions and missing type/changeability history are rejected. Scorer writers
require retained layouts; phase-space header count consistency is explicit.
Unsupported native formats are not simulated by the RDS cache format.

Official references consulted include:

* https://opentopas.readthedocs.io/en/latest/parameters/intro/syntax.html
* https://opentopas.readthedocs.io/en/latest/parameters/scoring/output.html
* https://opentopas.readthedocs.io/en/latest/parameters/scoring/phasespace.html
* https://opentopas.readthedocs.io/en/latest/getting-started/install.html

## Validation scope

Only actual standard OpenTOPAS examples are validation sources. The suite reads
nine selected inputs from a local distribution, checks the primary objects and
scorer declarations, and exercises create/edit/write/read-back and dry-run flows
using those examples. A dry-run assertion checks that no input is written or
process launched. Distribution input checksums are verified after inspection.

If OPENTOPAS_OUTPUT_DIR is set, the suite reads outputs from standard DepthDose
and WriteASCII runs and checks native read/write round trips, RDS caching and
available graphics. No transport is launched by the test suite. No simulation
case files or surrogate output fixtures are bundled.

## Checks performed here

* Lexical delimiter/string checks of R code; this is not an R parser.
* Package exports, registered S3 methods and installed documentation checks.
* Comparison against the uploaded master to verify unchanged algorithms in the
  internal CSV/PHSP readers, transferred parameter getter and geometry renderer.
* Validation scope and removal checks, plus archive/file checksum integrity.

## Checks pending

* R installation, runtime tests and R CMD check: no R interpreter is available.
* Execution of the standard-input and optional standard-output checks.
* Launching OpenTOPAS through the new run interface and verifying native written
  files with the simulator, rather than only R read-back.
* Full upstream commit resolution and detailed source-level verification of
  includes, rotations, defaults and storage ordering.

A skipped external-data check is not a passed integration test. This is a
reviewable development package pending runtime verification.

## Documentation release 0.3.1

The documentation update adds five R Markdown vignettes, two installed tutorial
scripts, an index topic, examples for every export and function cross-references.
Executable algorithm tokens, namespace exports, and the integration-test suite
are unchanged from the available 0.3.0 source plus particle-name patches.

All 53 R vignette chunks and both scripts passed static string/delimiter checks.
Help-page links, brace structure and usage line widths were checked statically.
The separate standalone HTML preview was rendered with Pandoc; no R chunks were
executed. An R/knitr vignette build and R CMD check remain pending because an
R interpreter is unavailable here. The vignette recipes use eval = FALSE so
building documentation never launches transport or needs generated outputs.
