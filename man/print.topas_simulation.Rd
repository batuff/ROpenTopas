\name{print.topas_simulation}
\alias{print.topas_simulation}
\encoding{UTF-8}
\title{Print a TOPAS Simulation}
\description{Print a TOPAS Simulation}
\usage{
\method{print}{topas_simulation}(x, ...)
}
\arguments{
\item{x}{A topas_simulation object.}
\item{\dots}{Unused.}
}
\value{
Invisibly x.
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
}
}
