# Run with Rscript tools/install.R [--plots] [--python]
# Installs required R dependencies, then this source package. Python itself
# and Python packages are never installed or changed by this script.
args <- commandArgs(trailingOnly = TRUE)
unknown <- setdiff(args, c("--plots", "--python"))
if (length(unknown)) stop("Unknown options: ", paste(unknown, collapse = ", "))
script <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script) != 1L) stop("Run this script with Rscript.")
package_dir <- normalizePath(file.path(dirname(sub("^--file=", "", script)), ".."),
                             winslash = "/", mustWork = TRUE)
dependencies <- "data.table"
if ("--plots" %in% args)
  dependencies <- c(dependencies, "ggplot2", "scales", "plotly", "htmlwidgets")
if ("--python" %in% args) dependencies <- c(dependencies, "reticulate")
missing <- dependencies[!vapply(dependencies, requireNamespace, logical(1), quietly = TRUE)]
repos <- getOption("repos")
if (!length(repos) || any(repos == "@CRAN@"))
  repos <- c(CRAN = "https://cloud.r-project.org")
if (length(missing)) install.packages(missing, repos = repos)
install.packages(package_dir, repos = NULL, type = "source")
message("ROpenTOPAS installed. Load it with library(ROpenTOPAS).")
