#' Plot a TOPAS Simulation Object
#' @param x A topas_simulation.
#' @param ... Arguments for plot_topas_simulation().
#' @return A plotly widget.
#' @method plot topas_simulation
#' @seealso \link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
#'   See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR")
#' sim <- read_topas_simulation(
#'   file.path(examples_dir, "Scoring", "DepthDose.txt"), include_base = "file"
#' )
#' plot(sim, components = "Phantom", show_sources = FALSE)
#' }
#' @export
plot.topas_simulation <- function(x, ...) plot_topas_simulation(x, ...)

.topas_scorer_plot_data <- function(scorer, report) {
  d <- scorer$data
  map <- attr(d, "topas_column_map")
  bins <- attr(d, "topas_bin_map")
  if (is.null(map) || is.null(bins)) stop("Cartesian scorer bin/report metadata are required.")
  reports <- unique(map$report)
  if (is.null(report)) {
    preference <- match(c("sum", "mean"), tolower(reports))
    preference <- preference[!is.na(preference)]
    report <- reports[if (length(preference)) preference[1L] else 1L]
  }
  if (!is.character(report) || length(report) != 1L || is.na(report)) stop("report must name one statistic.")
  at <- match(tolower(report), tolower(reports))
  if (is.na(at)) stop("Report not present: ", report)
  report <- reports[at]
  selected_rows <- which(map$report == report)
  selected <- map[selected_rows]
  coordinates <- intersect(c("voxel_id", "ix", "iy", "iz", "x_local", "y_local", "z_local"), names(d))
  if (all(selected$column %in% names(d))) {
    pieces <- lapply(seq_len(nrow(selected)), function(i) {
      piece <- data.table::copy(d[, coordinates, with = FALSE])
      data.table::set(piece, j = "value", value = d[[selected$column[i]]])
      bin_row <- match(selected$extra_id[i], bins$extra_id)
      bin <- bins[bin_row]
      for (field in names(bin)) data.table::set(piece, j = field, value = rep(bin[[field]], nrow(piece)))
      piece
    })
    result <- data.table::rbindlist(pieces)
  } else {
    if (!all(c(report, "extra_id") %in% names(d))) stop("Scorer data do not match their report metadata.")
    extra <- setdiff(names(bins), c("selected", "extra_id"))
    result <- data.table::copy(d[, unique(c(coordinates, "extra_id", extra)), with = FALSE])
    data.table::set(result, j = "value", value = d[[report]])
  }
  list(data = result, report = report)
}

.topas_phsp_plot_arguments <- function(scorer, dots) {
  d <- scorer$data
  columns <- attr(d, "topas_columns")
  column_name <- function(label, required = TRUE) {
    match_name <- if (!is.null(columns)) columns$name[match(label, columns$header_name)] else
      if (label %in% names(d)) label else NA_character_
    if (length(match_name) != 1L || is.na(match_name)) {
      if (required) stop("Cannot identify PHSP column: ", label, ". Supply explicit column options.")
      return(NULL)
    }
    match_name
  }
  defaults <- list(particles = d)
  if (!"energy_col" %in% names(dots)) defaults$energy_col <- column_name("Energy [MeV]")
  if (!"particle_col" %in% names(dots)) defaults$particle_col <- column_name("Particle Type (in PDG Format)")
  if (!"weight_col" %in% names(dots)) defaults["weight_col"] <- list(column_name("Weight", required = FALSE))
  if ("particles" %in% names(dots)) stop("The scorer object supplies particles; do not override it.")
  utils::modifyList(defaults, dots, keep.null = TRUE)
}

#' Plot a TOPAS Scorer According to Its Data
#'
#' Display a spatial profile, Cartesian slice, or energy spectrum without silently
#' combining voxels or reported statistical quantities.
#' @param scorer A topas_scorer with loaded data.
#' @param type Auto-select, profile, slice, or spectrum.
#' @param report Binned scorer statistic; defaults to Sum, then Mean, then the first report.
#' @param axis Profile axis or slice normal, x/y/z; NULL chooses from the grid dimensions.
#' @param at Named list of spatial indices ix/iy/iz or energy_bin/time_bin selections.
#' @param log_energy Use a logarithmic energy axis for an energy-binned scorer.
#' @param ... For phase space, options for particle_spectra(). Binned plots are customized
#'   using the returned ggplot rather than additional arguments.
#' @return A ggplot. For phase space this is the existing weighted particle-spectrum plot.
#' @details Cartesian plots use component-local coordinates. A 3D slice defaults
#'   to a central plane and identifies its index. Profiles require selections for
#'   other varying spatial dimensions. Spatially resolved energy spectra require
#'   one selected voxel. No sum or average is performed implicitly. Underflow and
#'   overflow bins have no finite energy centre and are omitted from spectra.
#' @seealso \link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
#'   See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
#' reports <- unique(attr(dose$data, "topas_column_map")$report)
#' plot_topas_scorer(dose, type = "profile", axis = "z", report = reports[[1L]])
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
#' plot_topas_scorer(ps, log_bins = TRUE)
#' }
#' @export
plot_topas_scorer <- function(scorer, type = c("auto", "profile", "slice", "spectrum"),
  report = NULL, axis = NULL, at = list(), log_energy = FALSE, ...) {
  if (!inherits(scorer, "topas_scorer") || is.null(scorer$data)) stop("Load scorer data before plotting.")
  type <- match.arg(type)
  .topas_flag(log_energy, "log_energy")
  dots <- list(...)
  if (scorer$kind == "phase_space") {
    if (!type %in% c("auto", "spectrum")) stop("This PHSP plot currently supports energy spectra.")
    if (length(at) || !is.null(axis) || !is.null(report)) stop("PHSP spectra use column/bin options through ..., not Cartesian selections.")
    if (!missing(log_energy) && !"log_bins" %in% names(dots)) dots$log_bins <- log_energy
    return(do.call(particle_spectra, .topas_phsp_plot_arguments(scorer, dots))$plot)
  }
  if (scorer$kind != "binned") stop("No plot method is available for this scorer kind.")
  if (!requireNamespace("ggplot2", quietly = TRUE)) stop("Install ggplot2 to plot scorer data.")
  if (length(dots)) stop("For binned data, customize the returned ggplot with additional layers/themes.")
  if (!is.list(at) || (length(at) && (is.null(names(at)) || anyDuplicated(names(at)) ||
      any(!names(at) %in% c("ix", "iy", "iz", "energy_bin", "time_bin")))))
    stop("at must be a named list of spatial or energy/time bin indices.")
  prepared <- .topas_scorer_plot_data(scorer, report)
  d <- prepared$data
  report <- prepared$report
  for (field in names(at)) {
    selection <- at[[field]]
    if (!field %in% names(d) || !is.numeric(selection) || length(selection) != 1L ||
        !is.finite(selection) || selection != floor(selection)) stop("Invalid selection: ", field)
    d <- d[d[[field]] == selection]
  }
  if (!nrow(d)) stop("The selected scorer data are empty.")
  grid <- attr(scorer$data, "topas_grid")
  dimensions <- stats::setNames(grid$n_bins, grid$axis)
  varying <- names(dimensions)[dimensions > 1L]
  if (type == "auto") {
    type <- if ("energy_mid" %in% names(d) && !length(varying)) "spectrum" else
      if (length(varying) >= 2L) "slice" else "profile"
  }
  for (extra in c("energy", "time")) {
    field <- paste0(extra, "_bin")
    kind <- paste0(extra, "_kind")
    if (!field %in% names(d)) next
    if (extra == "energy" && type == "spectrum") next
    if (!field %in% names(at) && kind %in% names(d)) d <- d[d[[kind]] == "regular"]
    if (length(unique(d[[field]])) > 1L)
      stop("Choose one ", field, " with at; bins are not combined automatically.")
  }
  if (!nrow(d)) stop("No regular bins remain after selection.")
  score_unit <- attr(scorer$data, "topas_quantity")$unit
  statistic <- gsub("[^a-z]", "", tolower(report))
  if (statistic %in% c("histories", "countinbin", "relativestandarddeviation", "relativestandarderror"))
    score_unit <- ""
  if (statistic %in% c("variance", "secondmoment") && length(score_unit) && nzchar(score_unit))
    score_unit <- paste0("(", score_unit, ")^2")
  score_label <- paste0(report, if (length(score_unit) && nzchar(score_unit)) paste0(" [", score_unit, "]") else "")
  length_unit <- attr(scorer$data, "coordinate_unit")
  title <- paste(scorer$name, scorer$quantity, sep = ": ")
  if (type == "spectrum") {
    if (!"energy_mid" %in% names(d)) stop("This scorer has no energy-bin centres.")
    if (nrow(unique(d[, c("ix", "iy", "iz"), with = FALSE])) != 1L)
      stop("Select one voxel with at = list(ix = ..., iy = ..., iz = ...).")
    finite <- is.finite(d$energy_mid)
    if (log_energy) finite <- finite & d$energy_mid > 0
    d <- d[finite]
    if (!nrow(d)) stop("No finite energy centres remain.")
    if (anyDuplicated(d$energy_mid)) stop("Select other varying bins before plotting this spectrum.")
    data.table::setorderv(d, "energy_mid")
    p <- ggplot2::ggplot(d, ggplot2::aes(x = energy_mid, y = value)) +
      ggplot2::geom_line() + ggplot2::geom_point() +
      ggplot2::labs(x = paste0("Energy [", attr(scorer$data, "energy_unit"), "]"), y = score_label,
                    title = title, subtitle = "Reported bin values; no energy-width normalization applied")
    if (log_energy) p <- p + ggplot2::scale_x_log10()
    return(p + ggplot2::theme_bw())
  }
  if (is.null(axis)) {
    axis <- if (type == "profile") { if (length(varying)) varying[1L] else "z" } else
      if (length(varying) == 2L) setdiff(c("x", "y", "z"), varying) else "z"
  }
  if (!is.character(axis) || length(axis) != 1L || !axis %in% c("x", "y", "z")) stop("axis must be x, y or z.")
  if (type == "profile") {
    other <- paste0("i", setdiff(c("x", "y", "z"), axis))
    if (nrow(unique(d[, other, with = FALSE])) != 1L)
      stop("Select a line with at; other spatial cells are not summed or averaged.")
    field <- paste0(axis, "_local")
    if (anyDuplicated(d[[field]])) stop("Select remaining bins before plotting a profile.")
    d$position <- d[[field]]
    data.table::setorderv(d, "position")
    return(ggplot2::ggplot(d, ggplot2::aes(x = position, y = value)) +
      ggplot2::geom_line() + ggplot2::geom_point() + ggplot2::theme_bw() +
      ggplot2::labs(x = paste0(axis, " [", length_unit, "]"), y = score_label, title = title))
  }
  normal <- paste0("i", axis)
  if (length(unique(d[[normal]])) > 1L && !normal %in% names(at)) {
    centre <- floor((dimensions[[axis]] - 1) / 2)
    d <- d[d[[normal]] == centre]
  }
  if (!nrow(d) || length(unique(d[[normal]])) != 1L) stop("Choose one valid slice index with at.")
  plane <- setdiff(c("x", "y", "z"), axis)
  d$horizontal <- d[[paste0(plane[1L], "_local")]]
  d$vertical <- d[[paste0(plane[2L], "_local")]]
  if (anyDuplicated(d[, c("horizontal", "vertical"), with = FALSE])) stop("Select remaining energy/time bins before plotting a slice.")
  widths <- stats::setNames(grid$bin_width, grid$axis)
  ggplot2::ggplot(d, ggplot2::aes(x = horizontal, y = vertical, fill = value)) +
    ggplot2::geom_tile(width = widths[[plane[1L]]], height = widths[[plane[2L]]]) +
    ggplot2::coord_equal() + ggplot2::theme_bw() +
    ggplot2::labs(x = paste0(plane[1L], " [", length_unit, "]"),
      y = paste0(plane[2L], " [", length_unit, "]"), fill = score_label, title = title,
      subtitle = paste0("Local slice: ", normal, " = ", unique(d[[normal]])))
}

#' Plot a TOPAS Scorer Object
#' @param x A topas_scorer with loaded data.
#' @param ... Arguments for plot_topas_scorer().
#' @return A ggplot.
#' @method plot topas_scorer
#' @seealso \link{ROpenTOPAS-tutorials}; \link{plot_topas_simulation}, \link{read_topas_scorer}.
#'   See \code{vignette("scorers-and-geometry", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
#' plot(dose, type = "profile", axis = "z")
#' }
#' @export
plot.topas_scorer <- function(x, ...) plot_topas_scorer(x, ...)
