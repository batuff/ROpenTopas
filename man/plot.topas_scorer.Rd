\name{plot.topas_scorer}
\alias{plot.topas_scorer}
\encoding{UTF-8}
\title{Plot a TOPAS Scorer Object}
\description{Plot a TOPAS Scorer Object}
\usage{
\method{plot}{topas_scorer}(x, ...)
}
\arguments{
\item{x}{A topas_scorer with loaded data.}
\item{\dots}{Arguments for plot_topas_scorer().}
}
\value{
A ggplot.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
plot(dose, type = "profile", axis = "z")
}
}
