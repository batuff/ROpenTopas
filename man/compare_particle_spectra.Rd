\name{compare_particle_spectra}
\alias{compare_particle_spectra}
\encoding{UTF-8}
\title{Compare Existing Particle Energy Spectra Without Rebinning}
\description{Combines outputs from particle_spectra(), matching particles by code while
retaining each dataset's original energy bins.}
\usage{
compare_particle_spectra(
    results,
    normalize = NULL,
    particles = NULL,
    min_particles = 0,
    log_energy = TRUE,
    separate_energy = TRUE,
    facet_ncol = NULL,
    y_transform = c("linear", "pseudo_log", "sqrt", "log10"),
    y_sigma = 1,
    y_breaks = NULL,
    math_y_ticks = TRUE,
    energy_unit = "MeV",
    x_label = NULL,
    y_label = NULL,
    title = NULL,
    subtitle = NULL,
    caption = NULL,
    legend_title = "Simulation"
)
}
\arguments{
\item{results}{Named list of outputs from particle_spectra().
  List names identify the datasets.}
\item{normalize}{NULL preserves the existing spectrum values and checks
  their normalization for consistency. FALSE recalculates differential
  weighted spectra. TRUE recalculates unit-area spectra per species
  and dataset.}
\item{particles}{Optional vector of particle codes to include.}
\item{min_particles}{Minimum included unweighted record count.
  A species is plotted if at least one dataset meets this threshold.}
\item{log_energy}{Use a logarithmic energy axis.}
\item{separate_energy}{Allow independent energy ranges between facets.}
\item{facet_ncol}{Number of facet columns.}
\item{y_transform}{"linear", "pseudo_log", "sqrt", or "log10".}
\item{y_sigma}{Positive transition parameter for pseudo-log scaling.}
\item{y_breaks}{Optional numeric breaks or a break-generating function.}
\item{math_y_ticks}{Use mathematical power-of-ten labels for pseudo-log
  and log10 y-axes.}
\item{energy_unit}{Energy unit for default labels; no conversion.}
\item{x_label,y_label}{Optional axis labels, including expression().}
\item{title,subtitle,caption}{Optional annotations, including expression().}
\item{legend_title}{Legend title, including expression().
}
}
\value{
A list containing spectra, totals, normalization, and plot.
}
\details{
No rebinning or interpolation is performed. Lines connect the original
bin midpoints. Energy units, statistical-weight definitions, and exposure
normalization must be compatible between datasets.

With normalize = NULL, the function checks each nonempty species against
the weighted and unit-area definitions. Ambiguous cases, such as a total
weight of one, are compatible with either definition.

Facets are ordered by decreasing total unweighted record count across
datasets. The plotting threshold does not remove returned data.
}
