\name{ROpenTOPAS-package}
\alias{ROpenTOPAS-package}
\alias{ROpenTOPAS}
\docType{package}
\title{Manage OpenTOPAS Simulations, Scorers and Graphics}
\description{
Three function families for simulation inputs, scorer definitions/data, and
graphical output. Simulation and scorer objects share consistent interfaces.
}
\details{
Use \code{read_topas_simulation()}, \code{create_topas_simulation()},
\code{write_topas_simulation()} and \code{run_topas_simulation()} for inputs.
Use \code{get_topas_scorers()}, \code{read_topas_scorer()} and
\code{write_topas_scorer()} for declarations and results. The \code{plot()}
methods display simulation geometry or scorer data. Distinct analysis utilities remain available. See the README for supported formats and validation status.
For worked examples, see \code{\link{ROpenTOPAS-tutorials}} and
\code{browseVignettes("ROpenTOPAS")}.
The planned equivalent Python package is named POpenTOPAS.
}
\author{Andrea Attili}
