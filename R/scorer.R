# Scorer objects separate the declaration from optional loaded output data.
.topas_scorer_object <- function(name, quantity, kind, data = NULL, definition = NULL, metadata = list()) {
  x <- list(name = name, quantity = quantity, kind = kind, data = data,
            definition = definition, metadata = metadata)
  class(x) <- "topas_scorer"
  x
}

.topas_absolute <- function(path) grepl("^(?:/|[A-Za-z]:[/\\\\]|~|\\\\\\\\)", path, perl = TRUE)

.topas_csv_layout <- function(file, data, options) {
  reduced <- isTRUE(options$drop_zero) || isTRUE(options$drop_empty_bins) ||
    identical(options$keep_special, FALSE) || !is.null(options$voxel_filter) || !is.null(options$bin_filter)
  if (reduced) return(list(writable = FALSE, reason = "The reader selected or removed bins/voxels."))
  member <- options$member
  if (grepl("[.]zip$", file, ignore.case = TRUE)) {
    if (is.null(member)) {
      choices <- utils::unzip(file, list = TRUE)$Name
      member <- choices[grepl("[.]csv$", choices, ignore.case = TRUE)]
    }
    if (length(member) != 1L) return(list(writable = FALSE, reason = "Ambiguous ZIP member."))
    connection <- unz(file, member, open = "r")
  } else connection <- base::file(file, open = "rt")
  on.exit(close(connection), add = TRUE)
  repeat {
    line <- readLines(connection, n = 1L, warn = FALSE)
    if (!length(line)) stop("No scorer data rows found.")
    if (nzchar(trimws(line)) && !grepl("^\\s*#", line)) break
  }
  width <- ncol(data.table::fread(text = line, header = FALSE, sep = ",", showProgress = FALSE))
  map <- attr(data, "topas_column_map")
  difference <- width - nrow(map)
  mode <- switch(as.character(difference), "0" = "implicit", "1" = "single", "3" = "xyz", NA_character_)
  positions <- unique(data[, c("ix", "iy", "iz"), with = FALSE])
  list(writable = !is.na(mode), index_mode = mode, n_values = nrow(map),
       n_spatial_rows = nrow(positions), columns = map$column,
       reason = if (is.na(mode)) "Cannot reconstruct the source index layout." else "")
}

#' Read a TOPAS Scorer Output
#'
#' Import a supported output into a common object containing data, metadata and provenance.
#' @param file CSV, ZIP containing CSV, PHSP basename/pair member, or RDS object.
#' @param format Auto-detect, Cartesian binned_csv, phsp_ascii, or rds.
#' @param layout Wide or long representation for Cartesian CSV data.
#' @param name Optional scorer name; defaults to the input basename.
#' @param ... Options for read_topas_binned_csv() or read_topas_phsp().
#' @return A topas_scorer with data, metadata, quantity, kind and optional definition.
#' @details Supported native TOPAS formats are Cartesian CSV and ASCII PHSP.
#'   RDS is a package cache format, not a TOPAS interchange format.
#' @export
read_topas_scorer <- function(file, format = c("auto", "binned_csv", "phsp_ascii", "rds"),
                              layout = c("wide", "long"), name = NULL, ...) {
  format <- match.arg(format)
  layout <- match.arg(layout)
  if (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file))
    stop("file must be one nonempty path.")
  file <- path.expand(file)
  if (format == "auto") {
    extension <- tolower(tools::file_ext(file))
    format <- switch(extension, csv = "binned_csv", zip = "binned_csv", header = "phsp_ascii",
                      phsp = "phsp_ascii", rds = "rds", "auto")
    if (format == "auto") {
      candidates <- c(csv = file.exists(paste0(file, ".csv")),
        phsp = file.exists(paste0(file, ".header")) && file.exists(paste0(file, ".phsp")))
      if (sum(candidates) != 1L) stop("Cannot uniquely detect a supported scorer output. Specify format/file explicitly.")
      if (candidates[["csv"]]) { file <- paste0(file, ".csv"); format <- "binned_csv" } else format <- "phsp_ascii"
    }
  }
  if (format == "rds") {
    if (length(list(...))) stop("RDS reads do not accept native-reader options.")
    x <- readRDS(file)
    if (!inherits(x, "topas_scorer")) stop("RDS file does not contain a topas_scorer object.")
    if (!is.null(name)) x$name <- name
    x$metadata$cache_file <- normalizePath(file, winslash = "/", mustWork = TRUE)
    return(x)
  }
  if (is.null(name)) name <- if (format == "phsp_ascii")
    basename(sub("[.](phsp|header)$", "", file, ignore.case = TRUE)) else
      tools::file_path_sans_ext(basename(file))
  if (!is.character(name) || length(name) != 1L || is.na(name) || !nzchar(name)) stop("name must be one string.")
  options <- list(...)
  if (format == "binned_csv") {
    data <- read_topas_binned_csv(file, format = layout, ...)
    quantity <- attr(data, "topas_quantity")$name
    files <- c(data = normalizePath(file, winslash = "/", mustWork = TRUE))
    layout <- .topas_csv_layout(file, data, options)
    kind <- "binned"
  } else {
    data <- read_topas_phsp(file, ...)
    base <- sub("[.](phsp|header)$", "", file, ignore.case = TRUE)
    files <- c(header = normalizePath(paste0(base, ".header"), winslash = "/", mustWork = TRUE),
               data = normalizePath(paste0(base, ".phsp"), winslash = "/", mustWork = TRUE))
    quantity <- "PhaseSpace"
    layout <- list(rows_read = nrow(data), columns = names(data),
                    complete_read = is.null(options$nrows) || identical(options$nrows, Inf))
    kind <- "phase_space"
  }
  .topas_scorer_object(name, quantity, kind, data = data,
    metadata = list(format = format, files = files, layout = layout,
                    unit = if (kind == "binned") attr(data, "topas_quantity")$unit else NULL))
}

.topas_definition_value <- function(simulation, name) {
  row <- match(tolower(name), simulation$parameters$key)
  if (is.na(row)) return(list(value = NULL, status = "absent"))
  p <- simulation$parameters[row]
  list(value = if (p$status %in% c("literal", "alias")) p$value[[1L]] else NULL, status = p$status)
}

#' Get Scorers Declared by a Simulation
#' @param simulation A topas_simulation or legacy topas_input object.
#' @param names Optional scorer names; matching is case-insensitive.
#' @param read Load existing output data as well as the definitions.
#' @param directory Directory used for relative OutputFile paths; defaults to the simulation directory.
#' @param ... Options forwarded to read_topas_scorer() when read is TRUE.
#' @return A named list of topas_scorer objects. Without read, data is NULL.
#' @details Declarations and results are distinct. Unresolved output names are
#'   retained in the definition but cannot be used to guess a data file. An absent
#'   OutputFile uses the scorer name, as specified by TOPAS. No run suffixes are guessed.
#' @export
get_topas_scorers <- function(simulation, names = NULL, read = FALSE, directory = NULL, ...) {
  simulation <- .topas_as_simulation(simulation)
  .topas_flag(read, "read")
  if (is.null(directory)) directory <- simulation$metadata$working_directory
  directory <- .topas_directory(directory)
  p <- simulation$parameters
  rows <- which(grepl("^sc/.+/quantity$", p$key))
  available <- sub("/[^/]+$", "", sub("^[^/]+/", "", p$name[rows]))
  all_names <- available
  if (!is.null(names)) {
    if (!is.character(names) || anyNA(names) || anyDuplicated(tolower(names))) stop("names must be unique scorer names.")
    selected <- match(tolower(names), tolower(available))
    if (anyNA(selected)) stop("Scorer not declared: ", paste(names[is.na(selected)], collapse = ", "))
    available <- available[selected]
  }
  result <- lapply(available, function(name) {
    prefix <- paste0("Sc/", name, "/")
    selected_rows <- startsWith(p$key, tolower(prefix))
    children <- all_names[startsWith(tolower(all_names), paste0(tolower(name), "/"))]
    for (child in children)
      selected_rows <- selected_rows & !startsWith(p$key, paste0("sc/", tolower(child), "/"))
    definition <- data.table::copy(p[which(selected_rows)])
    q <- .topas_definition_value(simulation, paste0(prefix, "Quantity"))
    output <- .topas_definition_value(simulation, paste0(prefix, "OutputFile"))
    output_type <- .topas_definition_value(simulation, paste0(prefix, "OutputType"))
    base <- if (output$status == "absent") name else output$value
    quantity <- if (is.null(q$value)) NA_character_ else as.character(q$value)
    kind <- if (length(quantity) != 1L || is.na(quantity)) "unknown" else
      if (tolower(quantity) == "phasespace") "phase_space" else "binned"
    metadata <- list(output_file = base, output_type = output_type$value,
      output_file_status = output$status, working_directory = directory,
      simulation_file = simulation$metadata$main_file)
    if (read) {
      if (!is.character(base) || length(base) != 1L || !nzchar(base))
        stop("OutputFile is unresolved for scorer ", name, "; select a concrete output with read_topas_scorer().")
      path <- if (.topas_absolute(base)) path.expand(base) else file.path(directory, base)
      type <- if (is.null(output_type$value)) "" else tolower(as.character(output_type$value))
      if (length(type) != 1L) stop("OutputType is not a scalar for scorer ", name)
      format <- if (type == "ascii" && kind == "phase_space") "phsp_ascii" else
        if (type == "csv" && kind == "binned") "binned_csv" else "auto"
      if (type %in% c("binary", "limited", "root", "xml", "dicom"))
        stop("Native output format is not yet supported for scorer ", name, ": ", type)
      if (format == "binned_csv" && !file.exists(path) && file.exists(paste0(path, ".csv")))
        path <- paste0(path, ".csv")
      x <- read_topas_scorer(path, format = format, name = name, ...)
      x$definition <- definition
      x$metadata$declaration <- metadata
      return(x)
    }
    .topas_scorer_object(name, quantity, kind, definition = definition, metadata = metadata)
  })
  stats::setNames(result, available)
}

#' Get One Scorer Declared by a Simulation
#' @param simulation A simulation object.
#' @param name One declared scorer name.
#' @param ... Arguments for get_topas_scorers(), including read and directory.
#' @return One topas_scorer object.
#' @export
get_topas_scorer <- function(simulation, name, ...) {
  if (!is.character(name) || length(name) != 1L || is.na(name)) stop("name must identify one scorer.")
  get_topas_scorers(simulation, names = name, ...)[[1L]]
}

.topas_csv_body <- function(scorer) {
  d <- scorer$data
  layout <- scorer$metadata$layout
  if (!isTRUE(layout$writable)) stop("This read does not retain a complete writable CSV layout. Use RDS for selected data.")
  map <- attr(d, "topas_column_map")
  if (is.null(map) || nrow(map) != layout$n_values || !identical(map$column, layout$columns))
    stop("The original report/bin map must be preserved for TOPAS CSV output.")
  index <- c("ix", "iy", "iz")
  if (!all(index %in% names(d))) stop("Spatial index columns are missing.")
  positions <- unique(d[, index, with = FALSE])
  if (nrow(positions) != layout$n_spatial_rows) stop("The spatial selection has changed; use RDS for selected data.")
  key <- function(x) paste(x$ix, x$iy, x$iz, sep = ":")
  position_keys <- key(positions)
  values <- list()
  if (all(map$column %in% names(d)) && nrow(d) == nrow(positions)) {
    for (column in map$column) values[[column]] <- d[[column]]
  } else {
    if (!all(c("extra_id", unique(map$report)) %in% names(d))) stop("Scorer data do not match a wide or long report layout.")
    for (i in seq_len(nrow(map))) {
      selected_rows <- which(d$extra_id == map$extra_id[i])
      piece <- d[selected_rows]
      piece_keys <- key(piece)
      at <- match(position_keys, piece_keys)
      if (anyNA(at) || anyDuplicated(piece_keys) || length(piece_keys) != length(position_keys))
        stop("Each voxel must have one record for every original extra bin.")
      values[[map$column[i]]] <- piece[[map$report[i]]][at]
    }
  }
  values <- data.table::as.data.table(values)
  if (any(!vapply(values, is.numeric, logical(1)))) stop("Scored values must remain numeric.")
  grid <- attr(d, "topas_grid")
  dims <- stats::setNames(grid$n_bins, grid$axis)
  id <- rep(0, nrow(positions)); stride <- 1
  for (axis in attr(d, "spatial_order")) {
    v <- positions[[paste0("i", axis)]]
    if (any(!is.finite(v)) || any(v < 0 | v >= dims[[axis]] | v != floor(v))) stop("Invalid spatial indices.")
    id <- id + v * stride
    stride <- stride * dims[[axis]]
  }
  if (anyDuplicated(id)) stop("Duplicate spatial cells.")
  if (layout$index_mode == "implicit") {
    if (length(id) != prod(dims) || !identical(sort(as.numeric(id)), seq_len(prod(dims)) - 1))
      stop("Implicit CSV output requires the complete spatial grid.")
    return(values[order(id)])
  }
  if (layout$index_mode == "single") return(cbind(data.table::data.table(index = id), values))
  if (layout$index_mode == "xyz") return(cbind(positions, values))
  stop("Unsupported CSV index layout.")
}

#' Write a TOPAS Scorer Output or Package Cache
#' @param scorer A topas_scorer containing data.
#' @param file Destination path or PHSP basename.
#' @param format Auto-detect, binned_csv, phsp_ascii or rds.
#' @param overwrite Explicitly allow replacement of existing output files.
#' @param header Optional replacement ASCII PHSP header, with consistent counts and column definitions.
#' @return Invisibly a named vector of absolute paths written.
#' @details CSV output preserves the original report/bin and index layout and
#'   requires all imported bins/voxels. World-coordinate transforms are not encoded
#'   in TOPAS CSV; RDS retains the complete object. For PHSP, header counts are not
#'   guessed. Changing record count or writing a partial read requires an explicit
#'   replacement header. This writer does not implement Binary, ROOT or DICOM.
#' @export
write_topas_scorer <- function(scorer, file, format = c("auto", "binned_csv", "phsp_ascii", "rds"),
                               overwrite = FALSE, header = NULL) {
  if (!inherits(scorer, "topas_scorer") || is.null(scorer$data)) stop("A topas_scorer with loaded data is required.")
  format <- match.arg(format)
  if (format == "auto") {
    extension <- tolower(tools::file_ext(file))
    if (extension %in% c("bin", "root", "xml", "dcm")) stop("This native output format is not supported.")
    format <- switch(extension, rds = "rds", csv = "binned_csv", header = "phsp_ascii",
                      phsp = "phsp_ascii", scorer$metadata$format)
    if (is.null(format) || !format %in% c("binned_csv", "phsp_ascii", "rds")) stop("Specify a supported output format.")
  }
  if (format == "rds") {
    target <- .topas_target(file)
    .topas_check_targets(target, overwrite)
    saveRDS(scorer, target)
    return(invisible(c(cache = target)))
  }
  if (format == "binned_csv") {
    if (scorer$kind != "binned") stop("CSV writing requires a binned scorer.")
    if (tolower(tools::file_ext(file)) != "csv") stop("TOPAS CSV output requires a .csv path.")
    body <- .topas_csv_body(scorer)
    original_header <- attr(scorer$data, "topas_header")
    if (!length(original_header)) stop("The original CSV header must be retained.")
    target <- .topas_target(file)
    .topas_check_targets(target, overwrite)
    writeLines(original_header, target, useBytes = TRUE)
    data.table::fwrite(body, target, append = TRUE, col.names = FALSE, row.names = FALSE,
                       sep = ",", quote = FALSE, na = "nan", scipen = 999L)
    return(invisible(c(data = target)))
  }
  if (scorer$kind != "phase_space") stop("ASCII PHSP writing requires a phase-space scorer.")
  d <- scorer$data
  layout <- scorer$metadata$layout
  if (is.null(header)) {
    if (!isTRUE(layout$complete_read) || nrow(d) != layout$rows_read)
      stop("A partial read or changed record count requires an explicit replacement header.")
    header <- attr(d, "topas_header")
  }
  if (!is.character(header) || !length(header) || anyNA(header)) stop("An ASCII PHSP header is required.")
  if (any(grepl("binary|limited", head(header, 3L), ignore.case = TRUE))) stop("Header is not ASCII.")
  original_header <- attr(d, "topas_header")
  if (length(original_header) && !identical(header[1L], original_header[1L]))
    stop("Retain the original ASCII PHSP format marker on the first header line.")
  definitions <- regmatches(header, regexec("^\\s*([0-9]+)\\s*:\\s*(.*?)\\s*$", header, perl = TRUE))
  definitions <- Filter(function(x) length(x) == 3L, definitions)
  indices <- as.integer(vapply(definitions, `[`, character(1), 2L))
  if (length(indices) != ncol(d) || !identical(sort(indices), seq_len(ncol(d))))
    stop("Header must define every data column consecutively from one.")
  column_map <- attr(d, "topas_columns")
  if (!is.null(column_map)) {
    labels <- vapply(definitions, `[`, character(1), 3L)[order(indices)]
    if (!identical(labels, column_map$header_name[order(column_map$column)]))
      stop("Retain the original PHSP column definitions and units when replacing header counts.")
  }
  if (!identical(names(d), layout$columns)) stop("The original PHSP column order/names must be preserved.")
  bad_strings <- vapply(d, function(column) is.character(column) &&
    any(is.na(column) | grepl("[[:space:]\"]", column)), logical(1))
  if (any(bad_strings)) stop("ASCII PHSP fields cannot contain whitespace, missing strings or quotes.")
  if (any(vapply(d, anyNA, logical(1)))) stop("ASCII PHSP fields must be nonmissing.")
  if (any(vapply(d, function(column) is.numeric(column) && any(!is.finite(column)), logical(1))))
    stop("Numeric ASCII PHSP fields must be finite and nonmissing.")
  base <- sub("[.](header|phsp)$", "", file, ignore.case = TRUE)
  targets <- c(header = .topas_target(paste0(base, ".header")), data = .topas_target(paste0(base, ".phsp")))
  .topas_check_targets(targets, overwrite)
  writeLines(header, targets[["header"]], useBytes = TRUE)
  data.table::fwrite(d, targets[["data"]], sep = " ", col.names = FALSE, row.names = FALSE,
                     quote = FALSE, na = "nan", scipen = 999L, logical01 = TRUE)
  invisible(targets)
}

#' Print a TOPAS Scorer
#' @param x A topas_scorer object.
#' @param ... Unused.
#' @return Invisibly x.
#' @method print topas_scorer
#' @export
print.topas_scorer <- function(x, ...) {
  cat("TOPAS scorer:", x$name, "\nQuantity:", x$quantity, "\nKind:", x$kind, "\n")
  cat(if (is.null(x$data)) "Data not loaded\n" else paste0("Records: ", nrow(x$data), "\n"))
  invisible(x)
}
