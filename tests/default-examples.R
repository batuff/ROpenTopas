# Validate only the actual standard OpenTOPAS example inputs supplied by the
# local distribution. No uploaded simulation files or surrogate fixtures are used.
(function() {
  examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR", unset = "")
  if (!nzchar(examples_dir)) {
    message("SKIP: set OPENTOPAS_EXAMPLES_DIR to run the standard OpenTOPAS example checks.")
    return(invisible(NULL))
  }
  examples_dir <- normalizePath(examples_dir, winslash = "/", mustWork = TRUE)
  if (dir.exists(file.path(examples_dir, "examples", "Basic")))
    examples_dir <- file.path(examples_dir, "examples")
  if (!dir.exists(examples_dir)) stop("OPENTOPAS_EXAMPLES_DIR must be a directory.")
  library(ROpenTOPAS)
  cases <- c(
    "Basic/AllParameterForms.txt",
    "Basic/BatchJob1.txt",
    "Basic/Emittance_Gaussian.txt",
    "Patient/PatientInIEC_2.txt",
    "Patient/PatientInIEC_2_time_feature.txt",
    "PhaseSpace/WriteASCII.txt",
    "Scoring/DepthDose.txt",
    "Scoring/EnergyDivisions.txt",
    "Scoring/SparsifyAndSingleIndex.txt"
  )
  files <- file.path(examples_dir, cases)
  absent <- cases[!file.exists(files)]
  if (length(absent)) stop("Standard example files are missing:\n", paste(absent, collapse = "\n"))
  near <- function(a, b) isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = 1e-10))
  results <- vector("list", length(cases))
  names(results) <- cases
  scratch <- tempfile("ROpenTOPAS-default-examples-")
  dir.create(scratch)
  on.exit(unlink(scratch, recursive = TRUE), add = TRUE)
  expected_error <- function(expression) {
    error <- tryCatch({force(expression); NULL}, error = identity)
    stopifnot(inherits(error, "error"))
  }
  for (i in seq_along(cases)) {
    # Distribution examples use their companion parameter files in the same
    # example family. This mode is explicit; there is no fallback path search.
    source_checksums <- tools::md5sum(files[i])
    sim <- read_topas_simulation(files[i], include_base = "file", strict = TRUE)
    stopifnot(inherits(sim, "topas_simulation"), nrow(sim$parameters) > 0L,
              isTRUE(sim$metadata$complete_file_inventory), all(sim$includes$exists))
    stopifnot(!inherits(sim, "topas_input"),
              any(grepl("TOPAS simulation:", capture.output(print(sim)), fixed = TRUE)))
    get_value <- function(name, raw = FALSE) get_topas_parameter(sim, name, raw = raw)
    declared_scorers <- get_topas_scorers(sim)
    stopifnot(all(vapply(declared_scorers, inherits, logical(1), what = "topas_scorer")))
    stopifnot(all(vapply(declared_scorers, function(scorer) is.null(scorer$data), logical(1))))
    if (cases[i] == "Basic/AllParameterForms.txt") {
      stopifnot(isTRUE(get_value("A_BooleanTrue")))
      stopifnot(identical(get_value("A_IntegerVector1"), c(1L, 1L, 1L)))
      stopifnot(near(get_value("A_DoubleFromValue"), 10))
      stopifnot(near(get_value("A_DoubleFromDouble"), 10))
      literal_copy <- create_topas_simulation(list(
        "A_BooleanTrue" = get_value("A_BooleanTrue"),
        "A_IntegerVector1" = get_value("A_IntegerVector1"),
        "A_DoubleFromValue" = list(type = "d", value = get_value("A_DoubleFromValue"), unit = "m"),
        "A_StringTen" = list(type = "s", raw = get_value("A_StringTen", raw = TRUE))
      ), working_directory = dirname(files[i]))
      stopifnot(isTRUE(get_topas_parameter(literal_copy, "A_BooleanTrue")))
      stopifnot(identical(get_topas_parameter(literal_copy, "A_IntegerVector1"), c(1L, 1L, 1L)))
      stopifnot(near(get_topas_parameter(literal_copy, "A_DoubleFromValue"), 10))
      stopifnot(identical(get_topas_parameter(literal_copy, "A_StringTen"), "Ten"))
    } else if (cases[i] == "Basic/BatchJob1.txt") {
      stopifnot(get_value("Ts/Seed") == 1L, nrow(sim$files) >= 2L)
      stopifnot(grepl("Ts/Seed", get_value("Sc/DoseAtPhantom/OutputFile", raw = TRUE), fixed = TRUE))
    } else if (cases[i] == "Basic/Emittance_Gaussian.txt") {
      stopifnot(identical(get_value("So/Example/Type"), "Emittance"))
      stopifnot(identical(get_value("So/Example/Distribution"), "BiGaussian"))
      stopifnot(get_value("So/Example/BeamEnergy") > 0)
    } else if (cases[i] == "Patient/PatientInIEC_2.txt") {
      stopifnot(nrow(sim$files) >= 2L)
      stopifnot(nzchar(get_value("Ge/IEC_G/RotY", raw = TRUE)))
      stopifnot(nzchar(get_value("Ge/IEC_S/RotZ", raw = TRUE)))
    } else if (cases[i] == "Patient/PatientInIEC_2_time_feature.txt") {
      stopifnot(identical(get_value("Tf/rotation/Function"), "Linear deg"))
      stopifnot(grepl("Tf/rotation/Value", get_value("Ge/IEC_G/RotY", raw = TRUE), fixed = TRUE))
      stopifnot(get_value("Tf/NumberOfSequentialTimes") == 60L)
    } else if (cases[i] == "PhaseSpace/WriteASCII.txt") {
      stopifnot(identical(get_value("Sc/PhaseSpaceAtVacFilm/Quantity"), "PhaseSpace"))
      stopifnot(identical(get_value("Sc/PhaseSpaceAtVacFilm/OutputType"), "ASCII"))
      for (field in c("RunID", "EventID", "TrackID"))
        stopifnot(isTRUE(get_value(paste0("Sc/PhaseSpaceAtVacFilm/Include", field))))
    } else if (cases[i] == "Scoring/DepthDose.txt") {
      stopifnot(identical(get_value("Ge/Phantom/Type"), "TsBox"))
      stopifnot(get_value("Ge/Phantom/ZBins") == 20L)
      stopifnot(near(get_value("Ge/Phantom/RotX"), 180))
      declaration <- get_topas_scorer(sim, "DoseAtPhantom")
      stopifnot(identical(declaration$quantity, "DoseToMedium"), is.null(declaration$data))
      created <- create_topas_simulation(sim$parameters, working_directory = dirname(files[i]))
      stopifnot(inherits(created, "topas_simulation"), nrow(created$parameters) == nrow(sim$parameters))
      cloned <- create_topas_simulation(sim, working_directory = dirname(files[i]))
      stopifnot(nrow(cloned$parameters) == nrow(sim$parameters))
      edited <- set_topas_parameter(created, "Ge/Phantom/HLZ", value = 15, unit = "cm")
      stopifnot(near(get_topas_parameter(edited, "Ge/Phantom/HLZ"), 15))
      stopifnot(near(get_value("Ge/Phantom/HLZ"), 20))
      written <- write_topas_simulation(edited, file.path(scratch, "DepthDose-edited.txt"))
      copied <- read_topas_simulation(written, working_directory = dirname(files[i]))
      stopifnot(near(get_topas_parameter(copied, "Ge/Phantom/HLZ"), 15))
      expected_error(write_topas_simulation(edited, written))
      plan_file <- file.path(scratch, "DepthDose-plan.txt")
      plan <- run_topas_simulation(copied, input_file = plan_file, dry_run = TRUE)
      stopifnot(inherits(plan, "topas_run"), isTRUE(plan$dry_run), !file.exists(plan_file))
      if (requireNamespace("plotly", quietly = TRUE)) {
        view <- plot_topas_simulation(sim, components = "Phantom", show_sources = FALSE, details = TRUE)
        stopifnot("Phantom" %in% names(view$meshes), nrow(view$issues) == 0L)
        stopifnot(nrow(view$meshes$Phantom$vertices) == 8L,
                  inherits(view$plot, "plotly"), is.list(view$transforms))
        stopifnot(inherits(plot(sim, components = "Phantom", show_sources = FALSE), "plotly"))
      } else message("SKIP: DepthDose geometry check requires plotly.")
    } else if (cases[i] == "Scoring/EnergyDivisions.txt") {
      stopifnot(identical(get_value("Sc/EnergyDepAtPhantom/Quantity"), "SurfaceTrackCount"))
      stopifnot(get_value("Sc/EnergyDepAtPhantom/EBins") == 10L)
      stopifnot(near(get_value("Sc/EnergyDepAtPhantom/EBinMin"), 0))
      stopifnot(near(get_value("Sc/EnergyDepAtPhantom/EBinMax"), 100))
    } else if (cases[i] == "Scoring/SparsifyAndSingleIndex.txt") {
      stopifnot(isTRUE(get_value("Sc/DoseAtPhantomSparse/SingleIndex") == FALSE))
      stopifnot(isTRUE(get_value("Sc/DoseAtPhantomSparse/Sparsify")))
      stopifnot(isTRUE(get_value("Sc/DoseAtPhantomSparseSingleIndex/SingleIndex")))
      stopifnot(isTRUE(get_value("Sc/DoseAtPhantomSparseSingleIndex/Sparsify")))
    }
    stopifnot(identical(unname(tools::md5sum(files[i])), unname(source_checksums)))
    results[[i]] <- data.frame(example = cases[i], files = nrow(sim$files),
      parameters = nrow(sim$parameters),
      symbolic_or_untyped = sum(!sim$parameters$status %in% c("literal", "alias")),
      md5 = unname(tools::md5sum(files[i])), stringsAsFactors = FALSE)
    message("PASS: ", cases[i])
  }
  print(do.call(rbind, results), row.names = FALSE)
  output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR", unset = "")
  if (nzchar(output_dir)) {
    output_dir <- normalizePath(output_dir, winslash = "/", mustWork = TRUE)
    required_outputs <- c("DoseAtPhantom.csv", "ASCIIOutput.header", "ASCIIOutput.phsp")
    if (!all(file.exists(file.path(output_dir, required_outputs))))
      stop("OPENTOPAS_OUTPUT_DIR must contain outputs from the standard DepthDose and WriteASCII examples: ",
           paste(required_outputs, collapse = ", "))
    dose <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"))
    stopifnot(inherits(dose, "topas_scorer"), identical(dose$kind, "binned"))
    csv_copy <- write_topas_scorer(dose, file.path(scratch, "DepthDose-roundtrip.csv"))
    dose_again <- read_topas_scorer(csv_copy[["data"]])
    stopifnot(isTRUE(all.equal(as.data.frame(dose$data), as.data.frame(dose_again$data),
                              check.attributes = FALSE, tolerance = 1e-10)))
    dose_long <- read_topas_scorer(file.path(output_dir, "DoseAtPhantom.csv"), layout = "long")
    write_topas_scorer(dose_long, file.path(scratch, "DepthDose-long-roundtrip.csv"))
    # Check each report through both internal format paths. The wide path's
    # bin metadata has a selected column, which must not mask local variables.
    prepare_plot <- getFromNamespace(".topas_scorer_plot_data", "ROpenTOPAS")
    stopifnot(is.logical(attr(dose$data, "topas_bin_map")$selected))
    for (statistic in unique(attr(dose$data, "topas_column_map")$report)) {
      wide_plot <- prepare_plot(dose, statistic)
      long_plot <- prepare_plot(dose_long, statistic)
      columns <- c("voxel_id", "extra_id", "value")
      wide_values <- as.data.frame(wide_plot$data)[, columns, drop = FALSE]
      long_values <- as.data.frame(long_plot$data)[, columns, drop = FALSE]
      wide_values <- wide_values[order(wide_values$voxel_id, wide_values$extra_id), ]
      long_values <- long_values[order(long_values$voxel_id, long_values$extra_id), ]
      stopifnot(identical(wide_plot$report, statistic),
                identical(long_plot$report, statistic),
                isTRUE(all.equal(wide_values, long_values,
                                 check.attributes = FALSE, tolerance = 1e-10)))
    }
    phsp <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"))
    named_phsp <- add_topas_particle_names(phsp)
    stopifnot(!"particle_name" %in% names(phsp$data),
              "particle_name" %in% names(named_phsp$data),
              nrow(named_phsp$data) == nrow(phsp$data),
              identical(attr(named_phsp$data, "topas_columns"),
                        attr(phsp$data, "topas_columns")))
    for (column in names(phsp$data))
      stopifnot(identical(phsp$data[[column]], named_phsp$data[[column]]))
    expected_error(add_topas_particle_names(named_phsp))
    replaced <- add_topas_particle_names(named_phsp, overwrite = TRUE)
    stopifnot(identical(replaced$data$particle_name, named_phsp$data$particle_name))
    clean_phsp <- read_topas_scorer(file.path(output_dir, "ASCIIOutput.header"),
                                    clean_names = TRUE)
    clean_named <- add_topas_particle_names(clean_phsp)
    stopifnot(identical(clean_named$data$particle_name, named_phsp$data$particle_name))
    # Reference mode must update aliases of the table without assigning a return.
    reference_phsp <- phsp
    reference_phsp$data <- data.table::copy(phsp$data)
    reference_table <- reference_phsp$data
    add_topas_particle_names(reference_phsp, by_reference = TRUE)
    stopifnot(identical(reference_phsp$data$particle_name,
                        named_phsp$data$particle_name),
              identical(reference_table$particle_name, named_phsp$data$particle_name),
              !"particle_name" %in% names(phsp$data))
    named_cache <- write_topas_scorer(named_phsp, file.path(scratch, "WriteASCII-names.rds"))
    stopifnot(identical(read_topas_scorer(named_cache[["cache"]])$data$particle_name,
                        named_phsp$data$particle_name))
    phsp_paths <- write_topas_scorer(phsp, file.path(scratch, "WriteASCII-roundtrip"))
    phsp_again <- read_topas_scorer(phsp_paths[["header"]])
    stopifnot(isTRUE(all.equal(as.data.frame(phsp$data), as.data.frame(phsp_again$data),
                              check.attributes = FALSE, tolerance = 1e-10)))
    cache <- write_topas_scorer(dose, file.path(scratch, "DepthDose.rds"))
    stopifnot(inherits(read_topas_scorer(cache[["cache"]]), "topas_scorer"))
    if (requireNamespace("ggplot2", quietly = TRUE)) {
      stopifnot(inherits(plot(dose, type = "profile", axis = "z"), "ggplot"))
      stopifnot(inherits(plot(phsp, log_bins = FALSE), "ggplot"))
    } else message("SKIP: standard-output plotting requires ggplot2.")
    message("Standard example output read/write checks passed.")
  } else message("SKIP: set OPENTOPAS_OUTPUT_DIR for output read/write/plot checks from standard examples.")
  message("Standard OpenTOPAS example checks passed. No particle transport was launched by these checks.")
})()
