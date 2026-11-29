#' Read an OpenTOPAS ASCII phase-space file
#'
#' Reads a matching .header/.phsp pair and returns a data.table.
#' Column names are extracted from the numbered definitions in the header,
#' rather than assuming a fixed column order.
#'
#' Additional scored quantities, such as EventID, TrackID, vertex information
#' and creator process, are included automatically when present.
#'
#' @param file Character string specifying the file basename or the path to
#'   either the .phsp or .header file. Both files must share the same basename.
#' @param clean_names Logical. If FALSE, preserve the header descriptions,
#'   including spaces and units. If TRUE, convert names to lowercase and
#'   replace sequences of non-alphanumeric characters with underscores.
#'   Duplicate names receive unique suffixes.
#' @param nrows Maximum number of phase-space records to read.
#'   Default: Inf, meaning all records.
#' @param show_progress Logical. Whether to display fread's progress indicator.
#'
#' @return A data.table with one row per phase-space record and the following
#'   additional attributes:
#'   \itemize{
#'     \item topas_header: complete header, stored as a character vector.
#'     \item topas_columns: data.table mapping column numbers and original
#'       header descriptions to the returned column names.
#'   }
#'
#' @details
#' Only ASCII phase-space files are supported. Header column numbers must
#' be unique and consecutive, starting from 1. The number of data columns
#' must match the number of header definitions.
#'
#' Values and units are preserved without conversion. Column types are
#' inferred by data.table::fread().
#'
#' History identifiers are not reconstructed. Records representing empty
#' histories, when present, are retained.
#'
#' Header metadata, such as history and particle counts, are retained as
#' text in topas_header; they are not parsed into separate numeric fields.
#'
#' Use saveRDS()/readRDS() to preserve the table and its attributes.
#' Exporting with fwrite() does not preserve the header attributes.
#'
#' @examples
#' \dontrun{
#' particles <- read_topas_phsp("particles")
#' particles <- read_topas_phsp("particles.phsp", clean_names = TRUE)
#' particles <- read_topas_phsp("particles", nrows = 10000)
#'
#' # Display the complete header:
#' cat(attr(particles, "topas_header"), sep = "\n")
#'
#' # Inspect the column-name mapping:
#' attr(particles, "topas_columns")
#'
#' # Preserve the data and header attributes:
#' saveRDS(particles, "particles.rds")
#' }
#' @export
read_topas_phsp <- function(file, clean_names = FALSE,
                            nrows = Inf, show_progress = TRUE) {
  
  # Accept a basename, .phsp file, or .header file.
  base <- sub("\\.(phsp|header)$", "", file, ignore.case = TRUE)
  
  header_file <- paste0(base, ".header")
  phsp_file   <- paste0(base, ".phsp")
  
  for (path in c(header_file, phsp_file)) {
    if (!file.exists(path))
      stop("File not found: ", path, call. = FALSE)
  }
  
  header <- readLines(header_file, warn = FALSE)
  
  if (any(grepl("binary|limited", head(header, 3),
                ignore.case = TRUE))) {
    stop("This function reads ASCII phase-space files only.",
         call. = FALSE)
  }
  
  # Examples:
  #  1: Position X [cm]
  #  2: Position Y [cm]
  #  ...
  pattern <- "^\\s*([0-9]+)\\s*:\\s*(.*?)\\s*$"
  
  matches <- regmatches(
    header,
    regexec(pattern, header, perl = TRUE)
  )
  matches <- Filter(function(x) length(x) == 3L, matches)
  
  if (!length(matches))
    stop("No numbered column definitions found in the header.",
         call. = FALSE)
  
  indices <- as.integer(vapply(matches, `[`, character(1), 2L))
  labels  <- vapply(matches, `[`, character(1), 3L)
  
  ord <- order(indices)
  indices <- indices[ord]
  labels  <- labels[ord]
  
  if (!identical(indices, seq_along(indices))) {
    stop("Header column numbers must be unique and consecutive from 1.",
         call. = FALSE)
  }
  
  if (any(!nzchar(labels)))
    stop("The header contains an empty column name.", call. = FALSE)
  
  column_names <- labels
  
  if (clean_names) {
    # Example: "Position X [cm]" -> "position_x_cm"
    column_names <- tolower(column_names)
    column_names <- gsub("[^a-z0-9]+", "_", column_names)
    column_names <- gsub("^_+|_+$", "", column_names)
  }
  
  column_names <- make.unique(column_names, sep = "_")
  
  if (file.info(phsp_file)$size == 0) {
    result <- as.data.table(
      setNames(rep(list(numeric(0)), length(column_names)),
               column_names)
    )
  } else {
    result <- fread(
      file = phsp_file,
      header = FALSE,
      sep = "auto",
      nrows = nrows,
      fill = FALSE,
      check.names = FALSE,
      showProgress = show_progress
    )
    
    if (ncol(result) != length(column_names)) {
      stop(
        sprintf(
          "Column mismatch: header defines %d columns; PHSP contains %d.",
          length(column_names), ncol(result)
        ),
        call. = FALSE
      )
    }
    
    setnames(result, column_names)
  }
  
  # Preserve the original header and the column-name mapping.
  setattr(result, "topas_header", header)
  
  setattr(result, "topas_columns", data.table(
    column = indices,
    header_name = labels,
    name = column_names
  ))
  
  return(result)
}


#-------------------------------------------------------------------------------

# Convert PDG Monte Carlo codes to particle names.
#
# USAGE:
#   pdg_to_name(c(11, -11, 22, 2212, 2112, 1000030080))
#   particles[, particle_name := pdg_to_name(PDG)]
#
# ARGUMENTS:
#   pdg:
#     Numeric or character vector of integer PDG codes.
#     Missing values are retained as NA.
#
#   unknown:
#     Value returned for codes absent from the particle database.
#     Default: NA_character_.
#
# RETURNS:
#   Character vector with the same length and order as pdg.
#   Repeated codes are looked up only once per call.
#
# NOTES:
#   Requires reticulate and the Python package particle.
#   Names use Scikit-HEP conventions, rather than Geant4 names.
#   Generator-specific or unlisted codes may return unknown.
#   Keep large codes as numeric or character; do not force them
#   into R's 32-bit integer type.

#' Convert PDG Codes to Scikit-HEP Particle Names
#'
#' Look up unique PDG codes using the Python particle package through reticulate.
#' @param pdg Numeric or character vector of exactly representable integer PDG
#'   codes. Missing codes remain missing.
#' @param unknown Character value returned for unknown codes.
#' @return A character vector in the same order as pdg.
#' @details Requires the optional R package reticulate and the Python package
#'   particle in its selected Python environment. No packages are installed
#'   automatically. Names follow Scikit-HEP conventions, not Geant4 conventions.
#' @export
pdg_to_name <- function(pdg, unknown = NA_character_) {
  
  if (!requireNamespace("reticulate", quietly = TRUE)) {
    stop("Install reticulate: install.packages('reticulate')")
  }
  
  if (length(unknown) != 1L || !is.character(unknown)) {
    stop("unknown must be one character value, possibly NA_character_.")
  }
  
  codes <- suppressWarnings(as.numeric(as.character(pdg)))
  
  invalid <- !is.na(pdg) & (
    is.na(codes) |
      !is.finite(codes) |
      codes != trunc(codes) |
      abs(codes) > 2^53 - 1
  )
  
  if (any(invalid)) {
    stop("PDG codes must be finite, exactly representable integers or NA.")
  }
  
  result <- rep(NA_character_, length(codes))
  
  if (all(is.na(codes))) {
    return(result)
  }
  
  particle <- tryCatch(
    reticulate::import("particle", convert = TRUE),
    error = function(e) {
      stop(
        "Cannot import Python package 'particle'. ",
        "Install it in the Python environment used by reticulate.\n",
        conditionMessage(e),
        call. = FALSE
      )
    }
  )
  
  builtins <- reticulate::import_builtins(convert = TRUE)
  
  unique_codes <- unique(codes[!is.na(codes)])
  
  labels <- vapply(unique_codes, function(code) {
    
    tryCatch(
      as.character(
        particle$Particle$from_pdgid(
          builtins$int(sprintf("%.0f", code))
        )$name
      ),
      error = function(e) unknown
    )
    
  }, character(1))
  
  present <- !is.na(codes)
  result[present] <- labels[match(codes[present], unique_codes)]
  
  result
}

# One-time installation.
#install.packages("reticulate")

# Install into the Python environment used by reticulate.
#reticulate::py_install("particle", pip = TRUE)


#----------------------------------------------------------------

