#' Read Cartesian OpenTOPAS Scorer CSV Files
#'
#' Read spatial scorers with multiple Report values and optional energy or
#' time binning. Supports explicit XYZ indices, one flat spatial index, or
#' an implicit complete spatial grid, as in neutron_spectrum.csv.
#'
#' @param file A CSV path, or a ZIP containing a CSV.
#' @param member CSV member to read from a ZIP; required if several exist.
#' @param format "wide" (one row per voxel) or "long" (one row per voxel
#'   and extra-bin combination, with Report statistics in separate columns).
#' @param TransX,TransY,TransZ TOPAS component translations; default zero.
#' @param RotX,RotY,RotZ TOPAS component frame rotations; default zero.
#' @param coordinate_unit Output length unit. Default "mm".
#' @param translation_unit Translation unit; NULL uses coordinate_unit.
#' @param angle_unit "deg" or "rad" for all placements.
#' @param parents List of parent placement lists, nearest parent first.
#'   Each uses TransX/Y/Z and RotX/Y/Z, with omitted values zero.
#' @param index_mode "auto", "implicit", "single", or "xyz".
#' @param spatial_order Spatial-index order, fastest first. TOPAS's usual
#'   Cartesian linear index uses c("z", "y", "x").
#' @param voxel_order Voxel-ID order, fastest first. Default c("x", "y", "z").
#'   Independent of spatial_order, which decodes the input file.
#' @param voxel_id_start First assigned voxel ID: 0 or 1. Default 0.
#' @param extra_order Extra dimensions, fastest first, excluding Report
#'   (Report always varies fastest). Required when BOTH energy and time
#'   appear, since joint ordering was not verified against a core writer.
#' @param extra_bins Optional list indexed by "energy" and/or "time".
#'   Each item supplies edges (finite increasing), unit, and optionally
#'   spacing ("linear" or "log"), meaning, and no_incident ("none",
#'   "first", or "last"). Overrides the corresponding header parsing.
#'   Joint binning must actually be present in the file, not inferred.
#' @param value_names Optional Report names overriding the header.
#' @param keep_special Keep underflow, overflow and no-incident categories.
#' @param drop_zero Remove zero-score data. In wide format, remove a voxel
#'   only if all selected bins are zero in zero_by reports. In long format,
#'   remove each zero voxel/bin combination. Default FALSE.
#' @param zero_by Report(s) used for zero testing. "auto" prefers Sum, falling
#'   back to Mean. Supply "Sum", "Mean", or c("Sum", "Mean") explicitly.
#'   Matching is case-insensitive. A row is removed only when every chosen
#'   value is exactly zero. Other reports such as Histories are ignored.
#'   NA and nonfinite values are retained, not treated as zero.
#' @param drop_empty_bins Remove a complete extra-bin combination if its
#'   zero_by values are zero across every selected voxel. Applies to wide
#'   and long output. Default FALSE. Does not merge or renumber bins.
#' @param voxel_filter Optional function(data.table) returning one nonmissing
#'   logical per voxel; applied before expanding extra bins.
#' @param bin_filter Optional function(bin_map) returning one nonmissing
#'   logical per extra-bin combination, applied before long expansion.
#' @param show_progress Show fread progress.
#'
#' @details
#' Header units of scored quantities are preserved; scores are not divided
#' by energy/time-bin widths. Energy/time bounds remain in header units.
#' Unbounded bins have infinite bounds and NA midpoints. Unbinned axes
#' have NA bounds. No-incident bins have NA energy bounds.
#'
#' Local voxel centres are relative to the centre of the Cartesian grid.
#' For a placement, F = Rz %*% Ry %*% Rx and p_parent = t(F) p_local + T.
#' Parent placements are applied outward. This does not read parameter
#' files, resolve time features, or infer geometry-specific grid offsets.
#'
#' Wide output is recommended for large files. In long format, coordinates
#' are repeated for each retained extra-bin combination. Sparse implicit
#' grids are rejected because their missing voxel indices are ambiguous.
#'
#' Voxel IDs do not change row order. Spatial indices ix/iy/iz remain
#' zero-based for either ID convention. Filtering preserves the full-grid
#' IDs, so gaps can occur. Long output repeats IDs across extra bins.
#'
#' @return A data.table. Attributes topas_header, topas_grid, topas_bin_map,
#'   topas_column_map, topas_quantity, topas_transform, and coordinate_unit
#'   retain metadata. Wide score columns are indexed by topas_column_map.
#'   topas_bin_map$selected records which combinations survive bin filtering.
#'   topas_zero_filter records the zero-filter settings.
#'   For active extra axes, energy_unit, energy_meaning, time_unit, and
#'   time_meaning are scalar attributes, not repeated data columns.
#'   The corresponding fields are also omitted from topas_bin_map.
#'   Access them with attr(result, "energy_unit"), for example.
#'
#' @examples
#' \dontrun{
#' x <- read_topas_binned_csv("neutron_spectrum.zip")
#' attr(x, "topas_bin_map")
#' attr(x, "energy_unit")
#' attr(x, "energy_meaning")
#' y <- read_topas_binned_csv("dose.csv", RotY = 30, TransZ = 100)
#' }
#' @export
read_topas_binned_csv <- function(
    file, member = NULL, format = c("wide", "long"),
    TransX = 0, TransY = 0, TransZ = 0,
    RotX = 0, RotY = 0, RotZ = 0,
    coordinate_unit = "mm", translation_unit = NULL,
    angle_unit = c("deg", "rad"), parents = NULL,
    index_mode = c("auto", "implicit", "single", "xyz"),
    spatial_order = c("z", "y", "x"),
    voxel_order = c("x", "y", "z"), voxel_id_start = 0L,
    extra_order = NULL,
    extra_bins = NULL, value_names = NULL,
    keep_special = TRUE, drop_zero = FALSE,
    zero_by = "auto", drop_empty_bins = FALSE,
    voxel_filter = NULL, bin_filter = NULL, show_progress = TRUE) {
  
  if (!requireNamespace("data.table", quietly = TRUE))
    stop("Install data.table.")
  format <- match.arg(format)
  index_mode <- match.arg(index_mode)
  angle_unit <- match.arg(angle_unit)
  for (flag in list(drop_zero = drop_zero, drop_empty_bins = drop_empty_bins))
    if (!is.logical(flag) || length(flag) != 1L || is.na(flag))
      stop("drop_zero and drop_empty_bins must be single nonmissing logicals.")
  if (!file.exists(file)) stop("File not found: ", file)
  if (!identical(sort(spatial_order), c("x", "y", "z")))
    stop("spatial_order must contain x, y, z exactly once.")
  if (!identical(sort(voxel_order), c("x", "y", "z")))
    stop("voxel_order must contain x, y, z exactly once.")
  if (!is.numeric(voxel_id_start) || length(voxel_id_start) != 1L ||
      is.na(voxel_id_start) || !voxel_id_start %in% c(0, 1))
    stop("voxel_id_start must be 0 or 1.")
  if (!is.null(extra_bins) &&
      (!is.list(extra_bins) || is.null(names(extra_bins)) ||
       any(!names(extra_bins) %in% c("energy", "time"))))
    stop("extra_bins must be a named list of energy and/or time specifications.")
  units <- c(nm = 1e-6, um = 1e-3, mm = 1, cm = 10, m = 1000)
  if (is.null(translation_unit)) translation_unit <- coordinate_unit
  if (!coordinate_unit %in% names(units) ||
      !translation_unit %in% names(units)) stop("Unsupported length unit.")
  
  # Extract only the selected ZIP member to a temporary file.
  if (grepl("\\.zip$", file, ignore.case = TRUE)) {
    entries <- utils::unzip(file, list = TRUE)$Name
    if (is.null(member)) {
      choices <- entries[grepl("\\.csv$", entries, ignore.case = TRUE)]
      if (length(choices) != 1L)
        stop("Specify member; the ZIP does not contain exactly one CSV.")
      member <- choices
    }
    if (!member %in% entries) stop("ZIP member not found: ", member)
    path <- tempfile(fileext = ".csv")
    on.exit(unlink(path), add = TRUE)
    input <- unz(file, member, open = "rb")
    output <- base::file(path, open = "wb")
    tryCatch({
      repeat {
        block <- readBin(input, what = "raw", n = 8L * 1024L * 1024L)
        if (!length(block)) break
        writeBin(block, output)
      }
    }, finally = { close(input); close(output) })
    file <- path
  }
  
  # Read the preamble without loading the whole CSV into character memory.
  input <- base::file(file, open = "rt")
  header <- character()
  skipped <- 0L
  tryCatch({
    repeat {
      line <- readLines(input, n = 1L, warn = FALSE)
      if (!length(line)) stop("No data rows found.")
      if (grepl("^\\s*#", line) || !nzchar(trimws(line))) {
        header <- c(header, line)
        skipped <- skipped + 1L
      } else break
    }
  }, finally = close(input))
  
  capture <- function(pattern, text) {
    hit <- regmatches(text, regexec(pattern, text, perl = TRUE))
    Filter(function(x) length(x) > 1L, hit)
  }
  number <- "([+\\-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+\\-]?[0-9]+)?)"
  normalize_unit <- function(x) gsub("[\u00b5\u03bc]", "u", x)
  
  # Cartesian spatial metadata are mandatory for the coordinate calculation.
  grid <- data.table::rbindlist(lapply(c("X", "Y", "Z"), function(axis) {
    m <- capture(paste0("^\\s*#\\s*", axis,
                        "\\s+in\\s+(\\d+)\\s+bins?\\s+of\\s+", number, "\\s+(\\S+)"), header)
    if (length(m) != 1L) stop("Cannot parse Cartesian axis ", axis)
    m <- m[[1L]]
    u <- normalize_unit(m[4L])
    if (!u %in% names(units)) stop("Unsupported grid unit: ", u)
    n <- as.numeric(m[2L]); width <- as.numeric(m[3L])
    if (!is.finite(n) || n < 1 || !is.finite(width) || width <= 0)
      stop("Invalid Cartesian bin definition.")
    data.table::data.table(axis = tolower(axis), n_bins = n,
                           bin_width = width * units[[u]] / units[[coordinate_unit]],
                           header_width = width, header_unit = u)
  }))
  dims <- stats::setNames(grid$n_bins, grid$axis)
  nvox <- prod(dims)
  
  report <- capture("^\\s*#\\s*(.*?)\\s*\\(\\s*(.*?)\\s*\\)\\s*:\\s*(.*?)\\s*$", header)
  if (length(report) != 1L) stop("Cannot identify one scored-quantity definition.")
  report <- report[[1L]]
  if (is.null(value_names))
    value_names <- strsplit(trimws(report[4L]), "[,[:space:]]+", perl = TRUE)[[1L]]
  if (!length(value_names) || anyNA(value_names) || any(!nzchar(value_names)) ||
      anyDuplicated(value_names)) stop("Invalid Report names.")
  
  zero_reports <- character()
  if (drop_zero || drop_empty_bins) {
    if (identical(zero_by, "auto")) {
      preference <- match(c("sum", "mean"), tolower(value_names))
      preference <- preference[!is.na(preference)]
      if (!length(preference))
        stop("Zero filtering requires a Sum or Mean report, or explicit zero_by.")
      zero_reports <- value_names[preference[1L]]
    } else {
      if (!is.character(zero_by) || !length(zero_by) || anyNA(zero_by))
        stop("zero_by must be 'auto' or nonmissing Report names.")
      matched <- match(tolower(zero_by), tolower(value_names))
      if (anyNA(matched)) stop("zero_by contains a Report absent from this CSV.")
      zero_reports <- unique(value_names[matched])
    }
  }
  
  # Parse one extra axis, or use explicit edges if the header is insufficient.
  parse_extra <- function(axis) {
    specification <- extra_bins[[axis]]
    lines <- header[grepl("^\\s*#\\s*Binned by", header, ignore.case = TRUE)]
    lines <- lines[grepl(if (axis == "energy") "energy" else "time", lines,
                         ignore.case = TRUE)]
    if (is.null(specification) && !length(lines)) return(NULL)
    if (length(lines) > 1L) stop("Multiple header definitions for ", axis)
    meaning <- if (length(lines)) sub("^\\s*#\\s*", "", lines) else axis
    spacing <- "linear"
    special <- "none"
    if (!is.null(specification)) {
      edges <- specification$edges
      u <- specification$unit
      if (!is.null(specification$spacing)) spacing <- specification$spacing
      if (!is.null(specification$meaning)) meaning <- specification$meaning
      if (!is.null(specification$no_incident)) special <- specification$no_incident
    } else {
      n <- capture("in\\s+(\\d+)\\s+(?:logarithmic\\s+)?bins?", lines)
      lo <- capture(paste0("from\\s+", number, "\\s+(\\S+)"), lines)
      hi <- capture(paste0("to\\s+", number, "\\s+(\\S+)"), lines)
      if (length(n) != 1L || length(lo) != 1L || length(hi) != 1L)
        stop("Cannot reconstruct ", axis, " edges. Supply extra_bins$", axis,
             " = list(edges = ..., unit = ...).")
      n <- as.integer(n[[1L]][2L])
      minimum <- as.numeric(lo[[1L]][2L]); maximum <- as.numeric(hi[[1L]][2L])
      u <- lo[[1L]][3L]
      if (u != hi[[1L]][3L]) stop("Mixed units within extra-axis range.")
      if (grepl("log", lines, ignore.case = TRUE)) spacing <- "log"
      if (n < 1L || !is.finite(minimum) || !is.finite(maximum) || maximum <= minimum)
        stop("Invalid extra-axis range.")
      if (spacing == "log") {
        if (minimum <= 0) stop("Logarithmic bins require positive edges.")
        edges <- exp(seq(log(minimum), log(maximum), length.out = n + 1L))
        edges[c(1L, length(edges))] <- c(minimum, maximum)
      } else edges <- seq(minimum, maximum, length.out = n + 1L)
      if (axis == "energy" && any(grepl("no incident track", header,
                                        ignore.case = TRUE))) {
        if (any(grepl("first bin.*no incident track", header, ignore.case = TRUE))) {
          special <- "first"
        } else {
          stop("No-incident category ordering is unclear. Supply extra_bins$energy",
               " with edges, unit, and no_incident = 'first' or 'last'.")
        }
      }
    }
    if (!is.numeric(edges) || length(edges) < 2L || any(!is.finite(edges)) ||
        any(diff(edges) <= 0) || length(u) != 1L || is.na(u) || !nzchar(u) ||
        !spacing %in% c("linear", "log") || !special %in% c("none", "first", "last"))
      stop("Invalid ", axis, " specification.")
    if (axis == "time" && special != "none") stop("No-incident is an energy category.")
    if (spacing == "log" && any(edges <= 0)) stop("Invalid logarithmic edges.")
    n <- length(edges) - 1L
    d <- data.table::data.table(
      bin = 0:(n + 1L),
      kind = c("underflow", rep("regular", n), "overflow"),
      low = c(-Inf, head(edges, -1L), tail(edges, 1L)),
      high = c(edges[1L], tail(edges, -1L), Inf),
      mid = NA_real_, unit = normalize_unit(u), meaning = meaning)
    centres <- if (spacing == "log") sqrt(head(edges, -1L)) * sqrt(tail(edges, -1L)) else
      head(edges, -1L) + diff(edges) / 2
    d[2:(n + 1L), mid := centres]
    if (special != "none") {
      unknown <- data.table::data.table(bin = NA_integer_, kind = "no_incident",
                                        low = NA_real_, high = NA_real_, mid = NA_real_,
                                        unit = normalize_unit(u), meaning = meaning)
      if (special == "first") {
        d[, bin := bin + 1L]; unknown[, bin := 0L]
        d <- data.table::rbindlist(list(unknown, d))
      } else {
        unknown[, bin := n + 2L]; d <- data.table::rbindlist(list(d, unknown))
      }
    }
    d[, width := high - low]
    data.table::setnames(d, names(d), paste0(axis, "_", names(d)))
    d
  }
  axes <- list(energy = parse_extra("energy"), time = parse_extra("time"))
  active <- names(axes)[!vapply(axes, is.null, logical(1))]
  
  # Store axis-wide descriptions once, rather than repeating them per bin.
  axis_metadata <- list()
  for (axis in active) {
    fields <- paste0(axis, c("_unit", "_meaning"))
    for (field in fields) {
      value <- unique(axes[[axis]][[field]])
      if (length(value) != 1L || is.na(value))
        stop("Expected one metadata value for ", field)
      axis_metadata[[field]] <- value
    }
    axes[[axis]][, (fields) := NULL]
  }
  if (length(active) == 2L && is.null(extra_order))
    stop("Both energy and time are present. Supply verified extra_order, fastest first;",
         " this reader does not guess joint column ordering.")
  if (is.null(extra_order)) extra_order <- active
  if (!identical(sort(extra_order), sort(active)))
    stop("extra_order must contain each active extra axis exactly once.")
  
  # Each map row describes one extra-bin combination, including special bins.
  bin_map <- data.table::data.table(extra_id = 1L)
  if (length(active)) {
    sizes <- vapply(axes[extra_order], nrow, integer(1))
    n_extra <- prod(sizes)
    bin_map <- data.table::data.table(extra_id = seq_len(n_extra))
    stride <- 1
    for (axis in extra_order) {
      at <- ((bin_map$extra_id - 1) %/% stride) %% nrow(axes[[axis]]) + 1L
      bin_map <- cbind(bin_map, axes[[axis]][at])
      stride <- stride * nrow(axes[[axis]])
    }
  }
  n_extra <- nrow(bin_map)
  n_reports <- length(value_names)
  n_values <- n_extra * n_reports
  
  # Report varies fastest within each extra-bin combination.
  column_map <- data.table::data.table(
    value_position = seq_len(n_values),
    extra_id = rep(bin_map$extra_id, each = n_reports),
    report = rep(value_names, times = n_extra))
  column_map[, column := if (length(active)) {
    paste0(report, "__b", extra_id)
  } else report]
  reserved <- c("voxel_id", "ix", "iy", "iz", "x_local", "y_local", "z_local",
                "x", "y", "z", names(bin_map))
  if (any(column_map$column %in% reserved) || anyDuplicated(column_map$column) ||
      any(value_names %in% reserved)) stop("Report names conflict with coordinate names.")
  
  raw <- data.table::fread(file = file, skip = skipped, header = FALSE,
                           sep = ",", fill = FALSE, showProgress = show_progress)
  if (any(!vapply(raw, is.numeric, logical(1))))
    stop("Expected a numeric TOPAS data body without a CSV title row.")
  if (index_mode == "auto") {
    difference <- ncol(raw) - n_values
    index_mode <- switch(as.character(difference), "0" = "implicit",
                         "1" = "single", "3" = "xyz",
                         stop("Column count does not match Report and extra-bin definitions."))
  }
  n_index <- switch(index_mode, implicit = 0L, single = 1L, xyz = 3L)
  if (ncol(raw) != n_values + n_index) stop("Unexpected number of CSV columns.")
  decode <- function(id) {
    columns <- list(); stride <- 1
    for (axis in spatial_order) {
      columns[[paste0("i", axis)]] <- as.integer((id %/% stride) %% dims[[axis]])
      stride <- stride * dims[[axis]]
    }
    data.table::as.data.table(columns)[, c("ix", "iy", "iz"), with = FALSE]
  }
  if (index_mode == "implicit") {
    if (nrow(raw) != nvox) stop("Implicit indexing requires a complete spatial grid.")
    id <- seq_len(nrow(raw)) - 1
    position <- decode(id)
  } else if (index_mode == "single") {
    id <- raw[[1L]]
    if (any(!is.finite(id)) || any(id < 0 | id >= nvox | id != floor(id)) ||
        anyDuplicated(id)) stop("Invalid or repeated spatial indices.")
    position <- decode(id)
    raw[, (1L) := NULL]
  } else {
    position <- raw[, 1:3, with = FALSE]
    data.table::setnames(position, c("ix", "iy", "iz"))
    for (axis in names(dims)) {
      v <- position[[paste0("i", axis)]]
      if (any(!is.finite(v)) || any(v < 0 | v >= dims[[axis]] | v != floor(v)))
        stop("Invalid ", axis, " indices.")
    }
    if (anyDuplicated(position)) stop("Repeated spatial coordinates.")
    id <- numeric(nrow(position)); stride <- 1
    for (axis in spatial_order) {
      id <- id + position[[paste0("i", axis)]] * stride
      stride <- stride * dims[[axis]]
    }
    raw[, (1:3) := NULL]
  }
  data.table::setnames(raw, column_map$column)
  # Assign output IDs independently of the input file's storage order.
  output_id <- rep(as.numeric(voxel_id_start), nrow(position))
  stride <- 1
  for (axis in voxel_order) {
    output_id <- output_id + position[[paste0("i", axis)]] * stride
    stride <- stride * dims[[axis]]
  }
  position[, voxel_id := output_id]
  data.table::setcolorder(position, c("voxel_id", "ix", "iy", "iz"))
  for (j in 1:3)
    data.table::set(position, j = paste0(grid$axis[j], "_local"),
                    value = (position[[paste0("i", grid$axis[j])]] + 0.5 - grid$n_bins[j] / 2) *
                      grid$bin_width[j])
  
  # Reproduce TOPAS's passive placement convention.
  placement_matrix <- function(p) {
    names_allowed <- c("TransX", "TransY", "TransZ", "RotX", "RotY", "RotZ")
    if (!is.list(p) || (length(p) && (is.null(names(p)) ||
                                      any(!names(p) %in% names_allowed) || anyDuplicated(names(p)))))
      stop("Invalid placement list.")
    v <- stats::setNames(rep(0, 6), names_allowed)
    for (name in names(p)) {
      if (!is.numeric(p[[name]]) || length(p[[name]]) != 1 || !is.finite(p[[name]]))
        stop("Invalid placement value: ", name)
      v[name] <- p[[name]]
    }
    a <- unname(v[4:6]) * if (angle_unit == "deg") pi / 180 else 1
    cx <- cos(a[1]); sx <- sin(a[1]); cy <- cos(a[2]); sy <- sin(a[2])
    cz <- cos(a[3]); sz <- sin(a[3])
    Rx <- matrix(c(1,0,0, 0,cx,-sx, 0,sx,cx), 3, byrow = TRUE)
    Ry <- matrix(c(cy,0,sy, 0,1,0, -sy,0,cy), 3, byrow = TRUE)
    Rz <- matrix(c(cz,-sz,0, sz,cz,0, 0,0,1), 3, byrow = TRUE)
    H <- diag(4)
    H[1:3, 1:3] <- t(Rz %*% Ry %*% Rx)
    H[1:3, 4] <- unname(v[1:3]) * units[[translation_unit]] / units[[coordinate_unit]]
    H
  }
  H <- placement_matrix(list(TransX = TransX, TransY = TransY, TransZ = TransZ,
                             RotX = RotX, RotY = RotY, RotZ = RotZ))
  if (!is.null(parents)) {
    if (!is.list(parents)) stop("parents must be a list of placement lists.")
    for (p in parents) H <- placement_matrix(p) %*% H
  }
  local_names <- paste0(c("x", "y", "z"), "_local")
  for (j in 1:3) {
    transformed <- rep(H[j, 4], nrow(position))
    for (k in 1:3) transformed <- transformed + H[j, k] * position[[local_names[k]]]
    data.table::set(position, j = c("x", "y", "z")[j], value = transformed)
  }
  
  filter_rows <- function(fun, data, what) {
    take <- fun(data)
    if (!is.logical(take) || length(take) != nrow(data) || anyNA(take))
      stop(what, " must return one nonmissing logical per row.")
    which(take)
  }
  if (!is.null(voxel_filter)) {
    selected <- filter_rows(voxel_filter, position, "voxel_filter")
    position <- position[selected]; raw <- raw[selected]
  }
  chosen_bins <- rep(TRUE, nrow(bin_map))
  if (!keep_special)
    for (axis in active)
      chosen_bins <- chosen_bins & bin_map[[paste0(axis, "_kind")]] == "regular"
  if (!is.null(bin_filter)) {
    selected <- filter_rows(bin_filter, bin_map, "bin_filter")
    chosen_bins <- chosen_bins & seq_len(nrow(bin_map)) %in% selected
  }
  map_selected <- column_map[extra_id %in% bin_map$extra_id[chosen_bins]]
  if (!nrow(map_selected)) stop("No extra-bin combinations were selected.")
  # A value is retained if it is nonzero or unknown; NA is not zero.
  nonzero_rows <- function(data, columns) {
    take <- rep(FALSE, nrow(data))
    for (column in columns) {
      v <- data[[column]]
      take <- take | is.na(v) | v != 0
    }
    take
  }
  
  # For wide output, zero testing spans all currently selected bins.
  if (drop_zero && format == "wide") {
    test_columns <- map_selected[report %in% zero_reports, column]
    take <- nonzero_rows(raw, test_columns)
    position <- position[take]
    raw <- raw[take]
  }
  
  # Optionally remove globally empty extra-bin combinations.
  if (drop_empty_bins) {
    for (bin_id in bin_map$extra_id[chosen_bins]) {
      test_columns <- column_map[
        extra_id == bin_id & report %in% zero_reports, column]
      if (!any(nonzero_rows(raw, test_columns))) chosen_bins[bin_id] <- FALSE
    }
    map_selected <- column_map[extra_id %in% bin_map$extra_id[chosen_bins]]
  }
  if (format == "wide") {
    if (nrow(map_selected)) {
      result <- cbind(position, raw[, map_selected$column, with = FALSE])
    } else {
      result <- data.table::copy(position)
    }
  } else {
    estimate <- nrow(position) * sum(chosen_bins)
    if (estimate > 1e7)
      warning("Long output may contain ", format(estimate, scientific = FALSE),
              " rows. Consider wide format or voxel_filter/bin_filter.")
    pieces <- vector("list", sum(chosen_bins))
    selected_ids <- bin_map$extra_id[chosen_bins]
    for (i in seq_along(selected_ids)) {
      bin_id <- selected_ids[i]
      cols <- column_map[extra_id == bin_id, column]
      values <- data.table::copy(raw[, cols, with = FALSE])
      data.table::setnames(values, value_names)
      take <- rep(TRUE, nrow(values))
      if (drop_zero) {
        take <- nonzero_rows(values, zero_reports)
        values <- values[take]
      }
      piece <- cbind(position[take], values)
      for (name in names(bin_map))
        data.table::set(piece, j = name, value = rep(bin_map[[name]][bin_id], nrow(piece)))
      pieces[[i]] <- piece
    }
    if (length(pieces)) {
      result <- data.table::rbindlist(pieces, use.names = TRUE)
    } else {
      # Preserve a valid, typed schema even if all bins were removed.
      values <- data.table::copy(raw[0L, column_map$column[seq_len(n_reports)],
                                     with = FALSE])
      data.table::setnames(values, value_names)
      result <- cbind(position[0L], values, bin_map[0L])
    }
  }
  bin_map[, selected := chosen_bins]
  data.table::setattr(result, "topas_zero_filter", list(
    drop_zero = drop_zero, reports = zero_reports,
    drop_empty_bins = drop_empty_bins))
  for (field in names(axis_metadata))
    data.table::setattr(result, field, axis_metadata[[field]])
  data.table::setattr(result, "topas_header", header)
  data.table::setattr(result, "topas_grid", grid)
  data.table::setattr(result, "topas_bin_map", bin_map)
  data.table::setattr(result, "topas_column_map", map_selected)
  data.table::setattr(result, "topas_quantity", list(name = report[2L], unit = report[3L]))
  data.table::setattr(result, "topas_transform", H)
  data.table::setattr(result, "coordinate_unit", coordinate_unit)
  data.table::setattr(result, "spatial_order", spatial_order)
  data.table::setattr(result, "voxel_order", voxel_order)
  data.table::setattr(result, "voxel_id_start", voxel_id_start)
  data.table::setattr(result, "extra_order", extra_order)
  result
}
