\name{get_topas_parameter}
\alias{get_topas_parameter}
\encoding{UTF-8}
\title{Get a TOPAS Simulation Parameter}
\description{Get a TOPAS Simulation Parameter}
\usage{
get_topas_parameter(simulation, name, raw = FALSE, default)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{name}{Parameter name without type prefix; matching ignores case.}
\item{raw}{Return the raw expression instead of a resolved value.}
\item{default}{Value used if absent; omitted means an error.}
}
\value{
The typed value or raw expression.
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
get_topas_parameter(sim, "Ge/Phantom/HLZ")
get_topas_parameter(sim, "Ge/Phantom/HLZ", raw = TRUE)
get_topas_parameter(sim, "Ge/Optional/Type", default = NULL)
}
}
