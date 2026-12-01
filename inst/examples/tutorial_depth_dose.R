# Standard DepthDose workflow. Run manually after installing ROpenTOPAS.
# Required: OPENTOPAS_EXAMPLES_DIR=/path/to/OpenTOPAS/examples
# Optional: OPENTOPAS_OUTPUT_DIR=/path/to/already-generated/standard-outputs
# To launch transport explicitly, set ROPENTOPAS_RUN=true and configure the
# executable/environment. OPENTOPAS_EXECUTABLE defaults to topas on PATH.
# ROPENTOPAS_RUN_DIR can select an existing/new persistent output directory.
local({
  library(ROpenTOPAS)
  examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR")
  if (!nzchar(examples_dir)) stop("Set OPENTOPAS_EXAMPLES_DIR first.")
  source_file <- file.path(examples_dir, "Scoring", "DepthDose.txt")
  if (!file.exists(source_file)) stop("Standard Scoring/DepthDose.txt not found.")
  sim <- read_topas_simulation(source_file, include_base = "file")
  print(sim)
  print(names(get_topas_scorers(sim)))
  edited <- set_topas_parameter(sim, "Ge/Phantom/HLZ", value = 15, unit = "cm")
  run_dir <- Sys.getenv("ROPENTOPAS_RUN_DIR", unset = tempfile("topas-tutorial-"))
  dir.create(run_dir, recursive = TRUE, showWarnings = FALSE)
  run_dir <- normalizePath(run_dir, winslash = "/", mustWork = TRUE)
  target <- file.path(run_dir, "DepthDose-edited.txt")
  executable <- Sys.getenv("OPENTOPAS_EXECUTABLE", unset = "topas")
  plan <- run_topas_simulation(edited, executable = executable,
    working_directory = run_dir, input_file = target, dry_run = TRUE)
  print(plan)
  launch <- identical(tolower(Sys.getenv("ROPENTOPAS_RUN")), "true")
  if (launch) {
    run <- run_topas_simulation(edited, executable = executable,
      working_directory = run_dir, input_file = target)
    if (run$status != 0L) stop("OpenTOPAS failed; inspect ", run$files[["stderr"]])
    read_dir <- run_dir
  } else {
    write_topas_simulation(edited, target)
    message("Saved input without launching transport: ", target)
    read_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
  }
  dose_file <- file.path(read_dir, "DoseAtPhantom.csv")
  if (nzchar(read_dir) && file.exists(dose_file)) {
    dose <- read_topas_scorer(dose_file)
    print(dose)
    if (requireNamespace("ggplot2", quietly = TRUE)) {
      p <- plot(dose, type = "profile", axis = "z")
      print(p)
      ggplot2::ggsave(file.path(run_dir, "dose-profile.png"), p,
                     width = 7, height = 4)
    }
  } else message("No standard dose output loaded; set OPENTOPAS_OUTPUT_DIR if needed.")
  message("Tutorial files: ", run_dir)
})
