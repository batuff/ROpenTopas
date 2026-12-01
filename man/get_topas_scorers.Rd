\name{get_topas_scorers}
\alias{get_topas_scorers}
\encoding{UTF-8}
\title{Get Scorers Declared by a Simulation}
\description{Get Scorers Declared by a Simulation}
\usage{
get_topas_scorers(simulation, names = NULL, read = FALSE, directory = NULL, ...)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{names}{Optional scorer names; matching is case-insensitive.}
\item{read}{Load existing output data as well as the definitions.}
\item{directory}{Directory used for relative OutputFile paths; defaults to the simulation directory.}
\item{\dots}{Options forwarded to read_topas_scorer() when read is TRUE.}
}
\value{
A named list of topas_scorer objects. Without read, data is NULL.
}
\details{
Declarations and results are distinct. Unresolved output names are
  retained in the definition but cannot be used to guess a data file. An absent
  OutputFile uses the scorer name, as specified by TOPAS. No run suffixes are guessed.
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
scorers <- get_topas_scorers(sim)
names(scorers)
scorers[["DoseAtPhantom"]]$definition
# Load only a requested output when it exists:
scorers <- get_topas_scorers(sim, names = "DoseAtPhantom", read = TRUE,
                           directory = Sys.getenv("OPENTOPAS_OUTPUT_DIR"))
}
}
