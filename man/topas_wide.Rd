\name{topas_wide}
\alias{topas_wide}
\encoding{UTF-8}
\title{Make a Wide Display Table for TOPAS Entities}
\description{Make a Wide Display Table for TOPAS Entities}
\usage{
topas_wide(parameters, values = c("display", "raw"))
}
\arguments{
\item{parameters}{A category data.table from read_topas_simulation().}
\item{values}{"display" for typed text with units, or "raw" for expressions.}
}
\value{
One row per category/prefix/entity, with properties as columns.
  This is a display table; use the master list column for typed values.
}
