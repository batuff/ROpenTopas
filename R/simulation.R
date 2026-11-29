# Simulation objects reuse the existing auditable input inventory. Canonical
# operations return fresh objects and never edit the source input implicitly.
.topas_flag <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x))
    stop(name, " must be one nonmissing logical value.", call. = FALSE)
  x
}

.topas_directory <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !dir.exists(path))
    stop("A single existing directory is required.", call. = FALSE)
  normalizePath(path, winslash = "/", mustWork = TRUE)
}

.topas_target <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path))
    stop("file must be one nonempty path.", call. = FALSE)
  path <- path.expand(path)
  file.path(.topas_directory(dirname(path)), basename(path))
}

.topas_check_targets <- function(paths, overwrite) {
  .topas_flag(overwrite, "overwrite")
  if (anyDuplicated(paths)) stop("Output paths must be distinct.", call. = FALSE)
  if (any(dir.exists(paths))) stop("An output path is a directory.", call. = FALSE)
  if (!overwrite && any(file.exists(paths)))
    stop("Output already exists: ", paste(paths[file.exists(paths)], collapse = ", "),
         ". Set overwrite = TRUE explicitly to replace it.", call. = FALSE)
  invisible(paths)
}

.topas_as_simulation <- function(x) {
  if (!inherits(x, "topas_input")) stop("Expected a topas_simulation object.", call. = FALSE)
  class(x) <- unique(c("topas_simulation", class(x)))
  x$metadata$object_type <- "simulation"
  x
}

.topas_parameter_name <- function(name) {
  if (!is.character(name) || length(name) != 1L || is.na(name) || !nzchar(name) ||
      grepl("[[:space:]:=+*\"'`-]", name))
    stop("Parameter names must omit the type prefix and forbidden TOPAS characters.", call. = FALSE)
  name
}

.topas_parameter_line <- function(name, value = NULL, type = NULL, unit = NULL, raw = NULL) {
  name <- .topas_parameter_name(name)
  if (!is.null(raw)) {
    if (is.null(type) || !is.character(raw) || length(raw) != 1L || is.na(raw) ||
        !nzchar(raw) || grepl("[\r\n]", raw) || !is.null(value) || !is.null(unit))
      stop("raw requires one expression, an explicit type, and no value/unit.", call. = FALSE)
    rhs <- raw
  } else {
    if (!length(value) || anyNA(value) || !(is.atomic(value) && is.null(dim(value))))
      stop("value must be a nonempty atomic vector without missing values.", call. = FALSE)
    if (is.factor(value)) value <- as.character(value)
    if (is.null(type)) {
      type <- if (!is.null(unit)) "d" else if (is.logical(value)) "b" else
        if (is.integer(value)) "i" else if (is.numeric(value)) "u" else
          if (is.character(value)) "s" else stop("Cannot infer a TOPAS type.")
      if (length(value) > 1L) type <- paste0(type, "v")
    }
    if (!is.character(type) || length(type) != 1L || is.na(type))
      stop("type must be one TOPAS type code.", call. = FALSE)
    plain <- sub("c$", "", tolower(type))
    base <- substr(plain, 1L, 1L)
    is_vector <- grepl("v$", plain)
    if (!is_vector && length(value) != 1L)
      stop("A scalar type requires one value.", call. = FALSE)
    if (base == "d") {
      if (!is.character(unit) || length(unit) != 1L || is.na(unit) || !nzchar(unit) ||
          grepl("[[:space:]#\"'=]", unit)) stop("A dimensioned value requires one unit token.")
    } else if (!is.null(unit)) stop("Only dimensioned TOPAS types accept unit.")
    if (base %in% c("d", "u", "i")) {
      if (!is.numeric(value) || any(!is.finite(value))) stop("Numeric values must be finite.")
      if (base == "i" && any(value != trunc(value) | abs(value) > .Machine$integer.max))
        stop("Integer values must fit R's nonmissing 32-bit integer range.")
      pieces <- if (base == "i") sprintf("%.0f", value) else
        vapply(value, function(v) format(v, digits = 17L, trim = TRUE, scientific = FALSE,
                                         decimal.mark = "."), character(1))
    } else if (base == "b") {
      if (!is.logical(value)) stop("Boolean values must be logical.")
      pieces <- ifelse(value, '"True"', '"False"')
    } else if (base == "s") {
      if (!is.character(value) || any(grepl("[\r\n\"'`=]", value)))
        stop("Strings contain characters unsupported by the TOPAS parameter syntax.")
      if (is_vector && any(grepl("[[:space:]]", value)))
        stop("TOPAS string-vector elements must not contain whitespace.")
      pieces <- paste0('"', value, '"')
    } else stop("Unsupported TOPAS type.")
    rhs <- paste(c(if (is_vector) as.character(length(value)), pieces, unit), collapse = " ")
  }
  if (!is.character(type) || length(type) != 1L || is.na(type) ||
      !grepl("^[duibs]v?c?$", tolower(type))) stop("Unsupported TOPAS type code.")
  paste0(tolower(type), ":", name, " = ", rhs)
}

.topas_parameter_type <- function(x, row) {
  p <- x$parameters
  declared <- p$declared_type[row]
  if (nzchar(declared)) return(declared)
  type <- p$type[row]
  if (!nzchar(type)) return("")
  changeable <- p$changeable[row]
  if (is.na(changeable) && !is.null(x$definitions) && "candidate_ids" %in% names(p)) {
    resolve_flag <- function(id, seen = integer()) {
      if (id %in% seen) return(NA)
      at <- match(id, x$definitions$definition_id)
      if (is.na(at)) return(NA)
      declaration <- x$definitions$declared_type[at]
      if (nzchar(declaration)) return(grepl("c$", declaration))
      parents <- x$definitions$inherited_ids[[at]]
      if (!length(parents)) return(NA)
      flags <- vapply(parents, resolve_flag, logical(1), seen = c(seen, id))
      if (anyNA(flags) || length(unique(flags)) != 1L) NA else flags[1L]
    }
    flags <- vapply(p$candidate_ids[[row]], resolve_flag, logical(1))
    if (length(flags) && !anyNA(flags) && length(unique(flags)) == 1L) changeable <- flags[1L]
  }
  if (is.na(changeable))
    stop("Cannot normalize an untyped inherited declaration without its type/changeability history. Supply the full simulation or explicit typed specifications.")
  paste0(type, if (changeable) "c" else "")
}

.topas_flat_lines <- function(x) {
  x <- .topas_as_simulation(x)
  if (!isTRUE(x$metadata$complete_file_inventory) || isTRUE(x$metadata$input_errors_detected))
    stop("A complete, unambiguous input inventory is required before writing.")
  if (any(x$parameters$status %in% c("inherited_expression", "ambiguous", "invalid", "cycle")))
    stop("Cannot flatten inheritedValue/self-inheritance expressions or invalid definitions. Preserve their include graph outside this writer.")
  p <- x$parameters
  vapply(seq_len(nrow(p)), function(i) {
    type <- .topas_parameter_type(x, i)
    prefix <- if (nzchar(type)) paste0(type, ":") else ""
    paste0(prefix, p$name[i], " = ", p$raw_value[i],
           if (nzchar(p$comment[i])) paste0(" # ", p$comment[i]) else "")
  }, character(1))
}

.topas_from_lines <- function(lines, working_directory, strict = TRUE) {
  directory <- .topas_directory(working_directory)
  file <- tempfile(fileext = ".txt")
  on.exit(unlink(file), add = TRUE)
  writeLines(lines, file, useBytes = TRUE)
  x <- read_topas_input(file, include_base = "working_directory",
                        working_directory = directory, strict = strict)
  original <- normalizePath(file, winslash = "/", mustWork = TRUE)
  for (table in names(x)) {
    if (!data.table::is.data.table(x[[table]])) next
    for (column in intersect(c("file", "source_file", "parent_file", "child_file"), names(x[[table]]))) {
      values <- x[[table]][[column]]
      values[!is.na(values) & values == original] <- "<memory>"
      data.table::set(x[[table]], j = column, value = values)
    }
  }
  x$metadata$main_file <- NA_character_
  x$metadata$origin <- "memory"
  .topas_as_simulation(x)
}

#' Read a TOPAS Simulation
#'
#' Parse a parameter file and its include graph into a topas_simulation object.
#' @param file Main TOPAS input file.
#' @param working_directory Simulation working directory; defaults to the main file's directory.
#' @param include_base Resolve includes against the working directory or each containing file.
#' @param ... Other arguments passed to read_topas_input().
#' @return A topas_simulation inheriting from topas_input, with the original inventory fields.
#' @export
read_topas_simulation <- function(file, working_directory = dirname(file),
                                  include_base = c("working_directory", "file"), ...) {
  directory <- .topas_directory(working_directory)
  .topas_as_simulation(read_topas_input(file, include_base = match.arg(include_base),
    working_directory = directory, ...))
}

#' Create a TOPAS Simulation
#'
#' Construct an input object from typed parameter specifications or an existing parameter table.
#' @param parameters Nonempty named list of values or specifications containing value,
#'   type and unit, or raw and type. A simulation or inventory parameters table is also accepted.
#' @param working_directory Directory used for relative external data paths;
#'   cloning a full simulation preserves its recorded directory unless overridden.
#' @param strict Stop on input inventory errors.
#' @return A topas_simulation object. No simulation files are written to the working directory.
#' @details Numeric doubles infer u, integers infer i, logicals infer b, and strings
#'   infer s. Supplying unit infers d; vectors infer the corresponding v type.
#'   Set type explicitly when required. Raw expressions are never executed as R.
#' @export
create_topas_simulation <- function(parameters, working_directory = getwd(), strict = TRUE) {
  .topas_flag(strict, "strict")
  if (inherits(parameters, "topas_input")) {
    if (missing(working_directory)) working_directory <- parameters$metadata$working_directory
    lines <- .topas_flat_lines(parameters)
  } else if (is.data.frame(parameters)) {
    needed <- c("name", "type", "declared_type", "raw_value", "status", "comment", "changeable")
    if (!nrow(parameters) || !all(needed %in% names(parameters))) stop("Use a nonempty parameters table returned by a simulation reader.")
    shell <- list(parameters = data.table::as.data.table(parameters),
      metadata = list(complete_file_inventory = TRUE, input_errors_detected = FALSE))
    class(shell) <- c("topas_simulation", "topas_input", "list")
    lines <- .topas_flat_lines(shell)
  } else {
    if (!is.list(parameters) || !length(parameters) || is.null(names(parameters)) ||
        anyNA(names(parameters)) || any(!nzchar(names(parameters))) || anyDuplicated(tolower(names(parameters))))
      stop("parameters must be a nonempty, uniquely named list.")
    lines <- vapply(seq_along(parameters), function(i) {
      spec <- parameters[[i]]
      if (!is.list(spec)) spec <- list(value = spec)
      if (is.null(names(spec)) || anyDuplicated(names(spec)) ||
          any(!names(spec) %in% c("value", "type", "unit", "raw")))
        stop("Each specification accepts only value, type, unit or raw.")
      do.call(.topas_parameter_line, c(list(name = names(parameters)[i]), spec))
    }, character(1))
  }
  .topas_from_lines(lines, working_directory, strict)
}

#' Get a TOPAS Simulation Parameter
#' @param simulation A topas_simulation or legacy topas_input object.
#' @param name Parameter name without type prefix; matching ignores case.
#' @param raw Return the raw expression instead of a resolved value.
#' @param default Value used if absent; omitted means an error.
#' @return The typed value or raw expression.
#' @export
get_topas_parameter <- function(simulation, name, raw = FALSE, default) {
  simulation <- .topas_as_simulation(simulation)
  name <- .topas_parameter_name(name)
  if (missing(default)) topas_get(simulation, name, raw = raw) else
    topas_get(simulation, name, raw = raw, default = default)
}

#' Set a TOPAS Simulation Parameter
#' @param simulation A topas_simulation or legacy topas_input object.
#' @param name Parameter name without a type prefix.
#' @param value New literal value; omitted when supplying raw.
#' @param type TOPAS type code; for an existing parameter, defaults to its known type.
#' @param unit Length, energy or other unit for dimensioned literals.
#' @param raw One unevaluated TOPAS expression instead of a literal value.
#' @return A new topas_simulation. Source files and the input object are not edited.
#' @details Produces a normalized inventory. Self-inheritance and inheritedValue
#'   expressions cannot currently be flattened and cause an explicit error.
#' @export
set_topas_parameter <- function(simulation, name, value = NULL, type = NULL, unit = NULL, raw = NULL) {
  name <- .topas_parameter_name(name)
  simulation <- .topas_as_simulation(simulation)
  lines <- .topas_flat_lines(simulation)
  row <- match(tolower(name), simulation$parameters$key)
  if (!is.na(row)) {
    if (is.null(type) && nzchar(simulation$parameters$type[row])) {
      type <- .topas_parameter_type(simulation, row)
    }
    if (is.null(raw) && is.null(unit) && !is.null(type) && substr(type, 1L, 1L) == "d") {
      original_unit <- simulation$parameters$unit[row]
      if (!is.na(original_unit)) unit <- original_unit
    }
  }
  replacement <- .topas_parameter_line(name, value, type, unit, raw)
  if (is.na(row)) lines <- c(lines, replacement) else lines[row] <- replacement
  .topas_from_lines(lines, simulation$metadata$working_directory)
}

#' Write a TOPAS Simulation Input
#' @param simulation A topas_simulation or legacy topas_input object.
#' @param file Destination text file; its parent directory must exist.
#' @param overwrite Explicitly allow replacement of an existing file.
#' @return Invisibly the absolute output path.
#' @details Writes a normalized, flat snapshot of effective declarations, preserving
#'   raw expressions. Include layout and physical formatting are not reproduced.
#'   InheritedValue and self-inheritance expressions are rejected. External data
#'   paths are unchanged; retain the original working directory when running.
#' @export
write_topas_simulation <- function(simulation, file, overwrite = FALSE) {
  lines <- .topas_flat_lines(simulation)
  target <- .topas_target(file)
  .topas_check_targets(target, overwrite)
  writeLines(c("# Written by ROpenTOPAS: normalized effective parameters", lines), target, useBytes = TRUE)
  invisible(target)
}

#' Run an OpenTOPAS Simulation
#' @param simulation A topas_simulation or legacy topas_input object.
#' @param executable OpenTOPAS executable path or command name.
#' @param working_directory Run directory; defaults to the object's recorded directory.
#' @param input_file Optional generated input path; default is a unique file in the run directory.
#' @param dry_run Return a launch plan without writing files or launching a process.
#' @param overwrite Allow replacing the generated input and log files.
#' @return A topas_run containing the command, paths, exit status and simulation.
#' @details Runs synchronously and keeps separate stdout and stderr logs. The R
#'   working directory is restored after execution. Nonzero exit status produces
#'   a warning and remains available in the returned object. Dry runs need no executable.
#' @export
run_topas_simulation <- function(simulation, executable = "topas", working_directory = NULL,
                                 input_file = NULL, dry_run = FALSE, overwrite = FALSE) {
  simulation <- .topas_as_simulation(simulation)
  .topas_flag(dry_run, "dry_run")
  .topas_flag(overwrite, "overwrite")
  if (is.null(working_directory)) working_directory <- simulation$metadata$working_directory
  directory <- .topas_directory(working_directory)
  if (is.null(input_file)) input_file <- tempfile("ROpenTOPAS_", tmpdir = directory, fileext = ".txt")
  input_file <- .topas_target(input_file)
  if (!is.character(executable) || length(executable) != 1L || is.na(executable) || !nzchar(executable))
    stop("executable must be one nonempty command or path.")
  resolved <- unname(Sys.which(executable))
  if (!nzchar(resolved) && file.exists(path.expand(executable)))
    resolved <- normalizePath(path.expand(executable), winslash = "/", mustWork = TRUE)
  if (!nzchar(resolved) && !dry_run) stop("OpenTOPAS executable not found: ", executable)
  if (!nzchar(resolved)) resolved <- executable
  lines <- .topas_flat_lines(simulation)
  paths <- c(input = input_file, stdout = paste0(input_file, ".stdout.log"),
             stderr = paste0(input_file, ".stderr.log"))
  .topas_check_targets(paths, overwrite)
  answer <- list(simulation = simulation, executable = resolved, args = input_file,
    command = paste(shQuote(resolved), shQuote(input_file)), working_directory = directory,
    files = paths, dry_run = dry_run, status = NA_integer_, input_lines = lines)
  class(answer) <- "topas_run"
  if (dry_run) return(answer)
  write_topas_simulation(simulation, input_file, overwrite = overwrite)
  old <- getwd()
  on.exit(setwd(old), add = TRUE)
  setwd(directory)
  answer$status <- system2(resolved, args = shQuote(input_file), stdout = paths[["stdout"]],
                           stderr = paths[["stderr"]], wait = TRUE)
  if (answer$status != 0L) warning("OpenTOPAS exited with status ", answer$status,
                                  "; inspect the returned stdout/stderr logs.", call. = FALSE)
  answer
}

#' Print a TOPAS Simulation
#' @param x A topas_simulation object.
#' @param ... Passed to the legacy inventory printer.
#' @return Invisibly x.
#' @method print topas_simulation
#' @export
print.topas_simulation <- function(x, ...) {
  display <- x
  if (is.null(display$metadata$main_file) || is.na(display$metadata$main_file))
    display$metadata$main_file <- "<memory>"
  print.topas_input(display, ...)
  invisible(x)
}

#' Print a TOPAS Run or Launch Plan
#' @param x A topas_run object.
#' @param ... Unused.
#' @return Invisibly x.
#' @method print topas_run
#' @export
print.topas_run <- function(x, ...) {
  cat(if (x$dry_run) "OpenTOPAS launch plan\n" else "OpenTOPAS run\n")
  cat("Command:", x$command, "\nDirectory:", x$working_directory, "\n")
  if (!x$dry_run) cat("Exit status:", x$status, "\n")
  invisible(x)
}
