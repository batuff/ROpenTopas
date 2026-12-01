\name{run_topas_simulation}
\alias{run_topas_simulation}
\encoding{UTF-8}
\title{Run an OpenTOPAS Simulation}
\description{Run an OpenTOPAS Simulation}
\usage{
run_topas_simulation(simulation, executable = "topas", working_directory = NULL,
                                 input_file = NULL, dry_run = FALSE, overwrite = FALSE)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{executable}{OpenTOPAS executable path or command name.}
\item{working_directory}{Run directory; defaults to the object's recorded directory.}
\item{input_file}{Optional generated input path; default is a unique file in the run directory.}
\item{dry_run}{Return a launch plan without writing files or launching a process.}
\item{overwrite}{Allow replacing the generated input and log files.}
}
\value{
A topas_run containing the command, paths, exit status and simulation.
}
\details{
Runs synchronously and keeps separate stdout and stderr logs. The R
  working directory is restored after execution. Nonzero exit status produces
  a warning and remains available in the returned object. Dry runs need no executable.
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
plan <- run_topas_simulation(sim, executable = "/path/to/topas", dry_run = TRUE)
print(plan)
plan$files
# Explicit transport after configuring the simulator environment:
# run <- run_topas_simulation(sim, executable = "/path/to/topas")
}
}
