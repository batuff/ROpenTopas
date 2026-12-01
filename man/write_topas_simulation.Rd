\name{write_topas_simulation}
\alias{write_topas_simulation}
\encoding{UTF-8}
\title{Write a TOPAS Simulation Input}
\description{Write a TOPAS Simulation Input}
\usage{
write_topas_simulation(simulation, file, overwrite = FALSE)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{file}{Destination text file; its parent directory must exist.}
\item{overwrite}{Explicitly allow replacement of an existing file.}
}
\value{
Invisibly the absolute output path.
}
\details{
Writes a normalized, flat snapshot of effective declarations, preserving
  raw expressions. Include layout and physical formatting are not reproduced.
  InheritedValue and self-inheritance expressions are rejected. External data
  paths are unchanged; retain the original working directory when running.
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
path <- tempfile(fileext = ".txt")
write_topas_simulation(sim, path)
restored <- read_topas_simulation(path)
print(restored)
}
}
