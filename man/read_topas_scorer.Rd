\name{read_topas_scorer}
\alias{read_topas_scorer}
\encoding{UTF-8}
\title{Read a TOPAS Scorer Output}
\description{Import a supported output into a common object containing data, metadata and provenance.}
\usage{
read_topas_scorer(file, format = c("auto", "binned_csv", "phsp_ascii", "rds"),
                              layout = c("wide", "long"), name = NULL, ...)
}
\arguments{
\item{file}{CSV, ZIP containing CSV, PHSP basename/pair member, or RDS object.}
\item{format}{Auto-detect, Cartesian binned_csv, phsp_ascii, or rds.}
\item{layout}{Wide or long representation for Cartesian CSV data.}
\item{name}{Optional scorer name; defaults to the input basename.}
\item{\dots}{Options for read_topas_binned_csv() or read_topas_phsp().}
}
\value{
A topas_scorer with data, metadata, quantity, kind and optional definition.
}
\details{
Supported native TOPAS formats are Cartesian CSV and ASCII PHSP.
  RDS is a package cache format, not a TOPAS interchange format.
}
