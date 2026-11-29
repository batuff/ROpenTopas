\name{read_topas_binned_csv}
\alias{read_topas_binned_csv}
\encoding{UTF-8}
\title{Read Cartesian OpenTOPAS Scorer CSV Files}
\description{Read spatial scorers with multiple Report values and optional energy or
time binning. Supports explicit XYZ indices, one flat spatial index, or
an implicit complete spatial grid, as in neutron_spectrum.csv.}
\usage{
read_topas_binned_csv(
    file, member = NULL, format = c("wide", "long"),
    TransX = 0, TransY = 0, TransZ = 0,
    RotX = 0, RotY = 0, RotZ = 0,
    coordinate_unit = "mm", translation_unit = NULL,
    angle_unit = c("deg", "rad"), parents = NULL,
    index_mode = c("auto", "implicit", "single", "xyz"),
    spatial_order = c("z", "y", "x"),
    voxel_order = c("x", "y", "z"), voxel_id_start = 0L,
    extra_order = NULL,
    extra_bins = NULL, value_names = NULL,
    keep_special = TRUE, drop_zero = FALSE,
    zero_by = "auto", drop_empty_bins = FALSE,
    voxel_filter = NULL, bin_filter = NULL, show_progress = TRUE)
}
\arguments{
\item{file}{A CSV path, or a ZIP containing a CSV.}
\item{member}{CSV member to read from a ZIP; required if several exist.}
\item{format}{"wide" (one row per voxel) or "long" (one row per voxel
  and extra-bin combination, with Report statistics in separate columns).}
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
\item{show_progress}{Show fread progress.
}
}
\value{
A data.table. Attributes topas_header, topas_grid, topas_bin_map,
  topas_column_map, topas_quantity, topas_transform, and coordinate_unit
  retain metadata. Wide score columns are indexed by topas_column_map.
  topas_bin_map$selected records which combinations survive bin filtering.
  topas_zero_filter records the zero-filter settings.
  For active extra axes, energy_unit, energy_meaning, time_unit, and
  time_meaning are scalar attributes, not repeated data columns.
  The corresponding fields are also omitted from topas_bin_map.
  Access them with attr(result, "energy_unit"), for example.
}
\details{
Header units of scored quantities are preserved; scores are not divided
by energy/time-bin widths. Energy/time bounds remain in header units.
Unbounded bins have infinite bounds and NA midpoints. Unbinned axes
have NA bounds. No-incident bins have NA energy bounds.

Local voxel centres are relative to the centre of the Cartesian grid.
For a placement, F = Rz %*% Ry %*% Rx and p_parent = t(F) p_local + T.
Parent placements are applied outward. This does not read parameter
files, resolve time features, or infer geometry-specific grid offsets.

Wide output is recommended for large files. In long format, coordinates
are repeated for each retained extra-bin combination. Sparse implicit
grids are rejected because their missing voxel indices are ambiguous.

Voxel IDs do not change row order. Spatial indices ix/iy/iz remain
zero-based for either ID convention. Filtering preserves the full-grid
IDs, so gaps can occur. Long output repeats IDs across extra bins.
}
\examples{
\dontrun{
x <- read_topas_binned_csv("neutron_spectrum.zip")
attr(x, "topas_bin_map")
attr(x, "energy_unit")
attr(x, "energy_meaning")
y <- read_topas_binned_csv("dose.csv", RotY = 30, TransZ = 100)
}
}
