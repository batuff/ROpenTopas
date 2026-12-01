\name{set_topas_parameter}
\alias{set_topas_parameter}
\encoding{UTF-8}
\title{Set a TOPAS Simulation Parameter}
\description{Set a TOPAS Simulation Parameter}
\usage{
set_topas_parameter(simulation, name, value = NULL, type = NULL, unit = NULL, raw = NULL)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{name}{Parameter name without a type prefix.}
\item{value}{New literal value; omitted when supplying raw.}
\item{type}{TOPAS type code; for an existing parameter, defaults to its known type.}
\item{unit}{Length, energy or other unit for dimensioned literals.}
\item{raw}{One unevaluated TOPAS expression instead of a literal value.}
}
\value{
A new topas_simulation. Source files and the input object are not edited.
}
\details{
Produces a normalized inventory. Self-inheritance and inheritedValue
  expressions cannot currently be flattened and cause an explicit error.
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
edited <- set_topas_parameter(sim, "Ge/Phantom/HLZ", value = 15, unit = "cm")
get_topas_parameter(edited, "Ge/Phantom/HLZ")
# The original simulation still contains its original value.
get_topas_parameter(sim, "Ge/Phantom/HLZ")
}
}
