\name{create_topas_simulation}
\alias{create_topas_simulation}
\encoding{UTF-8}
\title{Create a TOPAS Simulation}
\description{Construct an input object from typed parameter specifications or an existing parameter table.}
\usage{
create_topas_simulation(parameters, working_directory = getwd(), strict = TRUE)
}
\arguments{
\item{parameters}{Nonempty named list of values or specifications containing value,
  type and unit, or raw and type. A simulation or inventory parameters table is also accepted.}
\item{working_directory}{Directory used for relative external data paths;
  cloning a full simulation preserves its recorded directory unless overridden.}
\item{strict}{Stop on input inventory errors.}
}
\value{
A topas_simulation object. No simulation files are written to the working directory.
}
\details{
Numeric doubles infer u, integers infer i, logicals infer b, and strings
  infer s. Supplying unit infers d; vectors infer the corresponding v type.
  Set type explicitly when required. Raw expressions are never executed as R.
}
