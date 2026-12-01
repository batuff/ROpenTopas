\name{topas_parameter_dictionary}
\alias{topas_parameter_dictionary}
\encoding{UTF-8}
\title{Dictionary of Common TOPAS Parameter Meanings}
\description{Concise independently written descriptions linked to official documentation.
Extension and unlisted parameters remain available without invented meanings.}
\usage{
topas_parameter_dictionary()
}
\value{
A data.table of prefix/property regular expressions and descriptions.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{read_topas_simulation}, \link{get_topas_parameter}.
  See \code{vignette("simulation-workflows", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
dictionary <- topas_parameter_dictionary()
head(dictionary)
names(dictionary)
}
