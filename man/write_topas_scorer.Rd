\name{write_topas_scorer}
\alias{write_topas_scorer}
\encoding{UTF-8}
\title{Write a TOPAS Scorer Output or Package Cache}
\description{Write a TOPAS Scorer Output or Package Cache}
\usage{
write_topas_scorer(scorer, file, format = c("auto", "binned_csv", "phsp_ascii", "rds"),
                               overwrite = FALSE, header = NULL)
}
\arguments{
\item{scorer}{A topas_scorer containing data.}
\item{file}{Destination path or PHSP basename.}
\item{format}{Auto-detect, binned_csv, phsp_ascii or rds.}
\item{overwrite}{Explicitly allow replacement of existing output files.}
\item{header}{Optional replacement ASCII PHSP header, with consistent counts and column definitions.}
}
\value{
Invisibly a named vector of absolute paths written.
}
\details{
CSV output preserves the original report/bin and index layout and
  requires all imported bins/voxels. World-coordinate transforms are not encoded
  in TOPAS CSV; RDS retains the complete object. For PHSP, header counts are not
  guessed. Changing record count or writing a partial read requires an explicit
  replacement header. This writer does not implement Binary, ROOT or DICOM.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
cache <- tempfile(fileext = ".rds")
write_topas_scorer(dose, cache)
restored <- read_topas_scorer(cache)
native_copy <- tempfile(fileext = ".csv")
write_topas_scorer(dose, native_copy)
}
}
