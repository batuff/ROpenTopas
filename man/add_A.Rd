\name{add_A}
\alias{add_A}
\encoding{UTF-8}
\title{Add Nuclear Mass Numbers from PDG Codes}
\description{Extract the mass number A from nuclear PDG codes. Protons and neutrons have
A = 1. Missing codes yield missing values.}
\usage{
add_A(DT, other_A = 0L)
}
\arguments{
\item{DT}{A data.table containing a numeric PDG column.}
\item{other_A}{Mass number assigned to other particle codes; default zero.}
}
\value{
Invisibly the input table, with an integer A column added by reference.
}
\details{
Modifies DT by reference. Use data.table::copy() first to retain an
  unmodified table. Nuclear codes are decoded as abs(PDG) modulo their
  mass-number field; this helper does not validate a nuclear database.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
  See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
particles <- data.table::data.table(PDG = c(2212, 2112, 22, 1000060120))
add_A(particles)
particles
}
