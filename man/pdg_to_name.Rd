\name{pdg_to_name}
\alias{pdg_to_name}
\encoding{UTF-8}
\title{Convert PDG Codes to Scikit-HEP Particle Names}
\description{Look up unique PDG codes using the Python particle package through reticulate.}
\usage{
pdg_to_name(pdg, unknown = NA_character_)
}
\arguments{
\item{pdg}{Numeric or character vector of exactly representable integer PDG
  codes. Missing codes remain missing.}
\item{unknown}{Character value returned for unknown codes.}
}
\value{
A character vector in the same order as pdg.
}
\details{
Requires the optional R package reticulate and the Python package
  particle in its selected Python environment. No packages are installed
  automatically. Names follow Scikit-HEP conventions, not Geant4 conventions.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
  See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
# Requires reticulate and Python particle in the selected environment.
pdg_to_name(c(2212, 2112, 22, 1000060120))
}
}
