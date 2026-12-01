#' Add Nuclear Mass Numbers from PDG Codes
#'
#' Extract the mass number A from nuclear PDG codes. Protons and neutrons have
#' A = 1. Missing codes yield missing values.
#' @param DT A data.table containing a numeric PDG column.
#' @param other_A Mass number assigned to other particle codes; default zero.
#' @return Invisibly the input table, with an integer A column added by reference.
#' @details Modifies DT by reference. Use data.table::copy() first to retain an
#'   unmodified table. Nuclear codes are decoded as abs(PDG) modulo their
#'   mass-number field; this helper does not validate a nuclear database.
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' particles <- data.table::data.table(PDG = c(2212, 2112, 22, 1000060120))
#' add_A(particles)
#' particles
#' @export
add_A <- function(DT, other_A = 0L) {
  stopifnot(data.table::is.data.table(DT), "PDG" %in% names(DT))
  
  pdg <- abs(as.numeric(DT[["PDG"]]))
  
  A <- data.table::fcase(
    is.na(pdg),                  NA_real_,
    pdg >= 1e9 & pdg < 1.1e9,   (pdg %/% 10) %% 1000,
    pdg %in% c(2212, 2112),      1,  # Proton and neutron
    default = as.numeric(other_A)
  )
  
  data.table::set(DT, j = "A", value = as.integer(A))
  invisible(DT)
}

# ------------------------------------------------------------------------------

# pdg <- c(2212, 2112, 1000060120)
# unname(pdg_to_particle[as.character(pdg)])
# [1] "Proton" "Neutron" "Carbon-12"

#' Common PDG Codes and Readable Particle Labels
#'
#' A small convenience lookup preserved from the original scripts.
#' @format A named character vector. Names are PDG codes and values are labels.
#' @usage pdg_to_particle
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' unname(pdg_to_particle[c("2212", "2112", "22", "1000060120")])
#' @export
#' @details This is not a complete particle database. Unknown names return NA
#'   when indexed. Use pdg_to_name() for the optional Scikit-HEP lookup.
pdg_to_particle <- c(
  "2212"       = "Proton",
  "22"         = "Photon",
  "2112"       = "Neutron",
  "11"         = "Electron",
  "1000010020" = "Deuteron",
  "1000020040" = "Alpha",
  "1000010030" = "Triton",
  "-11"        = "Positron",
  "1000020030" = "Helium-3",
  "1000060130" = "Carbon-13",
  "1000080150" = "Oxygen-15",
  "1000030060" = "Lithium-6",
  "1000050100" = "Boron-10",
  "1000060120" = "Carbon-12",
  "1000080160" = "Oxygen-16",
  "1000070140" = "Nitrogen-14",
  "1000050110" = "Boron-11",
  "1000030070" = "Lithium-7",
  "1000040100" = "Beryllium-10",
  "1000070150" = "Nitrogen-15",
  "1000080140" = "Oxygen-14",
  "1000060100" = "Carbon-10",
  "1000040070" = "Beryllium-7",
  "1000060110" = "Carbon-11",
  "1000070120" = "Nitrogen-12",
  "1000040060" = "Beryllium-6",
  "1000040090" = "Beryllium-9",
  "1000060140" = "Carbon-14",
  "1000070130" = "Nitrogen-13",
  "1000020060" = "Helium-6",
  "1000070160" = "Nitrogen-16",
  "1000160320" = "Sulfur-32",
  "1000180390" = "Argon-39",
  "1000050080" = "Boron-8",
  "1000110230" = "Sodium-23",
  "1000130270" = "Aluminium-27",
  "1000200400" = "Calcium-40",
  "1000160340" = "Sulfur-34",
  "1000050120" = "Boron-12",
  "1000150310" = "Phosphorus-31",
  "1000150290" = "Phosphorus-29",
  "1000140290" = "Silicon-29"
)

