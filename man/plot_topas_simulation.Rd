\name{plot_topas_simulation}
\alias{plot_topas_simulation}
\encoding{UTF-8}
\title{Build an Interactive 3D View from a Parsed TOPAS Input}
\description{Build an Interactive 3D View from a Parsed TOPAS Input}
\usage{
plot_topas_simulation(simulation, components = NULL, coordinate_unit = "mm",
    opacity = 0.2, show_world = FALSE, respect_invisible = FALSE,
    show_sources = TRUE, background = "black",
    colour_by = c("material", "component"), resolution = 40L,
    overrides = NULL, details = FALSE)
}
\arguments{
\item{simulation}{A topas_simulation object.}
\item{components}{Optional component names to draw. Ancestor placements
  are still evaluated even when the ancestors are not selected for drawing.}
\item{coordinate_unit}{Length unit for the scene: nm, um, mm, cm or m.}
\item{opacity}{Surface opacity, from 0 to 1.}
\item{show_world}{Draw World when its shape is explicitly reconstructible.}
\item{respect_invisible}{Respect Ge/Component/Invisible. Default FALSE so
  the input geometry can be inspected independently of TOPAS display flags.}
\item{show_sources}{Draw labelled source-component origin markers.
  These are reference-frame origins, not sampled particle positions or rays.}
\item{background}{Scene and page background colour.}
\item{colour_by}{Either "material" or "component".}
\item{resolution}{Number of azimuthal subdivisions for curved surfaces.}
\item{overrides}{Optional named list of parameter overrides for this view.
  Numeric parameters require list(value = ..., unit = ...), for example
  list("Ge/Gantry/RotY" = list(value = 30, unit = "deg")).
  String and logical parameters can be supplied directly. Does not modify sim.
}
\item{details}{Return the full geometry reconstruction instead of only its plot.
}
}
\value{
A plotly widget by default. With details = TRUE, a list with
  plot (plotly widget), components (summary data.table),
  sources (source-frame markers), issues, assumptions, meshes (local and
  World coordinates plus triangle indices), and transforms (4x4 matrices).
}
\details{
Supported meshes: TsBox, full-azimuth TsCylinder (solid or hollow),
full-angle TsSphere (solid or hollow), G4Orb, full G4Ellipsoid and Group.
Group has a transform but no surface. Curved shapes are triangulated.
Angularly clipped shapes and clipped ellipsoids are reported as unsupported.

Placement uses actual Parent values, recursively composed to World. TOPAS's
frame matrix is F = Rz \%*\% Ry \%*\% Rx; local-to-parent is t(F) p + T.
Missing translations/rotations use zero. Missing RMin uses zero; missing
angular extents use the full solid. Every used default is listed in
assumptions. Required dimensions are never guessed.

Unresolved arithmetic or time-feature parameters are skipped with a reason,
unless explicitly overridden. This is a static envelope viewer, not a
Geant4 geometry engine, overlap checker or particle-transport simulation.
It does not reconstruct daughter structures generated internally by an
extension, DICOM anatomy, scorer grids, CAD data, fields or PHSP particles.
Mesh triangles are not clipped/subtracted against daughter volumes.
}
\seealso{
\link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
  See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
}
\examples{
\dontrun{
examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR")
sim <- read_topas_simulation(
  file.path(examples_dir, "Scoring", "DepthDose.txt"), include_base = "file"
)
plot_topas_simulation(sim, components = "Phantom", show_sources = FALSE)
view <- plot_topas_simulation(sim, components = "Phantom", show_sources = FALSE,
                              details = TRUE)
view$issues
view$assumptions
names(view$meshes)
}
}
