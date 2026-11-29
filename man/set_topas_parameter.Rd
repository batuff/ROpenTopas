\name{set_topas_parameter}
\alias{set_topas_parameter}
\encoding{UTF-8}
\title{Set a TOPAS Simulation Parameter}
\description{Set a TOPAS Simulation Parameter}
\usage{
set_topas_parameter(simulation, name, value = NULL, type = NULL, unit = NULL, raw = NULL)
}
\arguments{
\item{simulation}{A topas_simulation or legacy topas_input object.}
\item{name}{Parameter name without a type prefix.}
\item{value}{New literal value; omitted when supplying raw.}
\item{type}{TOPAS type code; for an existing parameter, defaults to its known type.}
\item{unit}{Length, energy or other unit for dimensioned literals.}
\item{raw}{One unevaluated TOPAS expression instead of a literal value.}
}
\value{
A new topas_simulation. Source files and the input object are not edited.
}
\details{
Produces a normalized inventory. Self-inheritance and inheritedValue
  expressions cannot currently be flattened and cause an explicit error.
}
