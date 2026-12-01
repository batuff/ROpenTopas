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
\item{\dots}{Format-specific reader options, described below.}
}
\value{
A topas_scorer with data, metadata, quantity, kind and optional definition.
}
\details{
Supported native TOPAS formats are Cartesian CSV and ASCII PHSP.
  RDS is a package cache format, not a TOPAS interchange format.

Cartesian CSV options (use layout rather than the internal format argument):
\describe{
\item{member}{CSV member to read from a ZIP; required if several exist.}
\item{TransX,TransY,TransZ}{TOPAS component translations; default zero.}
\item{RotX,RotY,RotZ}{TOPAS component frame rotations; default zero.}
\item{coordinate_unit}{Output length unit. Default "mm".}
\item{translation_unit}{Translation unit; NULL uses coordinate_unit.}
\item{angle_unit}{"deg" or "rad" for all placements.}
\item{parents}{List of parent placement lists, nearest parent first.
  Each uses TransX/Y/Z and RotX/Y/Z, with omitted values zero.}
\item{index_mode}{"auto", "implicit", "single", or "xyz".}
\item{spatial_order}{Spatial-index order, fastest first. TOPAS's usual
  Cartesian linear index uses c("z", "y", "x").}
\item{voxel_order}{Voxel-ID order, fastest first. Default c("x", "y", "z").
  Independent of spatial_order, which decodes the input file.}
\item{voxel_id_start}{First assigned voxel ID: 0 or 1. Default 0.}
\item{extra_order}{Extra dimensions, fastest first, excluding Report
  (Report always varies fastest). Required when BOTH energy and time
  appear, since joint ordering was not verified against a core writer.}
\item{extra_bins}{Optional list indexed by "energy" and/or "time".
  Each item supplies edges (finite increasing), unit, and optionally
  spacing ("linear" or "log"), meaning, and no_incident ("none",
  "first", or "last"). Overrides the corresponding header parsing.
  Joint binning must actually be present in the file, not inferred.}
\item{value_names}{Optional Report names overriding the header.}
\item{keep_special}{Keep underflow, overflow and no-incident categories.}
\item{drop_zero}{Remove zero-score data. In wide format, remove a voxel
  only if all selected bins are zero in zero_by reports. In long format,
  remove each zero voxel/bin combination. Default FALSE.}
\item{zero_by}{Report(s) used for zero testing. "auto" prefers Sum, falling
  back to Mean. Supply "Sum", "Mean", or c("Sum", "Mean") explicitly.
  Matching is case-insensitive. A row is removed only when every chosen
  value is exactly zero. Other reports such as Histories are ignored.
  NA and nonfinite values are retained, not treated as zero.}
\item{drop_empty_bins}{Remove a complete extra-bin combination if its
  zero_by values are zero across every selected voxel. Applies to wide
  and long output. Default FALSE. Does not merge or renumber bins.}
\item{voxel_filter}{Optional function(data.table) returning one nonmissing
  logical per voxel; applied before expanding extra bins.}
\item{bin_filter}{Optional function(bin_map) returning one nonmissing
  logical per extra-bin combination, applied before long expansion.}
\item{show_progress}{Show fread progress.}
}
Header units of scored quantities are preserved; scores are not divided
by energy/time-bin widths. Energy/time bounds remain in header units.
Unbounded bins have infinite bounds and NA midpoints. Unbinned axes
have NA bounds. No-incident bins have NA energy bounds.

Local voxel centres are relative to the centre of the Cartesian grid.
For a placement, F = Rz \%*\% Ry \%*\% Rx and p_parent = t(F) p_local + T.
Parent placements are applied outward. This does not read parameter
files, resolve time features, or infer geometry-specific grid offsets.

Wide output is recommended for large files. In long format, coordinates
are repeated for each retained extra-bin combination. Sparse implicit
grids are rejected because their missing voxel indices are ambiguous.

Voxel IDs do not change row order. Spatial indices ix/iy/iz remain
zero-based for either ID convention. Filtering preserves the full-grid
IDs, so gaps can occur. Long output repeats IDs across extra bins.

ASCII PHSP options:
\describe{
\item{clean_names}{Logical. If FALSE, preserve the header descriptions,
  including spaces and units. If TRUE, convert names to lowercase and
  replace sequences of non-alphanumeric characters with underscores.
  Duplicate names receive unique suffixes.}
\item{nrows}{Maximum number of phase-space records to read.
  Default: Inf, meaning all records.}
\item{show_progress}{Logical. Whether to display fread's progress indicator.}
}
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
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"),
                        clean_names = TRUE)
attr(ps$data, "topas_columns")
dose_long <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"),
                               layout = "long")
}
}
