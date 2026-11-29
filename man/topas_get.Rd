\name{topas_get}
\alias{topas_get}
\encoding{UTF-8}
\title{Retrieve a Parameter from a TOPAS Input Inventory}
\description{Retrieve a Parameter from a TOPAS Input Inventory}
\usage{
topas_get(simulation, name, raw = FALSE, default)
}
\arguments{
\item{simulation}{Output of read_topas_input().}
\item{name}{Case-insensitive parameter name, without type prefix.}
\item{raw}{Return the verbatim right-hand side instead of a typed value.}
\item{default}{Value returned if the parameter is absent. If omitted,
  an absent parameter is an error. Unresolved typed values always error.}
}
\value{
The typed value, raw string, or supplied absent-parameter default.
}
