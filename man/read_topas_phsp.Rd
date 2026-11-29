\name{read_topas_phsp}
\alias{read_topas_phsp}
\encoding{UTF-8}
\title{Read an OpenTOPAS ASCII phase-space file}
\description{Reads a matching .header/.phsp pair and returns a data.table.
Column names are extracted from the numbered definitions in the header,
rather than assuming a fixed column order.

Additional scored quantities, such as EventID, TrackID, vertex information
and creator process, are included automatically when present.}
\usage{
read_topas_phsp(file, clean_names = FALSE,
                            nrows = Inf, show_progress = TRUE)
}
\arguments{
\item{file}{Character string specifying the file basename or the path to
  either the .phsp or .header file. Both files must share the same basename.}
\item{clean_names}{Logical. If FALSE, preserve the header descriptions,
  including spaces and units. If TRUE, convert names to lowercase and
  replace sequences of non-alphanumeric characters with underscores.
  Duplicate names receive unique suffixes.}
\item{nrows}{Maximum number of phase-space records to read.
  Default: Inf, meaning all records.}
\item{show_progress}{Logical. Whether to display fread's progress indicator.
}
}
\value{
A data.table with one row per phase-space record and the following
  additional attributes:
  \itemize{
    \item topas_header: complete header, stored as a character vector.
    \item topas_columns: data.table mapping column numbers and original
      header descriptions to the returned column names.
  }
}
\details{
Only ASCII phase-space files are supported. Header column numbers must
be unique and consecutive, starting from 1. The number of data columns
must match the number of header definitions.

Values and units are preserved without conversion. Column types are
inferred by data.table::fread().

History identifiers are not reconstructed. Records representing empty
histories, when present, are retained.

Header metadata, such as history and particle counts, are retained as
text in topas_header; they are not parsed into separate numeric fields.

Use saveRDS()/readRDS() to preserve the table and its attributes.
Exporting with fwrite() does not preserve the header attributes.
}
\examples{
\dontrun{
particles <- read_topas_phsp("particles")
particles <- read_topas_phsp("particles.phsp", clean_names = TRUE)
particles <- read_topas_phsp("particles", nrows = 10000)

# Display the complete header:
cat(attr(particles, "topas_header"), sep = "\n")

# Inspect the column-name mapping:
attr(particles, "topas_columns")

# Preserve the data and header attributes:
saveRDS(particles, "particles.rds")
}
}
