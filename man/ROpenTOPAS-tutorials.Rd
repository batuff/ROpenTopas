\name{ROpenTOPAS-tutorials}
\alias{ROpenTOPAS-tutorials}
\title{Tutorials and Worked Examples for ROpenTOPAS}
\description{A learning path through simulation inputs, scorer outputs, geometry and particle spectra.}
\details{
Read the installed vignettes with \code{browseVignettes("ROpenTOPAS")}:
\describe{
\item{getting-started}{Read the standard DepthDose example, edit and save a copy, inspect a dry run, load output and plot.}
\item{simulation-workflows}{Includes, parameter inventories, types, raw expressions, environments, writing and execution.}
\item{scorers-and-geometry}{Declarations versus data, report/bin layouts, local coordinates, exports, caches and geometry details.}
\item{phase-space-analysis}{ASCII imports, column metadata, names, reference mode, selections, ancestry and normalization.}
\item{spectra-comparison}{Overlays, common bins, selected species, facets, axes, empty bins and troubleshooting.}
}
Vignette chunks are manual recipes. Building the guides does not execute them
or launch transport. Set \env{OPENTOPAS_EXAMPLES_DIR} to the local standard
example tree and \env{OPENTOPAS_OUTPUT_DIR} to actual standard outputs when
running the recipes. Source files are in the package's \file{vignettes} directory.
Install with built vignettes to use \code{vignette()} and \code{browseVignettes()}.
The source README explains how to build them.

Standalone scripts are installed under \file{examples/tutorial_depth_dose.R}
and \file{examples/tutorial_phase_space.R}. The former launches transport only
if \env{ROPENTOPAS_RUN} is explicitly set to \code{true}.
}
\examples{
\dontrun{
browseVignettes("ROpenTOPAS")
vignette("getting-started", package = "ROpenTOPAS")
system.file("examples", "tutorial_phase_space.R", package = "ROpenTOPAS")
}
}
\seealso{\code{\link{read_topas_simulation}}, \code{\link{read_topas_scorer}},
\code{\link{particle_spectra}}, \code{\link{compare_particle_spectra}}}
