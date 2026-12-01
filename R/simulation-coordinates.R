#' Construct a World-to-CT Transform for a Specific Patient Setup
#'
#' Return a coordinate-transform function for the existing gantry/couch setup.
#' @param particle_times Particle times, in the same units as times.
#' @param times Strictly increasing, positive endpoints of a repeating schedule.
#' @param CouchRotY Couch schedule angles in degrees, one per endpoint.
#' @param GantryRot Gantry schedule angles in degrees, one per endpoint.
#' @param TransX,TransY,TransZ Patient translations in the group frame, using
#'   the same length unit as the coordinates and origin_xyz.
#' @param origin_xyz Numeric vector of three CT origin offsets.
#' @return A function accepting x, y, z vectors and returning a list of
#'   transformed x, y, z vectors, each with length length(particle_times).
#' @details Preserves the original setup-specific convention, including the
#'   fixed Patient RotX = -90 degrees and periodic time lookup. It is not a
#'   general DICOM orientation or arbitrary geometry transform. Exact schedule
#'   endpoints select the following interval; the final endpoint wraps to zero.
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' # Demonstrates only this helper's fixed patient-rotation convention.
#' transform <- make_world_to_ct(
#'   particle_times = c(0.25, 0.75), times = 1,
#'   CouchRotY = 0, GantryRot = 0,
#'   TransX = 0, TransY = 0, TransZ = 0, origin_xyz = c(0, 0, 0)
#' )
#' transform(x = c(1, 2), y = c(3, 4), z = c(5, 6))
#' }
#' @export
make_world_to_ct <- function(
    particle_times,
    times,
    CouchRotY,
    GantryRot,
    TransX, TransY, TransZ,
    origin_xyz
) {
  # TOPAS step interval end times
  n <- length(times)
  
  stopifnot(
    n > 0L,
    all(is.finite(times)),
    times[1] > 0,
    all(diff(times) > 0),
    length(CouchRotY) == n,
    length(GantryRot) == n,
    length(TransX) == 1L,
    length(TransY) == 1L,
    length(TransZ) == 1L,
    length(origin_xyz) == 3L,
    all(is.finite(particle_times)),
    all(particle_times >= 0)
  )
  
  # Select the configuration for each particle.
  # TOPAS Step functions repeat after the final endpoint.
  index <- findInterval(particle_times %% times[n], times) + 1L
  #print(index)
  
  gantry <- GantryRot[index] * pi / 180
  couch  <- CouchRotY[index] * pi / 180
  
  cg <- cos(gantry)
  sg <- sin(gantry)
  cc <- cos(couch)
  sc <- sin(couch)
  
  function(x, y, z) {
    stopifnot(
      length(x) == length(particle_times),
      length(y) == length(x),
      length(z) == length(x)
    )
    
    # World -> GroupPatient: rotation about Y, then Z
    x1 <-  cg * x + sg * z
    y1 <-  y
    z1 <- -sg * x + cg * z
    
    x_group <- cc * x1 - sc * y1
    y_group <- sc * x1 + cc * y1
    z_group <- z1
    
    # Subtract Patient translation in GroupPatient coordinates
    dx <- x_group - TransX
    dy <- y_group - TransY
    dz <- z_group - TransZ
    
    # Patient RotX = -90 degrees: (dx, dy, dz) -> (dx, dz, -dy)
    # Then shift to the requested CT coordinate origin
    list(
      x =  dx + origin_xyz[1],
      y =  dz + origin_xyz[2],
      z = -dy + origin_xyz[3]
    )
  }
}




