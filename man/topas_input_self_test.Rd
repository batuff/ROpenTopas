\name{topas_input_self_test}
\alias{topas_input_self_test}
\encoding{UTF-8}
\title{Run Regression Checks for the TOPAS Input Reader}
\description{Creates temporary synthetic input files and tests inheritance, vectors,
aliases, unit conversion, conflicts, dynamics, cycles and source tracking.
These checks do not launch TOPAS or validate installed physics modules.}
\usage{
topas_input_self_test(verbose = TRUE)
}
\arguments{
\item{verbose}{Print a success message.}
}
\value{
Invisibly TRUE when all checks pass; otherwise an error.
}
