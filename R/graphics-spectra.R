#' Generate and Plot Particle Energy Spectra
#'
#' Calculates energy spectra from phase-space records, grouped by particle
#' code. Supports statistical weights, automatic binning, independent energy
#' ranges, and filtering of plotted species by record count.
#'
#' @param particles A data.table or data.frame containing phase-space records.
#' @param energy_col Name of the numeric kinetic-energy column.
#'   Default: "Energy [MeV]".
#' @param particle_col Name of the particle-code column.
#'   Default: "Particle Type (in PDG Format)".
#' @param particle_name_col Name of an optional particle-name column.
#'   Default: "particle_name". Missing or blank names fall back to particle
#'   codes. Set to NULL to use codes exclusively.
#' @param weight_col Name of the numeric statistical-weight column.
#'   Default: "Weight". Set to NULL to assign unit weight to every record.
#' @param breaks Either "auto", a positive integer specifying the number of
#'   bins, or a numeric vector of strictly increasing bin edges.
#'   Default: "auto".
#' @param log_bins Logical. If TRUE, automatically generated bins are spaced
#'   uniformly in log-energy and the plot uses a logarithmic energy axis.
#'   Explicit edges are used unchanged. Default: TRUE.
#' @param separate_energy Logical. If TRUE, generate bin edges independently
#'   for each species and allow independent facet energy scales. Requires
#'   facet = TRUE. Explicit bin edges override independent binning.
#'   Default: FALSE.
#' @param normalize Logical. If TRUE, normalize each species spectrum to unit
#'   area over its included energy range. Default: FALSE.
#' @param min_particles Minimum number of unweighted included records required
#'   for a species to appear in the plot. Does not remove species from the
#'   returned tables. Default: 0.
#' @param max_bins Maximum number of automatically selected bins.
#'   Does not limit an explicitly requested bin count. Default: 200.
#' @param energy_unit Energy unit used in axis labels. No unit conversion
#'   is performed. Default: "MeV".
#' @param facet Logical. If TRUE, use a separate panel for each species.
#'   Otherwise, overlay spectra. Default: TRUE.
#'
#' @details
#' Automatic binning uses the Freedman-Diaconis rule on energy, or log-energy
#' when log_bins is TRUE. Bin selection uses unweighted records and is capped
#' by max_bins. Monoenergetic species receive a finite plotting range.
#'
#' Spectra equal the sum of weights in each bin divided by its LINEAR energy
#' width, including for logarithmic bins. With unit weights, this is dN/dE.
#' Normalized spectra integrate to one over the included bins.
#'
#' Records with missing particle codes, nonfinite or negative energy, or
#' nonfinite or nonpositive weight are excluded. Zero-energy records are
#' also excluded when log_bins is TRUE. Records outside explicit bin edges
#' are excluded. Empty bins are retained.
#'
#' Facets and legends are ordered by decreasing unweighted record count
#' after filtering and energy-range selection. Particle codes resolve ties.
#'
#' Grouping always uses particle codes. The first available nonblank name
#' differing from the code is used as its label. Codes are appended when
#' different species share a name.
#'
#' The input is not modified. No normalization to original irradiation
#' histories, scoring area, fluence, or dose is performed.
#'
#' @return A named list containing:
#' \describe{
#'   \item{spectra}{A data.table containing particle codes, labels, bin indices,
#'     energy bounds and midpoints, bin widths, record counts, summed weights,
#'     species totals, differential spectra, and a plotted indicator.}
#'   \item{totals}{Species counts, summed weights, labels, and plotting status,
#'     ordered by decreasing record count.}
#'   \item{binning}{Energy ranges and bin counts for each species.}
#'   \item{breaks}{A named list of bin-edge vectors, indexed by particle code.}
#'   \item{plot}{The ggplot object.}
#' }
#'
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
#' ps <- add_topas_particle_names(ps)
#' result <- particle_spectra(ps$data, log_bins = TRUE, max_bins = 100)
#' result$plot
#' head(result$spectra)
#' result$totals
#' # For cleaned header names, pass energy_col, particle_col and weight_col explicitly.
#' }
#' @export
particle_spectra <- function(
    particles,
    energy_col = "Energy [MeV]",
    particle_col = "Particle Type (in PDG Format)",
    particle_name_col = "particle_name",
    weight_col = "Weight",
    breaks = "auto",
    log_bins = TRUE,
    separate_energy = FALSE,
    normalize = FALSE,
    min_particles = 0,
    max_bins = 200,
    energy_unit = "MeV",
    facet = TRUE
) {
  
  # ------------------------------------------------------------------
  # Validate dependencies and arguments
  # ------------------------------------------------------------------
  
  if (!requireNamespace("data.table", quietly = TRUE) ||
      !requireNamespace("ggplot2", quietly = TRUE)) {
    stop("Install data.table and ggplot2.")
  }
  
  required <- c(energy_col, particle_col, weight_col)
  missing <- setdiff(required, names(particles))
  
  if (length(missing)) {
    stop("Missing columns: ", paste(missing, collapse = ", "))
  }
  
  if (!is.numeric(particles[[energy_col]])) {
    stop("The energy column must be numeric.")
  }
  
  if (length(min_particles) != 1L ||
      !is.numeric(min_particles) ||
      !is.finite(min_particles) ||
      min_particles < 0) {
    stop("min_particles must be a nonnegative number.")
  }
  
  if (length(max_bins) != 1L ||
      !is.numeric(max_bins) ||
      !is.finite(max_bins) ||
      max_bins < 1 ||
      max_bins != floor(max_bins)) {
    stop("max_bins must be a positive integer.")
  }
  
  auto_bins <- identical(breaks, "auto")
  
  if (!auto_bins &&
      (!is.numeric(breaks) ||
       !length(breaks) ||
       any(!is.finite(breaks)))) {
    stop("breaks must be 'auto', a bin count, or numeric bin edges.")
  }
  
  if (!auto_bins && length(breaks) == 1L &&
      (breaks < 1 || breaks != floor(breaks))) {
    stop("The number of bins must be a positive integer.")
  }
  
  if (!auto_bins && length(breaks) > 1L &&
      (any(diff(breaks) <= 0) ||
       (log_bins && any(breaks <= 0)))) {
    stop("Explicit edges must increase and be positive for log bins.")
  }
  
  if (separate_energy && !facet) {
    stop("Use facet = TRUE for separate energy scales.")
  }
  
  # ------------------------------------------------------------------
  # Create a separate working table
  # ------------------------------------------------------------------
  
  weights <- if (is.null(weight_col)) {
    rep(1, nrow(particles))
  } else {
    particles[[weight_col]]
  }
  
  if (!is.numeric(weights)) {
    stop("The weight column must be numeric.")
  }
  
  codes <- as.character(particles[[particle_col]])
  labels <- codes
  
  # Prefer supplied names; retain codes where names are missing or blank.
  if (!is.null(particle_name_col) &&
      particle_name_col %in% names(particles)) {
    
    supplied <- trimws(as.character(particles[[particle_name_col]]))
    use <- !is.na(supplied) & nzchar(supplied)
    labels[use] <- supplied[use]
  }
  
  dt <- data.table::data.table(
    energy = particles[[energy_col]],
    particle = codes,
    label = labels,
    weight = weights
  )
  
  # ------------------------------------------------------------------
  # Filter unsuitable records
  # ------------------------------------------------------------------
  
  valid <- is.finite(dt$energy) &
    dt$energy >= 0 &
    is.finite(dt$weight) &
    dt$weight > 0 &
    !is.na(dt$particle)
  
  # Zero energy cannot be represented on a logarithmic axis.
  if (log_bins) {
    valid <- valid & dt$energy > 0
  }
  
  if (any(!valid)) {
    message(
      "Excluded ", sum(!valid),
      " records with invalid energy, weight or particle code",
      if (log_bins) ", or zero energy." else "."
    )
  }
  
  dt <- dt[valid]
  
  if (!nrow(dt)) {
    stop("No usable records remain.")
  }
  
  # Select one consistent display name for each particle code.
  label_map <- dt[, {
    preferred <- unique(label[label != particle])
    
    .(label = if (length(preferred)) {
      preferred[1L]
    } else {
      particle[1L]
    })
  }, by = particle]
  
  # Distinguish different codes sharing the same display name.
  repeated <- duplicated(label_map$label) |
    duplicated(label_map$label, fromLast = TRUE)
  
  label_map[
    which(repeated),
    label := paste0(label, " [", particle, "]")
  ]
  
  # Guard against any remaining label collisions.
  label_map[, label := make.unique(label, sep = "_")]
  
  # ------------------------------------------------------------------
  # Helper to construct energy-bin edges
  # ------------------------------------------------------------------
  
  make_edges <- function(energy) {
    
    # Explicit edges take precedence over automatic range selection.
    if (!auto_bins && length(breaks) > 1L) {
      return(breaks)
    }
    
    transformed <- if (log_bins) log(energy) else energy
    limits <- range(transformed)
    
    if (limits[1L] == limits[2L]) {
      
      # Give a monoenergetic distribution a finite plotting range.
      centre <- limits[1L]
      
      delta <- if (log_bins) {
        log(1.01)
      } else if (centre > 0) {
        max(centre * 0.01, .Machine$double.eps)
      } else {
        1e-6
      }
      
      limits <- centre + c(-delta, delta)
      
      if (!log_bins) {
        limits[1L] <- max(0, limits[1L])
      }
      
      number <- if (auto_bins) 1L else as.integer(breaks)
      
    } else {
      
      # Automatic bin selection uses the observed, unweighted energies.
      number <- if (auto_bins) {
        min(
          max_bins,
          max(1L, grDevices::nclass.FD(transformed))
        )
      } else {
        as.integer(breaks)
      }
    }
    
    edges <- seq(
      limits[1L],
      limits[2L],
      length.out = number + 1L
    )
    
    if (log_bins) {
      edges <- exp(edges)
    }
    
    # Avoid losing observed endpoints because of numerical rounding.
    edges[1L] <- min(edges[1L], min(energy))
    edges[length(edges)] <- max(edges[length(edges)], max(energy))
    
    edges <- unique(edges)
    
    if (length(edges) < 2L ||
        any(!is.finite(edges)) ||
        any(diff(edges) <= 0) ||
        (log_bins && any(edges <= 0))) {
      stop("Unable to construct valid energy-bin edges.")
    }
    
    edges
  }
  
  # Common bins are calculated once from all usable species.
  common_edges <- if (!separate_energy) {
    make_edges(dt$energy)
  } else {
    NULL
  }
  
  # ------------------------------------------------------------------
  # Calculate each species spectrum
  # ------------------------------------------------------------------
  
  species <- sort(unique(dt$particle))
  
  spectra_list <- vector("list", length(species))
  edges_list <- stats::setNames(
    vector("list", length(species)),
    species
  )
  
  outside <- 0L
  
  for (i in seq_along(species)) {
    
    code <- species[i]
    d <- dt[particle == code]
    
    edges <- if (separate_energy) {
      make_edges(d$energy)
    } else {
      common_edges
    }
    
    edges_list[[i]] <- edges
    
    # Bins are right-closed, with the lowest endpoint also included.
    d[, bin := cut(
      energy,
      breaks = edges,
      labels = FALSE,
      include.lowest = TRUE
    )]
    
    outside <- outside + sum(is.na(d$bin))
    d <- d[!is.na(bin)]
    
    binned <- d[, .(
      count = .N,
      sum_weight = sum(weight)
    ), by = bin]
    
    # Include bins without records.
    binned <- merge(
      data.table::data.table(
        bin = seq_len(length(edges) - 1L)
      ),
      binned,
      by = "bin",
      all.x = TRUE
    )
    
    binned[is.na(count), count := 0L]
    binned[is.na(sum_weight), sum_weight := 0]
    
    binned[, `:=`(
      particle = code,
      energy_low = edges[bin],
      energy_high = edges[bin + 1L],
      n_particles = nrow(d),
      total_weight = sum(d$weight)
    )]
    
    spectra_list[[i]] <- binned
  }
  
  if (outside > 0L) {
    message(
      "Excluded ", outside,
      " records outside explicit bin edges."
    )
  }
  
  spectra <- data.table::rbindlist(spectra_list)
  
  if (sum(spectra$count) == 0) {
    stop("No records fall inside the bin edges.")
  }
  
  spectra <- merge(spectra, label_map, by = "particle")
  
  spectra[, bin_width := energy_high - energy_low]
  
  # Geometric midpoints for logarithmic bins; arithmetic otherwise.
  spectra[, energy_mid := if (log_bins) {
    sqrt(energy_low) * sqrt(energy_high)
  } else {
    energy_low + bin_width / 2
  }]
  
  # Divide by LINEAR energy width, even when bins are logarithmic.
  spectra[, spectrum := sum_weight / bin_width]
  
  if (normalize) {
    spectra[, spectrum := spectrum /
              data.table::fifelse(
                total_weight > 0,
                total_weight,
                NA_real_
              )
    ]
  }
  
  # The threshold affects plotting only.
  spectra[, plotted :=
            n_particles > 0 & n_particles >= min_particles
  ]
  
  data.table::setorder(spectra, particle, bin)
  
  # ------------------------------------------------------------------
  # Summarize species and order facets by decreasing record count
  # ------------------------------------------------------------------
  
  totals <- unique(spectra[, .(
    particle,
    label,
    n_particles,
    total_weight,
    plotted
  )])
  
  binning <- spectra[, .(
    n_bins = .N,
    energy_min = min(energy_low),
    energy_max = max(energy_high)
  ), by = .(particle, label)]
  
  facet_order <- totals[
    order(-n_particles, particle),
    as.character(label)
  ]
  
  spectra[, label := factor(label, levels = facet_order)]
  totals[, label := factor(label, levels = facet_order)]
  binning[, label := factor(label, levels = facet_order)]
  
  data.table::setorder(totals, -n_particles, particle)
  data.table::setorder(binning, label)
  
  plot_data <- spectra[plotted == TRUE]
  
  if (!nrow(plot_data)) {
    warning("No species meet min_particles; the plot is empty.")
  }
  
  # ------------------------------------------------------------------
  # Build the plot
  # ------------------------------------------------------------------
  
  y_label <- if (normalize) {
    paste0("Probability density [", energy_unit, "^-1]")
  } else if (is.null(weight_col)) {
    paste0("dN/dE [", energy_unit, "^-1]")
  } else {
    paste0("d(sum of weights)/dE [", energy_unit, "^-1]")
  }
  
  plot <- ggplot2::ggplot(
    plot_data,
    ggplot2::aes(
      x = energy_mid,
      y = spectrum,
      colour = label,
      group = particle
    )
  ) +
    ggplot2::geom_line(linewidth = 0.7) +
    ggplot2::geom_point(size = 0.8) +
    ggplot2::labs(
      x = paste0("Kinetic energy [", energy_unit, "]"),
      y = y_label,
      colour = "Particle"
    ) +
    ggplot2::theme_bw()
  
  if (log_bins) {
    plot <- plot + ggplot2::scale_x_log10()
  }
  
  if (facet && nrow(plot_data)) {
    plot <- plot +
      ggplot2::facet_wrap(
        ~label,
        scales = if (separate_energy) "free" else "free_y"
      ) +
      ggplot2::theme(legend.position = "none")
  }
  
  # ------------------------------------------------------------------
  # Return data, bin definitions, and plot
  # ------------------------------------------------------------------
  
  list(
    spectra = spectra,
    totals = totals,
    binning = binning,
    breaks = edges_list,
    plot = plot
  )
}


#-------------------------------------------------------------------------------

#' Compare Existing Particle Energy Spectra Without Rebinning
#'
#' Combines outputs from particle_spectra(), matching particles by code while
#' retaining each dataset's original energy bins.
#'
#' @param results Named list of outputs from particle_spectra().
#'   List names identify the datasets.
#' @param normalize NULL preserves the existing spectrum values and checks
#'   their normalization for consistency. FALSE recalculates differential
#'   weighted spectra. TRUE recalculates unit-area spectra per species
#'   and dataset.
#' @param particles Optional vector of particle codes to include.
#' @param min_particles Minimum included unweighted record count.
#'   A species is plotted if at least one dataset meets this threshold.
#' @param log_energy Use a logarithmic energy axis.
#' @param separate_energy Allow independent energy ranges between facets.
#' @param facet_ncol Number of facet columns.
#' @param y_transform "linear", "pseudo_log", "sqrt", or "log10".
#' @param y_sigma Positive transition parameter for pseudo-log scaling.
#' @param y_breaks Optional numeric breaks or a break-generating function.
#' @param math_y_ticks Use mathematical power-of-ten labels for pseudo-log
#'   and log10 y-axes.
#' @param energy_unit Energy unit for default labels; no conversion.
#' @param x_label,y_label Optional axis labels, including expression().
#' @param title,subtitle,caption Optional annotations, including expression().
#' @param legend_title Legend title, including expression().
#'
#' @details
#' No rebinning or interpolation is performed. Lines connect the original
#' bin midpoints. Energy units, statistical-weight definitions, and exposure
#' normalization must be compatible between datasets.
#'
#' With normalize = NULL, the function checks each nonempty species against
#' the weighted and unit-area definitions. Ambiguous cases, such as a total
#' weight of one, are compatible with either definition.
#'
#' Facets are ordered by decreasing total unweighted record count across
#' datasets. The plotting threshold does not remove returned data.
#'
#' @return A list containing spectra, totals, normalization, and plot.
#' @seealso \link{ROpenTOPAS-tutorials}; \link{read_topas_scorer}, \link{plot_topas_scorer}.
#'   See \code{vignette("phase-space-analysis", package = "ROpenTOPAS")} for a worked tutorial.
#' @examples
#' \dontrun{
#' output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
#' ps <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
#' ps_other <- read_topas_scorer("/path/to/second-standard-run/ASCIIOutput.header")
#' results <- list(Run_A = particle_spectra(ps$data),
#'                 Run_B = particle_spectra(ps_other$data))
#' comparison <- compare_particle_spectra(results, normalize = FALSE,
#'                                       facet_ncol = 1, log_energy = FALSE,
#'                                       y_transform = "pseudo_log")
#' comparison$plot
#' # particles = c(2212, 2112) selects proton/neutron facets when present.
#' # normalize = TRUE compares unit-area shapes, not yields per primary.
#' }
#' @export
compare_particle_spectra <- function(
    results,
    normalize = NULL,
    particles = NULL,
    min_particles = 0,
    log_energy = TRUE,
    separate_energy = TRUE,
    facet_ncol = NULL,
    y_transform = c("linear", "pseudo_log", "sqrt", "log10"),
    y_sigma = 1,
    y_breaks = NULL,
    math_y_ticks = TRUE,
    energy_unit = "MeV",
    x_label = NULL,
    y_label = NULL,
    title = NULL,
    subtitle = NULL,
    caption = NULL,
    legend_title = "Simulation"
) {
  # ---------------------------------------------------------------
  # Validate inputs
  # ---------------------------------------------------------------
  
  packages <- c("data.table", "ggplot2", "scales")
  available <- vapply(
    packages, requireNamespace, logical(1), quietly = TRUE
  )
  
  if (!all(available))
    stop("Install: ", paste(packages[!available], collapse = ", "))
  
  if (!is.list(results) || length(results) < 2L)
    stop("Provide at least two particle_spectra() outputs.")
  
  if (!is.null(normalize) &&
      (!is.logical(normalize) || length(normalize) != 1L ||
       is.na(normalize)))
    stop("normalize must be NULL, FALSE, or TRUE.")
  
  if (!is.numeric(min_particles) || length(min_particles) != 1L ||
      !is.finite(min_particles) || min_particles < 0)
    stop("min_particles must be nonnegative.")
  
  if (!is.numeric(y_sigma) || length(y_sigma) != 1L ||
      !is.finite(y_sigma) || y_sigma <= 0)
    stop("y_sigma must be positive.")
  
  y_transform <- match.arg(y_transform)
  
  dataset_names <- names(results)
  
  if (is.null(dataset_names))
    dataset_names <- rep("", length(results))
  
  blank <- is.na(dataset_names) | !nzchar(dataset_names)
  dataset_names[blank] <- paste0("Simulation_", which(blank))
  dataset_names <- make.unique(dataset_names)
  
  required <- c(
    "particle", "label", "energy_mid", "bin_width",
    "count", "sum_weight", "spectrum"
  )
  
  # Copy only the necessary columns; original outputs remain unchanged.
  tables <- lapply(seq_along(results), function(i) {
    source <- results[[i]]$spectra
    
    if (is.null(source))
      stop("Missing spectra table in ", dataset_names[i])
    
    missing <- setdiff(required, names(source))
    
    if (length(missing))
      stop(
        dataset_names[i], " is missing: ",
        paste(missing, collapse = ", ")
      )
    
    d <- data.table::copy(data.table::as.data.table(source))
    d <- d[, required, with = FALSE]
    
    d[, `:=`(
      dataset = dataset_names[i],
      particle = as.character(particle),
      label = as.character(label)
    )]
    
    if (any(!is.finite(d$energy_mid)) ||
        any(!is.finite(d$bin_width)) ||
        any(d$bin_width <= 0) ||
        any(!is.finite(d$count)) ||
        any(d$count < 0) ||
        any(!is.finite(d$sum_weight)) ||
        any(d$sum_weight < 0))
      stop("Invalid histogram values in ", dataset_names[i])
    
    d
  })
  
  spectra <- data.table::rbindlist(tables)
  
  if (!is.null(particles))
    spectra <- spectra[particle %in% as.character(particles)]
  
  if (!nrow(spectra))
    stop("No matching particles.")
  
  # ---------------------------------------------------------------
  # Check or harmonize normalization, without changing bins
  # ---------------------------------------------------------------
  
  spectra[, total_weight := sum(sum_weight),
          by = .(dataset, particle)]
  
  if (is.null(normalize)) {
    checks <- spectra[total_weight > 0, {
      weighted <- sum_weight / bin_width
      density <- weighted / total_weight[1L]
      
      .(
        weighted_ok = isTRUE(all.equal(
          spectrum, weighted, tolerance = 1e-8
        )),
        normalized_ok = isTRUE(all.equal(
          spectrum, density, tolerance = 1e-8
        ))
      )
    }, by = .(dataset, particle)]
    
    weighted_ok <- nrow(checks) > 0 && all(checks$weighted_ok)
    normalized_ok <- nrow(checks) > 0 && all(checks$normalized_ok)
    
    if (!weighted_ok && !normalized_ok) {
      stop(
        "Inputs have inconsistent or unrecognized normalization. ",
        "Choose normalize = FALSE or TRUE to harmonize them."
      )
    }
    
    normalization <- if (weighted_ok) "weighted" else "unit_area"
    
  } else {
    spectra[, spectrum := sum_weight / bin_width]
    
    if (normalize) {
      spectra[, spectrum := spectrum /
                data.table::fifelse(total_weight > 0, total_weight, NA_real_)]
    }
    
    normalization <- if (normalize) "unit_area" else "weighted"
  }
  
  # ---------------------------------------------------------------
  # Harmonize labels and order species by record count
  # ---------------------------------------------------------------
  
  label_map <- spectra[, {
    preferred <- unique(label[
      !is.na(label) & nzchar(label) & label != particle
    ])
    
    .(display_label = if (length(preferred)) {
      preferred[1L]
    } else {
      particle[1L]
    })
  }, by = particle]
  
  repeated <- duplicated(label_map$display_label) |
    duplicated(label_map$display_label, fromLast = TRUE)
  
  label_map[
    which(repeated),
    display_label := paste0(display_label, " [", particle, "]")
  ]
  label_map[, display_label := make.unique(display_label)]
  
  spectra[, label := NULL]
  spectra <- merge(spectra, label_map, by = "particle")
  data.table::setnames(spectra, "display_label", "label")
  
  totals <- spectra[, .(
    n_particles = sum(count),
    total_weight = sum(sum_weight)
  ), by = .(dataset, particle, label)]
  
  ordering <- totals[, .(
    total_records = sum(n_particles),
    plotted = any(n_particles > 0 & n_particles >= min_particles)
  ), by = .(particle, label)]
  
  data.table::setorder(ordering, -total_records, particle)
  
  spectra <- merge(
    spectra, ordering[, .(particle, plotted)], by = "particle"
  )
  totals <- merge(
    totals, ordering[, .(particle, plotted)], by = "particle"
  )
  
  label_levels <- ordering$label
  
  spectra[, label := factor(label, levels = label_levels)]
  totals[, label := factor(label, levels = label_levels)]
  spectra[, dataset := factor(dataset, levels = dataset_names)]
  totals[, dataset := factor(dataset, levels = dataset_names)]
  
  data.table::setorder(spectra, label, dataset, energy_mid)
  data.table::setorder(totals, label, dataset)
  
  # Retain returned data even when a species is excluded from the plot.
  plot_data <- spectra[plotted == TRUE]
  
  if (!nrow(plot_data))
    stop("No species meet min_particles.")
  
  if (log_energy) {
    plot_data <- plot_data[energy_mid > 0]
    
    if (!nrow(plot_data))
      stop("No positive energy midpoints are available.")
  }
  
  if (y_transform == "log10")
    plot_data[spectrum <= 0, spectrum := NA_real_]
  
  # ---------------------------------------------------------------
  # Labels and axis formatting
  # ---------------------------------------------------------------
  
  if (is.null(x_label))
    x_label <- paste0("Kinetic energy [", energy_unit, "]")
  
  if (is.null(y_label)) {
    y_label <- if (normalization == "unit_area") {
      paste0("Probability density [", energy_unit, "^-1]")
    } else {
      paste0("d(sum of weights)/dE [", energy_unit, "^-1]")
    }
  }
  
  transformation <- switch(
    y_transform,
    linear = "identity",
    pseudo_log = scales::pseudo_log_trans(base = 10, sigma = y_sigma),
    sqrt = "sqrt",
    log10 = "log10"
  )
  
  logarithmic_y <- y_transform %in% c("pseudo_log", "log10")
  
  if (is.null(y_breaks)) {
    if (logarithmic_y) {
      include_zero <- y_transform == "pseudo_log"
      
      y_breaks <- function(limits) {
        limits <- limits[is.finite(limits)]
        
        if (!length(limits))
          return(numeric())
        
        upper <- max(limits)
        
        ticks <- if (upper >= 1) {
          10^seq.int(0L, floor(log10(upper)))
        } else {
          numeric()
        }
        
        if (include_zero)
          ticks <- c(0, ticks)
        
        ticks[ticks >= min(limits) & ticks <= max(limits)]
      }
    } else {
      y_breaks <- ggplot2::waiver()
    }
  }
  
  tick_labels <- if (math_y_ticks && logarithmic_y) {
    function(x) {
      parse(text = vapply(x, function(v) {
        if (!is.finite(v)) {
          "NA"
        } else if (v == 0) {
          "0"
        } else if (v == 1) {
          "1"
        } else if (v > 0 &&
                   abs(log10(v) - round(log10(v))) < 1e-8) {
          paste0("10^", round(log10(v)))
        } else {
          format(v, scientific = FALSE, trim = TRUE)
        }
      }, character(1)))
    }
  } else {
    scales::label_number()
  }
  
  # Each dataset retains its original energy midpoints and bin widths.
  plot <- ggplot2::ggplot(
    plot_data,
    ggplot2::aes(
      x = energy_mid,
      y = spectrum,
      colour = dataset,
      group = dataset
    )
  ) +
    ggplot2::geom_line(linewidth = 0.7, na.rm = TRUE) +
    ggplot2::facet_wrap(
      ~label,
      ncol = facet_ncol,
      scales = if (separate_energy) "free" else "free_y"
    ) +
    ggplot2::scale_y_continuous(
      trans = transformation,
      breaks = y_breaks,
      labels = tick_labels,
      minor_breaks = NULL
    ) +
    ggplot2::labs(
      x = x_label,
      y = y_label,
      title = title,
      subtitle = subtitle,
      caption = caption,
      colour = legend_title
    ) +
    ggplot2::theme_bw()
  
  if (log_energy)
    plot <- plot + ggplot2::scale_x_log10()
  
  list(
    spectra = spectra,
    totals = totals,
    normalization = normalization,
    plot = plot
  )
}

# ------------------------------------------------------------------------------
