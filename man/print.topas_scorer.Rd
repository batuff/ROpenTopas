\name{print.topas_scorer}
\alias{print.topas_scorer}
\encoding{UTF-8}
\title{Print a TOPAS Scorer}
\description{Print a TOPAS Scorer}
\usage{
\method{print}{topas_scorer}(x, ...)
}
\arguments{
\item{x}{A topas_scorer object.}
\item{\dots}{Unused.}
}
\value{
Invisibly x.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
print(dose)
}
}
