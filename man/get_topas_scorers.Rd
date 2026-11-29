\name{get_topas_scorers}
\alias{get_topas_scorers}
\encoding{UTF-8}
\title{Get Scorers Declared by a Simulation}
\description{Get Scorers Declared by a Simulation}
\usage{
get_topas_scorers(simulation, names = NULL, read = FALSE, directory = NULL, ...)
}
\arguments{
\item{simulation}{A topas_simulation or legacy topas_input object.}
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
