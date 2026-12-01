# Manual analysis of the real standard WriteASCII output. Never launches TOPAS.
# Set OPENTOPAS_OUTPUT_DIR to the directory containing ASCIIOutput.header/.phsp.
local({
  library(ROpenTOPAS)
  output_dir <- Sys.getenv("OPENTOPAS_OUTPUT_DIR")
  if (!nzchar(output_dir)) stop("Set OPENTOPAS_OUTPUT_DIR first.")
  header <- file.path(output_dir, "ASCIIOutput.header")
  ps <- read_topas_scorer(header, clean_names = TRUE)
  named_ps <- add_topas_particle_names(ps)
  print(unique(named_ps$data$particle_name))
  map <- attr(named_ps$data, "topas_columns")
  column <- function(label, required = TRUE) {
    found <- map$name[match(label, map$header_name)]
    if (length(found) != 1L || is.na(found)) {
      if (required) stop("Header does not define: ", label)
      return(NULL)
    }
    found
  }
  energy <- column("Energy [MeV]")
  pdg <- column("Particle Type (in PDG Format)")
  weight <- column("Weight", required = FALSE)
  if (!requireNamespace("ggplot2", quietly = TRUE))
    stop("Install ggplot2 to run this plotting tutorial.")
  result <- particle_spectra(named_ps$data,
    energy_col = energy, particle_col = pdg, weight_col = weight)
  print(result$plot)
  print(result$totals)
  # Example particle selection: it is valid for this file to have no protons.
  selected <- named_ps
  selected$data <- named_ps$data[which(named_ps$data[[pdg]] == 2212)]
  if (nrow(selected$data)) print(plot(selected))
  cache_dir <- tempfile("topas-phsp-tutorial-")
  dir.create(cache_dir)
  write_topas_scorer(named_ps, file.path(cache_dir, "named-phase-space.rds"))
  ggplot2::ggsave(file.path(cache_dir, "spectra.png"), result$plot,
                 width = 8, height = 5)
  message("Analysis files: ", cache_dir)
})
