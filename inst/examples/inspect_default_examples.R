# Set OPENTOPAS_EXAMPLES_DIR to the standard OpenTOPAS example directory.
library(ROpenTOPAS)
examples_dir <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR", unset = "")
if (!nzchar(examples_dir)) stop("Set OPENTOPAS_EXAMPLES_DIR to your standard example tree.")
examples_dir <- normalizePath(examples_dir, winslash = "/", mustWork = TRUE)
if (dir.exists(file.path(examples_dir, "examples", "Basic")))
  examples_dir <- file.path(examples_dir, "examples")

# Simulation family
sim <- read_topas_simulation(file.path(examples_dir, "Scoring", "DepthDose.txt"),
                              include_base = "file")
print(sim)
print(topas_wide(sim$geometries))
print(get_topas_parameter(sim, "Ge/Phantom/HLZ"))

# Scorer family: definitions, without assuming outputs already exist
scorers <- get_topas_scorers(sim)
print(scorers)

# Graphical output family
if (requireNamespace("plotly", quietly = TRUE))
  print(plot(sim, components = "Phantom", show_sources = FALSE))

# A launch plan is reviewable and starts no process or files.
print(run_topas_simulation(sim, dry_run = TRUE))

# If standard-example outputs have been generated separately:
output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR", unset = "")
if (nzchar(output_dir) && file.exists(file.path(output_dir, "DoseAtPhantom.csv"))) {
  dose <- get_topas_scorer(sim, "DoseAtPhantom", read = TRUE, directory = output_dir)
  print(dose)
  if (requireNamespace("ggplot2", quietly = TRUE)) print(plot(dose, type = "profile", axis = "z"))
}
