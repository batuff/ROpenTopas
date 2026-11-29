\name{write_topas_simulation}
\alias{write_topas_simulation}
\encoding{UTF-8}
\title{Write a TOPAS Simulation Input}
\description{Write a TOPAS Simulation Input}
\usage{
write_topas_simulation(simulation, file, overwrite = FALSE)
}
\arguments{
\item{simulation}{A topas_simulation or legacy topas_input object.}
\item{file}{Destination text file; its parent directory must exist.}
\item{overwrite}{Explicitly allow replacement of an existing file.}
}
\value{
Invisibly the absolute output path.
}
\details{
Writes a normalized, flat snapshot of effective declarations, preserving
  raw expressions. Include layout and physical formatting are not reproduced.
  InheritedValue and self-inheritance expressions are rejected. External data
  paths are unchanged; retain the original working directory when running.
}
