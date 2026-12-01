\name{plot.topas_simulation}
\alias{plot.topas_simulation}
\encoding{UTF-8}
\title{Plot a TOPAS Simulation Object}
\description{Plot a TOPAS Simulation Object}
\usage{
\method{plot}{topas_simulation}(x, ...)
}
\arguments{
\item{x}{A topas_simulation.}
\item{\dots}{Arguments for plot_topas_simulation().}
}
\value{
A plotly widget.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR")
sim <- read_topas_simulation(
  file.path(examples_dir, "Scoring", "DepthDose.txt"), include_base = "file"
)
plot(sim, components = "Phantom", show_sources = FALSE)
}
}
