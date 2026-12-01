\name{read_topas_simulation}
\alias{read_topas_simulation}
\encoding{UTF-8}
\title{Read an OpenTOPAS Simulation Parameter File}
\description{Build an auditable inventory of parameters declared in an input file and
its include graph. No TOPAS executable or external simulation data are read.}
\usage{
read_topas_simulation(file, working_directory = dirname(file),
    include_base = c("working_directory", "file"), defaults_files = NULL,
    strict = TRUE, resolve_aliases = TRUE, keep_lines = TRUE)
}
\arguments{
\item{file}{Main TOPAS parameter file.}
\item{include_base}{Resolve relative includes against the containing file
  ("file") or working_directory (default). Choose the convention used by
  your installation and directory layout; there is no fallback search.}
\item{working_directory}{Simulation working directory; defaults to the main file's directory.}
\item{defaults_files}{Optional ordinary TOPAS parameter files containing
  defaults for your installation. These are lower priority than the main
  file's include graph. No version-dependent defaults are invented.}
\item{strict}{Stop on missing files, syntax errors, duplicate definitions,
  conflicting sibling definitions, or incompatible inherited types.
  FALSE returns the inventory plus issues. Default TRUE.}
\item{resolve_aliases}{Resolve literals and simple parameter aliases.
  Arithmetic and inheritedValue expressions remain symbolic.}
\item{keep_lines}{Preserve physical source lines in simulation$lines.
}
}
\value{
A topas_simulation list of data.tables: parameters, definitions, includes,
  files, dependencies, links, entities, issues, dictionary, lines, geometries,
  materials, elements, isotopes, sources, physics, scorers, time_features,
  variance_reduction, graphics, chemistry, controls, and other. metadata is
  a list describing provenance, conventions, and limitations.
  parameters$value is a list column. Unresolved entries contain NULL.
}
\details{
Parameter keys are case-insensitive; quoted string values retain case.
A containing file overrides included definitions regardless of statement
position. Sibling conflicts are not resolved by include order. Definition
history and source locations are preserved. This is an input inventory,
not a full TOPAS grammar/type/runtime validator.

All raw expressions are retained. Scalars and literal vectors are typed;
simple aliases can be resolved, including common-unit conversions. Dynamic
time-feature values, arithmetic, inheritedValue, unknown-unit conversion,
runtime-generated parameters and compiled defaults not provided by the
user are not evaluated. They are explicitly marked in status/detail.

Extension parameters are retained even when their meaning is unknown.
Entity grouping uses declared anchor properties, with a documented path
heuristic otherwise. Actual geometry parenting uses Parent values, not
slashes inside a component name. External PHSP, DICOM, material databases,
geometry data and included C++ extensions are not loaded or reconstructed.

Relative includes may list multiple paths. A quoted path may contain spaces.
Comments begin with # outside quotes. Blank lines are ignored. Un-commented
continuation lines are appended to the preceding statement; a terminal
backslash is also accepted as a continuation marker.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_simulation}, \link{get_topas_parameter}.
  See \code{vignette("simulation-workflows", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR")
sim <- read_topas_simulation(
  file.path(examples_dir, "Scoring", "DepthDose.txt"), include_base = "file"
)
print(sim)
sim$includes
sim$issues
head(sim$parameters)
}
}
