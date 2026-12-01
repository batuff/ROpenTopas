\name{particle_spectra}
\alias{particle_spectra}
\encoding{UTF-8}
\title{Generate and Plot Particle Energy Spectra}
\description{Calculates energy spectra from phase-space records, grouped by particle
code. Supports statistical weights, automatic binning, independent energy
ranges, and filtering of plotted species by record count.}
\usage{
particle_spectra(
    particles,
    energy_col = "Energy [MeV]",
    particle_col = "Particle Type (in PDG Format)",
    particle_name_col = "particle_name",
    weight_col = "Weight",
    breaks = "auto",
    log_bins = TRUE,
    separate_energy = FALSE,
    normalize = FALSE,
    min_particles = 0,
    max_bins = 200,
    energy_unit = "MeV",
    facet = TRUE
)
}
\arguments{
\item{particles}{A data.table or data.frame containing phase-space records.}
\item{energy_col}{Name of the numeric kinetic-energy column.
  Default: "Energy [MeV]".}
\item{particle_col}{Name of the particle-code column.
  Default: "Particle Type (in PDG Format)".}
\item{particle_name_col}{Name of an optional particle-name column.
  Default: "particle_name". Missing or blank names fall back to particle
  codes. Set to NULL to use codes exclusively.}
\item{weight_col}{Name of the numeric statistical-weight column.
  Default: "Weight". Set to NULL to assign unit weight to every record.}
\item{breaks}{Either "auto", a positive integer specifying the number of
  bins, or a numeric vector of strictly increasing bin edges.
  Default: "auto".}
\item{log_bins}{Logical. If TRUE, automatically generated bins are spaced
  uniformly in log-energy and the plot uses a logarithmic energy axis.
  Explicit edges are used unchanged. Default: TRUE.}
\item{separate_energy}{Logical. If TRUE, generate bin edges independently
  for each species and allow independent facet energy scales. Requires
  facet = TRUE. Explicit bin edges override independent binning.
  Default: FALSE.}
\item{normalize}{Logical. If TRUE, normalize each species spectrum to unit
  area over its included energy range. Default: FALSE.}
\item{min_particles}{Minimum number of unweighted included records required
  for a species to appear in the plot. Does not remove species from the
  returned tables. Default: 0.}
\item{max_bins}{Maximum number of automatically selected bins.
  Does not limit an explicitly requested bin count. Default: 200.}
\item{energy_unit}{Energy unit used in axis labels. No unit conversion
  is performed. Default: "MeV".}
\item{facet}{Logical. If TRUE, use a separate panel for each species.
  Otherwise, overlay spectra. Default: TRUE.
}
}
\value{
A named list containing:
\describe{
  \item{spectra}{A data.table containing particle codes, labels, bin indices,
    energy bounds and midpoints, bin widths, record counts, summed weights,
    species totals, differential spectra, and a plotted indicator.}
  \item{totals}{Species counts, summed weights, labels, and plotting status,
    ordered by decreasing record count.}
  \item{binning}{Energy ranges and bin counts for each species.}
  \item{breaks}{A named list of bin-edge vectors, indexed by particle code.}
  \item{plot}{The ggplot object.}
}
}
\details{
Automatic binning uses the Freedman-Diaconis rule on energy, or log-energy
when log_bins is TRUE. Bin selection uses unweighted records and is capped
by max_bins. Monoenergetic species receive a finite plotting range.

Spectra equal the sum of weights in each bin divided by its LINEAR energy
width, including for logarithmic bins. With unit weights, this is dN/dE.
Normalized spectra integrate to one over the included bins.

Records with missing particle codes, nonfinite or negative energy, or
nonfinite or nonpositive weight are excluded. Zero-energy records are
also excluded when log_bins is TRUE. Records outside explicit bin edges
are excluded. Empty bins are retained.

Facets and legends are ordered by decreasing unweighted record count
after filtering and energy-range selection. Particle codes resolve ties.

Grouping always uses particle codes. The first available nonblank name
differing from the code is used as its label. Codes are appended when
different species share a name.

The input is not modified. No normalization to original irradiation
histories, scoring area, fluence, or dose is performed.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
  See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
ps <- add_topas_particle_names(ps)
result <- particle_spectra(ps$data, log_bins = TRUE, max_bins = 100)
result$plot
head(result$spectra)
result$totals
# For cleaned header names, pass energy_col, particle_col and weight_col explicitly.
}
}
