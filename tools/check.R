# Run with Rscript tools/check.R --examples-dir=/path/to/OpenTOPAS/examples
# Alternatively set OPENTOPAS_EXAMPLES_DIR before invoking Rscript.
# Uses a temporary library to ensure checks run against this source tree.
script <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script) != 1L) stop("Run this script with Rscript.")
package_dir <- normalizePath(file.path(dirname(sub("^--file=", "", script)), ".."),
                             winslash = "/", mustWork = TRUE)
if (!requireNamespace("data.table", quietly = TRUE))
  stop("Install the required dependency first: install.packages('data.table')")
(function() {
  args <- commandArgs(trailingOnly = TRUE)
  selected <- grepl("^--examples-dir=", args)
  if (any(!selected) || sum(selected) > 1L)
    stop("Usage: Rscript tools/check.R --examples-dir=/path/to/OpenTOPAS/examples")
  examples_dir <- if (any(selected)) sub("^--examples-dir=", "", args[selected]) else
    Sys.getenv("OPENTOPAS_EXAMPLES_DIR", unset = "")
  if (!nzchar(examples_dir))
    stop("Provide --examples-dir=/path/to/OpenTOPAS/examples or set OPENTOPAS_EXAMPLES_DIR.")
  examples_dir <- normalizePath(examples_dir, winslash = "/", mustWork = TRUE)
  if (!dir.exists(examples_dir)) stop("The example path must be a directory.")
  previous_examples <- Sys.getenv("OPENTOPAS_EXAMPLES_DIR", unset = NA_character_)
  on.exit(if (is.na(previous_examples)) Sys.unsetenv("OPENTOPAS_EXAMPLES_DIR") else
    Sys.setenv(OPENTOPAS_EXAMPLES_DIR = previous_examples), add = TRUE)
  Sys.setenv(OPENTOPAS_EXAMPLES_DIR = examples_dir)
  test_library <- tempfile("ROpenTOPAS-check-")
  dir.create(test_library)
  on.exit(unlink(test_library, recursive = TRUE), add = TRUE)
  old_libraries <- .libPaths()
  on.exit(.libPaths(old_libraries), add = TRUE)
  r_binary <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "R.exe" else "R")
  status <- system2(r_binary, c("CMD", "INSTALL", "--no-multiarch",
                               paste0("--library=", shQuote(test_library)),
                               shQuote(package_dir)))
  if (status != 0L) stop("Package installation failed.")
  .libPaths(c(test_library, old_libraries))
  ns <- loadNamespace("ROpenTOPAS", lib.loc = test_library)
  actual <- normalizePath(getNamespaceInfo(ns, "path"), winslash = "/")
  expected <- normalizePath(file.path(test_library, "ROpenTOPAS"), winslash = "/")
  if (!identical(actual, expected)) stop("Checks would use another installed package.")
  test_file <- file.path(package_dir, "tests", "default-examples.R")
  if (!file.exists(test_file)) stop("The standard-example validation script is missing.")
  sys.source(test_file, envir = new.env(parent = globalenv()))
})()
