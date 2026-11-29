\name{get_topas_parameter}
\alias{get_topas_parameter}
\encoding{UTF-8}
\title{Get a TOPAS Simulation Parameter}
\description{Get a TOPAS Simulation Parameter}
\usage{
get_topas_parameter(simulation, name, raw = FALSE, default)
}
\arguments{
\item{simulation}{A topas_simulation or legacy topas_input object.}
\item{name}{Parameter name without type prefix; matching ignores case.}
\item{raw}{Return the raw expression instead of a resolved value.}
\item{default}{Value used if absent; omitted means an error.}
}
\value{
The typed value or raw expression.
}
