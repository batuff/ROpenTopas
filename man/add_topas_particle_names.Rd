\name{add_topas_particle_names}
\alias{add_topas_particle_names}
\encoding{UTF-8}
\title{Add Particle Names to a TOPAS Phase-Space Scorer}
\description{Add readable particle labels to a loaded phase-space scorer.
The default lookup uses the package's built-in PDG dictionary, without Python.}
\usage{
add_topas_particle_names(scorer, pdg_col = NULL,
    name_col = "particle_name", lookup = c("builtin", "scikit_hep"),
    overwrite = FALSE, by_reference = FALSE)
}
\arguments{
\item{scorer}{A topas_scorer with loaded phase-space data.}
\item{pdg_col}{PDG column name, or NULL to use the header metadata and then
  standard original/cleaned column names.}
\item{name_col}{Name of the added column; default particle_name is used
  automatically by plot_topas_scorer().}
\item{lookup}{Either builtin or scikit_hep. The latter requires reticulate
  and the Python particle package configured for pdg_to_name().}
\item{overwrite}{Allow replacing an existing derived label column.}
\item{by_reference}{If TRUE, modify scorer$data directly, including any
  other objects sharing that data.table. Default FALSE returns a copied table.}
}
\value{
A topas_scorer with the added label column. Its data.table is copied
  unless by_reference = TRUE. Assignment is optional in by-reference mode.
  Unknown codes are labelled PDG followed by the code. Missing codes remain NA.
}
\details{
With the default by_reference = FALSE, the input scorer is unchanged.
  PDG codes, record order, units and header metadata are unchanged in both modes.
  Metadata supports both original and cleaned column names.
  Ambiguous PDG columns require an explicit pdg_col.
  The label column is for analysis, not a native TOPAS PHSP field. Save the
  enriched scorer as RDS; use the original scorer for native PHSP export.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
  See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
named_ps <- add_topas_particle_names(ps)
unique(named_ps$data$particle_name)
plot(named_ps)
# A deliberate in-place change; aliases of ps$data also see the column:
add_topas_particle_names(ps, by_reference = TRUE)
write_topas_scorer(named_ps, tempfile(fileext = ".rds"))
}
}
