\name{pdg_to_particle}
\alias{pdg_to_particle}
\encoding{UTF-8}
\title{Common PDG Codes and Readable Particle Labels}
\description{A small convenience lookup preserved from the original scripts.}
\usage{
pdg_to_particle
}
\details{
This is not a complete particle database. Unknown names return NA
  when indexed. Use pdg_to_name() for the optional Scikit-HEP lookup.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
  See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
}
\format{
A named character vector. Names are PDG codes and values are labels.
}
\examples{
unname(pdg_to_particle[c("2212", "2112", "22", "1000060120")])
}
\keyword{datasets}
