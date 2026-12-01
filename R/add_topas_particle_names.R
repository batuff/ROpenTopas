#' Add Particle Names to a TOPAS Phase-Space Scorer
#'
#' Add readable particle labels to a loaded phase-space scorer.
#' The default lookup uses the package's built-in PDG dictionary, without Python.
#' @param scorer A topas_scorer with loaded phase-space data.
#' @param pdg_col PDG column name, or NULL to use the header metadata and then
#'   standard original/cleaned column names.
#' @param name_col Name of the added column; default particle_name is used
#'   automatically by plot_topas_scorer().
#' @param lookup Either builtin or scikit_hep. The latter requires reticulate
#'   and the Python particle package configured for pdg_to_name().
#' @param overwrite Allow replacing an existing derived label column.
#' @param by_reference If TRUE, modify scorer$data directly, including any
#'   other objects sharing that data.table. Default FALSE returns a copied table.
#' @return A topas_scorer with the added label column. Its data.table is copied
#'   unless by_reference = TRUE. Assignment is optional in by-reference mode.
#'   Unknown codes are labelled PDG followed by the code. Missing codes remain NA.
#' @details With the default by_reference = FALSE, the input scorer is unchanged.
#'   PDG codes, record order, units and header metadata are unchanged in both modes.
#'   Metadata supports both original and cleaned column names.
#'   Ambiguous PDG columns require an explicit pdg_col.
#'   The label column is for analysis, not a native TOPAS PHSP field. Save the
#'   enriched scorer as RDS; use the original scorer for native PHSP export.
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
#' named_ps <- add_topas_particle_names(ps)
#' unique(named_ps$data$particle_name)
#' plot(named_ps)
#' # A deliberate in-place change; aliases of ps$data also see the column:
#' add_topas_particle_names(ps, by_reference = TRUE)
#' write_topas_scorer(named_ps, tempfile(fileext = ".rds"))
#' }
#' @export
add_topas_particle_names <- function(scorer, pdg_col = NULL,
    name_col = "particle_name", lookup = c("builtin", "scikit_hep"),
    overwrite = FALSE, by_reference = FALSE) {
  if (!inherits(scorer, "topas_scorer") ||
      !identical(scorer$kind, "phase_space"))
    stop("scorer must be a phase-space topas_scorer.", call. = FALSE)
  if (is.null(scorer$data))
    stop("Load scorer data before adding particle names (read = TRUE).", call. = FALSE)
  if (!data.table::is.data.table(scorer$data))
    stop("scorer$data must be a data.table.", call. = FALSE)
  if (!is.logical(overwrite) || length(overwrite) != 1L || is.na(overwrite))
    stop("overwrite must be one nonmissing logical value.", call. = FALSE)
  if (!is.logical(by_reference) || length(by_reference) != 1L ||
      is.na(by_reference))
    stop("by_reference must be one nonmissing logical value.", call. = FALSE)
  lookup <- match.arg(lookup)
  valid_name <- function(x) is.character(x) && length(x) == 1L &&
    !is.na(x) && nzchar(trimws(x))
  if (!valid_name(name_col))
    stop("name_col must be one nonempty column name.", call. = FALSE)

  d <- scorer$data
  columns <- attr(d, "topas_columns")
  has_map <- is.data.frame(columns) &&
    all(c("name", "header_name") %in% names(columns))
  if (is.null(pdg_col)) {
    candidates <- if (has_map) as.character(columns$name[
      which(columns$header_name == "Particle Type (in PDG Format)")]) else character()
    candidates <- intersect(candidates, names(d))
    if (!length(candidates)) candidates <- intersect(c(
      "Particle Type (in PDG Format)", "particle_type_in_pdg_format", "PDG", "pdg"
    ), names(d))
    if (length(candidates) != 1L)
      stop("Cannot uniquely identify the PDG column; specify pdg_col.", call. = FALSE)
    pdg_col <- candidates[[1L]]
  }
  if (!valid_name(pdg_col) || !pdg_col %in% names(d))
    stop("pdg_col must name an existing column.", call. = FALSE)
  original_columns <- if (has_map) as.character(columns$name) else pdg_col
  if (name_col %in% c(pdg_col, original_columns))
    stop("name_col must not replace an original phase-space column.", call. = FALSE)
  if (name_col %in% names(d) && !overwrite)
    stop("Label column already exists; use overwrite = TRUE to replace it.",
         call. = FALSE)

  # Convert numeric or character codes without narrowing nuclear IDs to integers.
  raw_codes <- d[[pdg_col]]
  if (!(is.numeric(raw_codes) || is.character(raw_codes) || is.factor(raw_codes)))
    stop("The PDG column must contain numeric or character codes.", call. = FALSE)
  codes <- suppressWarnings(as.numeric(as.character(raw_codes)))
  invalid <- !is.na(raw_codes) & (is.na(codes) | !is.finite(codes) |
    codes != trunc(codes) | abs(codes) > 2^53 - 1)
  if (any(invalid))
    stop("PDG codes must be finite, exactly representable integers or NA.", call. = FALSE)

  # Look up each species once, even for large phase-space tables.
  unique_codes <- unique(codes[!is.na(codes)])
  keys <- sprintf("%.0f", unique_codes)
  labels <- if (lookup == "builtin") {
    unname(pdg_to_particle[keys])
  } else {
    pdg_to_name(unique_codes)
  }
  unknown <- is.na(labels) | !nzchar(labels)
  labels[unknown] <- paste("PDG", keys[unknown])
  particle_names <- labels[match(codes, unique_codes)]

  # Sharing d is intentional only when explicitly requested by the caller.
  result <- scorer
  result$data <- if (by_reference) d else data.table::copy(d)
  data.table::set(result$data, j = name_col, value = particle_names)
  result
}
