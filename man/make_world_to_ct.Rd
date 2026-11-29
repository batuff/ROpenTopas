\name{make_world_to_ct}
\alias{make_world_to_ct}
\encoding{UTF-8}
\title{Construct a World-to-CT Transform for a Specific Patient Setup}
\description{Return a coordinate-transform function for the existing gantry/couch setup.}
\usage{
make_world_to_ct(
    particle_times,
    times,
    CouchRotY,
    GantryRot,
    TransX, TransY, TransZ,
    origin_xyz
)
}
\arguments{
\item{particle_times}{Particle times, in the same units as times.}
\item{times}{Strictly increasing, positive endpoints of a repeating schedule.}
\item{CouchRotY}{Couch schedule angles in degrees, one per endpoint.}
\item{GantryRot}{Gantry schedule angles in degrees, one per endpoint.}
\item{TransX,TransY,TransZ}{Patient translations in the group frame, using
  the same length unit as the coordinates and origin_xyz.}
\item{origin_xyz}{Numeric vector of three CT origin offsets.}
}
\value{
A function accepting x, y, z vectors and returning a list of
  transformed x, y, z vectors, each with length length(particle_times).
}
\details{
Preserves the original setup-specific convention, including the
  fixed Patient RotX = -90 degrees and periodic time lookup. It is not a
  general DICOM orientation or arbitrary geometry transform. Exact schedule
  endpoints select the following interval; the final endpoint wraps to zero.
}
