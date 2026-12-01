\name{plot_topas_scorer}
\alias{plot_topas_scorer}
\encoding{UTF-8}
\title{Plot a TOPAS Scorer According to Its Data}
\description{Display a spatial profile, Cartesian slice, or energy spectrum without silently
combining voxels or reported statistical quantities.}
\usage{
plot_topas_scorer(scorer, type = c("auto", "profile", "slice", "spectrum"),
  report = NULL, axis = NULL, at = list(), log_energy = FALSE, ...)
}
\arguments{
\item{scorer}{A topas_scorer with loaded data.}
\item{type}{Auto-select, profile, slice, or spectrum.}
\item{report}{Binned scorer statistic; defaults to Sum, then Mean, then the first report.}
\item{axis}{Profile axis or slice normal, x/y/z; NULL chooses from the grid dimensions.}
\item{at}{Named list of spatial indices ix/iy/iz or energy_bin/time_bin selections.}
\item{log_energy}{Use a logarithmic energy axis for an energy-binned scorer.}
\item{\dots}{For phase space, options for particle_spectra(). Binned plots are customized
  using the returned ggplot rather than additional arguments.}
}
\value{
A ggplot. For phase space this is the existing weighted particle-spectrum plot.
}
\details{
Cartesian plots use component-local coordinates. A 3D slice defaults
  to a central plane and identifies its index. Profiles require selections for
  other varying spatial dimensions. Spatially resolved energy spectra require
  one selected voxel. No sum or average is performed implicitly. Underflow and
  overflow bins have no finite energy centre and are omitted from spectra.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
reports <- unique(attr(dose$data, "topas_column_map")$report)
plot_topas_scorer(dose, type = "profile", axis = "z", report = reports[[1L]])
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
plot_topas_scorer(ps, log_bins = TRUE)
}
}
