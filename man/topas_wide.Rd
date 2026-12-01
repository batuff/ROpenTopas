\name{topas_wide}
\alias{topas_wide}
\encoding{UTF-8}
\title{Make a Wide Display Table for TOPAS Entities}
\description{Make a Wide Display Table for TOPAS Entities}
\usage{
topas_wide(parameters, values = c("display", "raw"))
}
\arguments{
\item{parameters}{A category data.table from read_topas_simulation().}
\item{values}{"display" for typed text with units, or "raw" for expressions.}
}
\value{
One row per category/prefix/entity, with properties as columns.
  This is a display table; use the master list column for typed values.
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
topas_wide(sim$geometries)
topas_wide(sim$sources, values = "raw")
}
}
