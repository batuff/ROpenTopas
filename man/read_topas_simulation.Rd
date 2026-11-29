\name{read_topas_simulation}
\alias{read_topas_simulation}
\encoding{UTF-8}
\title{Read a TOPAS Simulation}
\description{Parse a parameter file and its include graph into a topas_simulation object.}
\usage{
read_topas_simulation(file, working_directory = dirname(file),
                                  include_base = c("working_directory", "file"), ...)
}
\arguments{
\item{file}{Main TOPAS input file.}
\item{working_directory}{Simulation working directory; defaults to the main file's directory.}
\item{include_base}{Resolve includes against the working directory or each containing file.}
\item{\dots}{Other arguments passed to read_topas_input().}
}
\value{
A topas_simulation inheriting from topas_input, with the original inventory fields.
}
