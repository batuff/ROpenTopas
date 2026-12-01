\name{get_topas_scorer}
\alias{get_topas_scorer}
\encoding{UTF-8}
\title{Get One Scorer Declared by a Simulation}
\description{Get One Scorer Declared by a Simulation}
\usage{
get_topas_scorer(simulation, name, ...)
}
\arguments{
\item{simulation}{A simulation object.}
\item{name}{One declared scorer name.}
\item{\dots}{Arguments for get_topas_scorers(), including read and directory.}
}
\value{
One topas_scorer object.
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
definition <- get_topas_scorer(sim, "DoseAtPhantom")
is.null(definition$data)
dose <- get_topas_scorer(sim, "DoseAtPhantom", read = TRUE,
                         directory = Sys.getenv("OPENTOPAS_OUTPUT_DIR"))
}
}
