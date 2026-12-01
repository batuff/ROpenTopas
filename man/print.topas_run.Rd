\name{print.topas_run}
\alias{print.topas_run}
\encoding{UTF-8}
\title{Print a TOPAS Run or Launch Plan}
\description{Print a TOPAS Run or Launch Plan}
\usage{
\method{print}{topas_run}(x, ...)
}
\arguments{
\item{x}{A topas_run object.}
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
plan <- run_topas_simulation(sim, dry_run = TRUE)
print(plan)
}
}
