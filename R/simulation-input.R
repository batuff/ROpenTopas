#' Read an OpenTOPAS Simulation Parameter File
#'
#' Build an auditable inventory of parameters declared in an input file and
#' its include graph. No TOPAS executable or external simulation data are read.
#'
#' @param file Main TOPAS parameter file.
#' @param include_base Resolve relative includes against the containing file
#'   ("file", default) or working_directory. Choose the convention used by
#'   your installation and directory layout; there is no fallback search.
#' @param working_directory Base for include_base = "working_directory".
#' @param defaults_files Optional ordinary TOPAS parameter files containing
#'   defaults for your installation. These are lower priority than the main
#'   file's include graph. No version-dependent defaults are invented.
#' @param strict Stop on missing files, syntax errors, duplicate definitions,
#'   conflicting sibling definitions, or incompatible inherited types.
#'   FALSE returns the inventory plus issues. Default TRUE.
#' @param resolve_aliases Resolve literals and simple parameter aliases.
#'   Arithmetic and inheritedValue expressions remain symbolic.
#' @param keep_lines Preserve physical source lines in simulation$lines.
#'
#' @details
#' Parameter keys are case-insensitive; quoted string values retain case.
#' A containing file overrides included definitions regardless of statement
#' position. Sibling conflicts are not resolved by include order. Definition
#' history and source locations are preserved. This is an input inventory,
#' not a full TOPAS grammar/type/runtime validator.
#'
#' All raw expressions are retained. Scalars and literal vectors are typed;
#' simple aliases can be resolved, including common-unit conversions. Dynamic
#' time-feature values, arithmetic, inheritedValue, unknown-unit conversion,
#' runtime-generated parameters and compiled defaults not provided by the
#' user are not evaluated. They are explicitly marked in status/detail.
#'
#' Extension parameters are retained even when their meaning is unknown.
#' Entity grouping uses declared anchor properties, with a documented path
#' heuristic otherwise. Actual geometry parenting uses Parent values, not
#' slashes inside a component name. External PHSP, DICOM, material databases,
#' geometry data and included C++ extensions are not loaded or reconstructed.
#'
#' Relative includes may list multiple paths. A quoted path may contain spaces.
#' Comments begin with # outside quotes. Blank lines are ignored. Un-commented
#' continuation lines are appended to the preceding statement; a terminal
#' backslash is also accepted as a continuation marker.
#'
#' @return A topas_input list of data.tables: parameters, definitions, includes,
#'   files, dependencies, links, entities, issues, dictionary, lines, geometries,
#'   materials, elements, isotopes, sources, physics, scorers, time_features,
#'   variance_reduction, graphics, chemistry, controls, and other. metadata is
#'   a list describing provenance, conventions, and limitations.
#'   parameters$value is a list column. Unresolved entries contain NULL.
#'
#' @examples
#' \dontrun{
#' sim <- read_topas_input("Main.txt")
#' sim$geometries
#' sim$issues
#' topas_get(sim, "So/Beam/NumberOfHistoriesInRun")
#' topas_wide(sim$geometries)
#' saveRDS(sim, "simulation.rds")
#' }
#' @export
read_topas_input <- function(file, include_base = c("file", "working_directory"),
    working_directory = getwd(), defaults_files = NULL, strict = TRUE,
    resolve_aliases = TRUE, keep_lines = TRUE) {
  if (!requireNamespace("data.table", quietly = TRUE)) stop("Install data.table.")
  include_base <- match.arg(include_base)
  canonical <- function(p) normalizePath(path.expand(p), winslash = "/", mustWork = FALSE)
  root <- canonical(file)
  working_directory <- canonical(working_directory)
  default_paths <- vapply(defaults_files, canonical, character(1))
  issues <- list(); definitions <- list(); edges <- list(); file_rows <- list()
  physical <- list(); nodes <- new.env(parent = emptyenv())
  issue <- function(severity, code, message, file = NA_character_, line = NA_integer_) {
    issues[[length(issues) + 1L]] <<- data.table::data.table(
      severity = severity, code = code, message = message, file = file, line = as.integer(line))
  }
  tokens <- function(text) {
    pattern <- '"(?:[^"\\\\]|\\\\.)*"|[^[:space:]]+'
    regmatches(text, gregexpr(pattern, text, perl = TRUE))[[1L]]
  }
  quoted <- function(x) grepl('^".*"$', x)
  unquote <- function(x) ifelse(quoted(x), substring(x, 2L, nchar(x) - 1L), x)
  split_comment <- function(text) {
    chars <- strsplit(text, "", fixed = TRUE)[[1L]]
    inside <- FALSE; escaped <- FALSE; cut <- NA_integer_
    for (i in seq_along(chars)) {
      ch <- chars[i]
      if (inside && ch == "\\" && !escaped) { escaped <- TRUE; next }
      if (ch == '"' && !escaped) inside <- !inside
      if (ch == "#" && !inside) { cut <- i; break }
      escaped <- FALSE
    }
    if (is.na(cut)) list(code = trimws(text), comment = "") else
      list(code = trimws(substr(text, 1L, cut - 1L)),
           comment = trimws(substr(text, cut + 1L, nchar(text))))
  }
  is_absolute <- function(p) grepl("^(?:/|[A-Za-z]:[/\\\\]|~|\\\\\\\\)", p, perl = TRUE)
  join_path <- function(p, parent) {
    if (is_absolute(p)) canonical(p) else canonical(file.path(parent, p))
  }
  parse_file <- function(path) {
    lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
    if (length(lines)) lines[1L] <- sub("^\ufeff", "", lines[1L])
    if (keep_lines && length(lines)) physical[[length(physical) + 1L]] <<-
      data.table::data.table(file = path, line = seq_along(lines), text = lines)
    statements <- list(); current <- NULL
    flush <- function() {
      if (!is.null(current)) statements[[length(statements) + 1L]] <<- current
    }
    for (i in seq_along(lines)) {
      part <- split_comment(lines[i])
      if (!nzchar(part$code)) next
      code <- sub("\\\\\\s*$", "", part$code, perl = TRUE)
      if (grepl("=", code, fixed = TRUE)) {
        flush()
        at <- regexpr("=", code, fixed = TRUE)[1L]
        current <- list(lhs = trimws(substr(code, 1L, at - 1L)),
          rhs = trimws(substr(code, at + 1L, nchar(code))),
          file = path, line = i, end_line = i, comment = part$comment)
      } else if (!is.null(current)) {
        current$rhs <- paste(current$rhs, code)
        current$end_line <- i
        if (nzchar(part$comment)) current$comment <- paste(current$comment, part$comment)
      } else issue("error", "orphan_line", "Text without an assignment.", path, i)
    }
    flush()
    statements
  }
  merge_maps <- function(maps) {
    out <- list()
    for (map in maps) for (key in names(map)) out[[key]] <- unique(c(out[[key]], map[[key]]))
    # A definition from an including descendant overrides its included ancestor.
    for (key in names(out)) {
      ids <- out[[key]]
      if (length(ids) > 1L) {
        owners <- vapply(ids, function(id) definitions[[id]]$file, character(1))
        obsolete <- vapply(seq_along(ids), function(i) {
          any(vapply(seq_along(ids), function(j) {
            if (i == j || owners[i] == owners[j]) return(FALSE)
            node <- get(owners[j], envir = nodes)
            owners[i] %in% node$ancestors
          }, logical(1)))
        }, logical(1))
        out[[key]] <- ids[!obsolete]
      }
    }
    out
  }
  read_node <- function(path, stack = character(), is_default = FALSE) {
    if (path %in% stack) {
      issue("error", "include_cycle", paste(c(stack, path), collapse = " -> "), path)
      return(list(map = list(), ancestors = character()))
    }
    if (exists(path, envir = nodes, inherits = FALSE)) return(get(path, envir = nodes))
    if (!file.exists(path)) {
      issue("error", "missing_file", "Parameter file not found.", path)
      return(list(map = list(), ancestors = character()))
    }
    statements <- parse_file(path)
    child_maps <- list(); ancestors <- character(); local <- list()
    for (statement in statements) {
      if (tolower(statement$lhs) == "includefile") {
        paths <- unquote(tokens(statement$rhs))
        if (!length(paths)) issue("error", "empty_include", "Empty includeFile.", path, statement$line)
        for (name in paths) {
          base <- if (include_base == "file") dirname(path) else working_directory
          child <- join_path(name, base)
          edges[[length(edges) + 1L]] <<- data.table::data.table(
            parent_file = path, child_file = child, line = statement$line,
            exists = file.exists(child))
          node <- read_node(child, c(stack, path), is_default)
          child_maps[[length(child_maps) + 1L]] <- node$map
          ancestors <- unique(c(ancestors, child, node$ancestors))
        }
      } else local[[length(local) + 1L]] <- statement
    }
    inherited <- merge_maps(child_maps)
    # Supplied default files are a separate, explicitly identified lower layer.
    if (path == root && length(default_paths)) {
      defaults <- merge_maps(lapply(default_paths, function(p) read_node(p, c(stack, path), TRUE)$map))
      inherited <- c(inherited, defaults[setdiff(names(defaults), names(inherited))])
    }
    map <- inherited; local_ids <- list()
    for (statement in local) {
      m <- regmatches(statement$lhs, regexec(
        "^(?:([A-Za-z]+)\\s*:\\s*)?([^[:space:]:]+)$", statement$lhs, perl = TRUE))[[1L]]
      if (!length(m)) {
        issue("error", "invalid_lhs", paste("Cannot parse", statement$lhs), path, statement$line)
        next
      }
      declared <- tolower(m[2L]); name <- m[3L]; key <- tolower(name)
      if (nzchar(declared) && !grepl("^[duibs](?:v)?(?:c)?$", declared, perl = TRUE))
        issue("error", "unknown_type", paste("Unknown type", declared), path, statement$line)
      previous <- inherited[[key]]
      inherited_types <- unique(vapply(previous, function(id) definitions[[id]]$type, character(1)))
      inherited_types <- inherited_types[nzchar(inherited_types)]
      type <- sub("c$", "", declared)
      if (!nzchar(type) && length(inherited_types) == 1L) type <- inherited_types
      if (nzchar(type) && length(inherited_types) && any(inherited_types != type))
        issue("error", "incompatible_type", paste("Inherited type differs for", name), path, statement$line)
      id <- length(definitions) + 1L
      definitions[[id]] <<- c(statement, list(definition_id = id, name = name, key = key,
        declared_type = declared, type = type, changeable = if (nzchar(declared))
          grepl("c$", declared) else NA, is_default = is_default,
        inherited_ids = previous))
      local_ids[[key]] <- c(local_ids[[key]], id)
      map[[key]] <- local_ids[[key]]
    }
    for (key in names(local_ids)) if (length(local_ids[[key]]) > 1L)
      issue("error", "duplicate_in_file", paste("Duplicate parameter", key), path)
    result <- list(map = map, ancestors = ancestors, is_default = is_default)
    assign(path, result, envir = nodes)
    file_rows[[length(file_rows) + 1L]] <<- data.table::data.table(
      file = path, is_default = is_default, n_statements = length(statements),
      md5 = unname(tools::md5sum(path)))
    result
  }
  main <- read_node(root)
  if (!length(definitions)) stop("No readable parameter definitions were found.")
  def <- data.table::rbindlist(lapply(definitions, function(d) data.table::data.table(
    definition_id = d$definition_id, name = d$name, parameter_key = d$key,
    declared_type = d$declared_type, type = d$type, changeable = d$changeable,
    raw_value = d$rhs, source_file = d$file, source_line = d$line,
    end_line = d$end_line, comment = d$comment, is_default = d$is_default,
    inherited_ids = list(d$inherited_ids))), fill = TRUE)
  data.table::setnames(def, "parameter_key", "key")
  for (key in names(main$map)) if (length(main$map[[key]]) > 1L)
    issue("error", "ambiguous_definition", paste("Multiple effective definitions for", key))

  # A modest unit registry permits safe alias conversion; other units stay intact.
  unit_registry <- data.table::data.table(
    unit = c("nm","um","mm","cm","m","eV","keV","MeV","GeV","ps","ns","us","ms","s",
             "min","h","deg","rad","g","mg","kg","g/cm3","mg/cm3","kg/m3","Gy","mGy","K"),
    dimension = c(rep("length",5),rep("energy",4),rep("time",7),rep("angle",2),
                  rep("mass",3),rep("density",3),rep("dose",2),"temperature"),
    factor = c(1e-6,1e-3,1,10,1000,1e-6,1e-3,1,1000,1e-3,1,1e3,1e6,1e9,
               60e9,3600e9,pi/180,1,1,1e-3,1000,1e-3,1e-6,1e-6,1,1e-3,1))
  numeric_token <- function(x) grepl("^[+\\-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+\\-]?[0-9]+)?$", x, perl = TRUE)
  integer_token <- function(x) grepl("^[+\\-]?[0-9]+$", x)
  result_value <- function(status, value = NULL, unit = NA_character_, detail = "")
    list(status = status, value = value, unit = unit, detail = detail)
  convert_unit <- function(value, from, to) {
    if (identical(from, to)) return(value)
    a <- match(from, unit_registry$unit); b <- match(to, unit_registry$unit)
    if (is.na(a) || is.na(b) || unit_registry$dimension[a] != unit_registry$dimension[b])
      stop("Unknown or incompatible unit conversion.")
    value * unit_registry$factor[a] / unit_registry$factor[b]
  }
  cache <- new.env(parent = emptyenv())
  resolve <- function(key, stack = character()) {
    if (exists(key, envir = cache, inherits = FALSE)) return(get(key, envir = cache))
    if (key %in% stack) return(result_value("cycle", detail = "Cyclic parameter alias."))
    ids <- main$map[[key]]
    if (!length(ids)) return(result_value("missing_reference", detail = paste("Undefined:", key)))
    if (length(ids) > 1L) return(result_value("ambiguous", detail = "Conflicting definitions; no winner chosen."))
    d <- definitions[[ids]]; type <- d$type; t <- tokens(d$rhs)
    if (!nzchar(type)) return(result_value("missing_type", detail = "Type absent; supply installation defaults if needed."))
    if (!length(t)) return(result_value("invalid", detail = "Empty value."))
    base <- substr(type, 1, 1); vector <- grepl("v$", type)
    unit <- NA_character_
    if (base == "d") {
      if (tail(t, 1L) %in% unit_registry$unit) unit <- tail(t, 1L) else {
        if (!vector && length(t) == 2L && !any(t %in% c("+","-","*"))) unit <- t[2L]
        if (vector && integer_token(t[1L]) &&
            length(t) == as.numeric(t[1L]) + 2L &&
            !any(t %in% c("+","-","*"))) unit <- tail(t, 1L)
      }
    }
    answer <- if (any(tolower(t) == "inheritedvalue") || any(tolower(t) == key)) {
      result_value("inherited_expression", unit = unit,
                   detail = "Requires evaluation against included definition, not the final parameter.")
    } else if (any(t %in% c("+", "-", "*"))) {
      result_value("expression", unit = unit, detail = "Arithmetic retained symbolically; not executed.")
    } else {
      literal_tokens <- t
      if (base == "d" && !is.na(unit)) literal_tokens <- head(t, -1L)
      n <- 1L
      if (vector && length(literal_tokens) && integer_token(literal_tokens[1L])) {
        n <- suppressWarnings(as.numeric(literal_tokens[1L]))
        literal_tokens <- literal_tokens[-1L]
        if (!is.finite(n) || n < 0 || length(literal_tokens) != n)
          return(result_value("invalid", unit = unit, detail = "Vector count does not match values."))
      } else if (vector) n <- NA_real_
      literal <- FALSE; value <- NULL
      if (!is.na(n) && length(literal_tokens) == n) {
        if (base %in% c("d","u") && all(numeric_token(literal_tokens))) {
          value <- as.numeric(literal_tokens); literal <- base != "d" || !is.na(unit)
        } else if (base == "i" && all(integer_token(literal_tokens))) {
          value <- as.numeric(literal_tokens)
          literal <- all(is.finite(value) & value >= -2147483648 & value <= 2147483647)
          if (literal) value <- as.integer(value)
        } else if (base == "s" && all(quoted(literal_tokens))) {
          value <- unquote(literal_tokens); literal <- TRUE
        } else if (base == "b" && all(quoted(literal_tokens))) {
          b <- tolower(unquote(literal_tokens))
          literal <- all(b %in% c("true","t","1","false","f","0"))
          if (literal) value <- b %in% c("true","t","1")
        }
      }
      if (literal) {
        result_value("literal", value, unit)
      } else {
        ref <- if (base == "d" && length(t) == 2L) t[1L] else
          if (length(t) == 1L) t else NA_character_
        if (!is.na(ref) && !quoted(ref) && !numeric_token(ref)) {
          refkey <- tolower(ref)
          if (grepl("^tf/.+/value$", refkey)) {
            result_value("dynamic", unit = unit, detail = "Time-feature value requires runtime time.")
          } else if (!resolve_aliases) {
            result_value("reference", unit = unit, detail = ref)
          } else {
            dependency <- resolve(refkey, c(stack, key))
            if (!dependency$status %in% c("literal", "alias")) {
              result_value(if (dependency$status == "cycle") "cycle" else "unresolved_reference",
                           unit = unit, detail = paste(ref, dependency$status, dependency$detail))
            } else {
              source_type <- definitions[[main$map[[refkey]]]]$type
              source_base <- substr(source_type, 1, 1)
              allowed <- if (base == "s") source_base %in% c("s", "i") else
                if (base == "u") source_base %in% c("u", "i") else source_base == base
              shape_ok <- vector == grepl("v$", source_type)
              if (!allowed || !shape_ok) {
                result_value("invalid", unit = unit, detail = "Incompatible alias type or vector shape.")
              } else if (base == "d") {
                converted <- tryCatch(convert_unit(dependency$value, dependency$unit, unit), error = identity)
                if (inherits(converted, "error")) result_value("unresolved_reference", unit = unit,
                    detail = conditionMessage(converted)) else result_value("alias", converted, unit)
              } else result_value("alias", if (base == "s") as.character(dependency$value) else
                                    dependency$value, unit)
            }
          }
        } else result_value("unresolved", unit = unit,
                            detail = "Nonliteral or unsupported expression retained verbatim.")
      }
    }
    assign(key, answer, envir = cache)
    answer
  }
  parameter_rows <- lapply(names(main$map), function(key) {
    ids <- main$map[[key]]; d <- definitions[[ids[1L]]]; r <- resolve(key)
    data.table::data.table(name = d$name, parameter_key = key, type = d$type,
      declared_type = d$declared_type, changeable = d$changeable,
      raw_value = if (length(ids) == 1L) d$rhs else NA_character_,
      value = list(r$value), unit = r$unit, status = r$status, detail = r$detail,
      source_file = if (length(ids) == 1L) d$file else NA_character_,
      source_line = if (length(ids) == 1L) d$line else NA_integer_,
      comment = if (length(ids) == 1L) d$comment else "",
      candidate_ids = list(ids), is_default = all(vapply(ids, function(id) definitions[[id]]$is_default, logical(1))))
  })
  parameters <- data.table::rbindlist(parameter_rows)
  data.table::setnames(parameters, "parameter_key", "key")
  parameters[, prefix := sub("/.*$", "", name)]
  categories <- c(ge = "geometries", ma = "materials", el = "elements", is = "isotopes",
    so = "sources", ph = "physics", sc = "scorers", tf = "time_features",
    vr = "variance_reduction", gr = "graphics", ts = "controls", ch = "chemistry")
  parameters[, category := unname(categories[tolower(prefix)])]
  parameters[is.na(category), category := "other"]
  parameters[, leaf := sub("^.*/", "", name)]

  # Declared anchors retain slash-containing component names where possible.
  anchors <- parameters[tolower(leaf) %in% c("type", "parent", "density", "symbol", "quantity", "function") &
    grepl("/", name, fixed = TRUE), unique(sub("/[^/]+$", "", name))]
  split_entity <- function(name, category) {
    parts <- strsplit(name, "/", fixed = TRUE)[[1L]]
    if (length(parts) < 3L) return(c(entity = "Session", property = if (length(parts) == 1L)
      name else paste(parts[-1L], collapse = "/")))
    candidates <- anchors[vapply(anchors, function(a) startsWith(tolower(name), paste0(tolower(a), "/")), logical(1))]
    if (length(candidates)) {
      anchor <- candidates[which.max(nchar(candidates))]
      c(entity = sub("^[^/]+/", "", anchor), property = substring(name, nchar(anchor) + 2L))
    } else c(entity = parts[2L], property = paste(parts[-c(1L,2L)], collapse = "/"))
  }
  parts <- lapply(seq_len(nrow(parameters)), function(i)
    split_entity(parameters$name[i], parameters$category[i]))
  parameters[, entity := vapply(parts, `[[`, character(1), "entity")]
  parameters[, property := vapply(parts, `[[`, character(1), "property")]
  dictionary <- topas_parameter_dictionary()
  annotation <- lapply(seq_len(nrow(parameters)), function(i) {
    match <- which(vapply(seq_len(nrow(dictionary)), function(j) {
      grepl(dictionary$prefix_pattern[j], parameters$prefix[i], ignore.case = TRUE, perl = TRUE) &&
      grepl(dictionary$property_pattern[j], parameters$property[i], ignore.case = TRUE, perl = TRUE)
    }, logical(1)))
    if (!length(match)) c(meaning = "Unclassified or extension-specific setting; raw definition preserved.",
                         documentation = "", meaning_source = "unclassified") else
      c(meaning = dictionary$meaning[match[1L]], documentation = dictionary$documentation[match[1L]],
        meaning_source = "manual_summary")
  })
  parameters[, meaning := vapply(annotation, `[[`, character(1), "meaning")]
  parameters[, documentation := vapply(annotation, `[[`, character(1), "documentation")]
  parameters[, meaning_source := vapply(annotation, `[[`, character(1), "meaning_source")]

  # Dependencies are parameter references, distinct from quoted object links.
  dependencies <- data.table::rbindlist(lapply(seq_len(nrow(def)), function(i) {
    t <- tokens(def$raw_value[i])
    if (substr(def$type[i], 1L, 1L) == "d" && length(t) >= 2L &&
        !any(t %in% c("+", "-", "*"))) {
      expected_literal <- if (grepl("v$", def$type[i]) && integer_token(t[1L]))
        as.numeric(t[1L]) + 2L else 2L
      if (length(t) == expected_literal) t <- head(t, -1L)
    }
    t <- t[!quoted(t)]
    t <- unique(t[tolower(t) %in% names(main$map) | grepl("/", t, fixed = TRUE) |
                    tolower(t) == "inheritedvalue"])
    t <- t[!t %in% unit_registry$unit & !numeric_token(t)]
    if (!length(t)) return(NULL)
    data.table::data.table(definition_id = def$definition_id[i], parameter = def$name[i],
      reference = t, reference_key = tolower(t),
      relation = ifelse(tolower(t) == "inheritedvalue" | tolower(t) == def$key[i], "inherited", "parameter"),
      declared = tolower(t) %in% names(main$map))
  }), fill = TRUE)
  if (!ncol(dependencies)) dependencies <- data.table::data.table(
    definition_id = integer(), parameter = character(), reference = character(),
    reference_key = character(), relation = character(), declared = logical())
  parameters[, value_text := vapply(seq_len(.N), function(i) {
    v <- value[[i]]
    if (is.null(v)) return(raw_value[i])
    text <- paste(v, collapse = " | ")
    if (!is.na(unit[i])) paste(text, unit[i]) else text
  }, character(1))]
  link_rows <- lapply(seq_len(nrow(parameters)), function(i) {
    p <- parameters[i]; prop <- tolower(p$property); prefix <- tolower(p$prefix)
    targets <- if (prop == "parent" && prefix == "ge") "Ge" else
      if (prop == "material" && prefix == "ge") "Ma" else
      if (prop == "component" && prefix %in% c("so","sc")) "Ge" else
      if (prop == "components" && prefix == "ma") "material_or_element" else NA_character_
    if (is.na(targets) || !p$status %in% c("literal", "alias") || !is.character(p$value[[1L]])) return(NULL)
    data.table::data.table(parameter = p$name, category = p$category, entity = p$entity,
      relation = p$property, target_namespace = targets, target = p$value[[1L]])
  })
  links <- data.table::rbindlist(link_rows, fill = TRUE)
  if (!ncol(links)) links <- data.table::data.table(parameter = character(), category = character(),
    entity = character(), relation = character(), target_namespace = character(), target = character())
  def[, effective := definition_id %in% unlist(main$map, use.names = FALSE)]
  entities <- parameters[, .(n_parameters = .N,
    n_unresolved = sum(!status %in% c("literal", "alias")),
    source_files = list(unique(source_file[!is.na(source_file)]))), by = .(category, prefix, entity)]
  for (i in which(parameters$status %in% c("invalid", "cycle")))
    issue("error", parameters$status[i], paste(parameters$name[i], parameters$detail[i]),
          parameters$source_file[i], parameters$source_line[i])
  issue_table <- if (length(issues)) data.table::rbindlist(issues) else
    data.table::data.table(severity = character(), code = character(), message = character(),
                          file = character(), line = integer())
  file_table <- if (length(file_rows)) data.table::rbindlist(file_rows) else data.table::data.table()
  include_table <- if (length(edges)) data.table::rbindlist(edges) else
    data.table::data.table(parent_file = character(), child_file = character(), line = integer(), exists = logical())
  line_table <- if (length(physical)) data.table::rbindlist(physical) else data.table::data.table()
  data.table::setorder(parameters, category, entity, property)
  answer <- list(parameters = parameters, definitions = def, includes = include_table,
    files = file_table, dependencies = dependencies, links = links, entities = entities,
    issues = issue_table, dictionary = dictionary, lines = line_table)
  for (category_name in unique(c(unname(categories), "other")))
    answer[[category_name]] <- parameters[category == category_name]
  answer$metadata <- list(main_file = root, include_base = include_base,
    working_directory = working_directory, defaults_files = default_paths,
    complete_file_inventory = !any(issue_table$code %in% c("missing_file", "include_cycle")),
    input_errors_detected = any(issue_table$severity == "error"),
    default_parameter_files_supplied = length(default_paths) > 0,
    complete_runtime_configuration = FALSE,
    evaluation = "Literals and simple aliases only; arithmetic and runtime values remain symbolic.",
    validation = "Not a replacement for the TOPAS parser, object-chain checks or runtime validation.")
  class(answer) <- c("topas_input", "list")
  if (strict && any(issue_table$severity == "error"))
    stop("Input issues detected. Read with strict = FALSE to inspect them:\n",
         paste(unique(issue_table[severity == "error", message]), collapse = "\n"))
  answer
}

#' Summarize a Parsed TOPAS Input
#' @param x A topas_input object.
#' @param ... Unused.
#' @return Invisibly x.
#' @method print topas_input
#' @export
print.topas_input <- function(x, ...) {
  cat("TOPAS input:", x$metadata$main_file, "\n")
  cat(nrow(x$files), "files;", nrow(x$parameters), "effective parameter keys;",
      nrow(x$issues), "issues\n")
  print(x$parameters[, .(parameters = .N,
    unresolved = sum(!status %in% c("literal", "alias"))), by = category])
  invisible(x)
}

#' Retrieve a Parameter from a TOPAS Input Inventory
#' @param simulation Output of read_topas_input().
#' @param name Case-insensitive parameter name, without type prefix.
#' @param raw Return the verbatim right-hand side instead of a typed value.
#' @param default Value returned if the parameter is absent. If omitted,
#'   an absent parameter is an error. Unresolved typed values always error.
#' @return The typed value, raw string, or supplied absent-parameter default.
#' @export
topas_get <- function(simulation, name, raw = FALSE, default) {
  requested_key <- tolower(name)
  rows <- simulation$parameters[key == requested_key]
  if (!nrow(rows)) {
    if (!missing(default)) return(default)
    stop("Parameter not declared: ", name)
  }
  if (raw) return(rows$raw_value[1L])
  if (!rows$status[1L] %in% c("literal", "alias"))
    stop("Unresolved parameter: ", name, " [", rows$status[1L], "]. ", rows$detail[1L])
  rows$value[[1L]]
}

#' Make a Wide Display Table for TOPAS Entities
#' @param parameters A category data.table from read_topas_input().
#' @param values "display" for typed text with units, or "raw" for expressions.
#' @return One row per category/prefix/entity, with properties as columns.
#'   This is a display table; use the master list column for typed values.
#' @export
topas_wide <- function(parameters, values = c("display", "raw")) {
  values <- match.arg(values)
  column <- if (values == "display") "value_text" else "raw_value"
  if (!nrow(parameters)) return(data.table::data.table())
  data.table::dcast(parameters, category + prefix + entity ~ property, value.var = column)
}

#' Dictionary of Common TOPAS Parameter Meanings
#'
#' Concise independently written descriptions linked to official documentation.
#' Extension and unlisted parameters remain available without invented meanings.
#' @return A data.table of prefix/property regular expressions and descriptions.
#' @export
topas_parameter_dictionary <- function() {
  base <- "https://opentopas.readthedocs.io/en/latest/"
  records <- list()
  add <- function(prefix, property, meaning, page) {
    records[[length(records) + 1L]] <<- data.table::data.table(
      prefix_pattern = prefix, property_pattern = property, meaning = meaning,
      documentation = paste0(base, page))
  }
  add("^Ge$", "^Parent$", "Mother component; establishes actual geometry hierarchy.", "parameters/geometry/placement.html")
  add("^Ge$", "^Type$", "Geometry component class, including extension classes.", "parameters/geometry/intro.html")
  add("^Ge$", "^Material$", "Material assigned to this component; not a complete material definition.", "parameters/material.html")
  add("^Ge$", "^Trans[XYZ]$", "Component-centre translation expressed in its parent's frame.", "parameters/geometry/placement.html")
  add("^Ge$", "^Rot[XYZ]$", "Component placement frame rotation relative to its parent.", "parameters/geometry/placement.html")
  add("^Ge$", "^HL[XYZ]$", "Half-length along a local Cartesian axis.", "parameters/geometry/generic.html")
  add("^Ge$", "^(RMin|RMax|R|SPhi|DPhi|STheta|DTheta)$", "Radial or angular shape parameter; interpretation depends on component Type.", "parameters/geometry/generic.html")
  add("^(Ge|Sc)$", "^(X|Y|Z|R|Phi|Theta)Bins$", "Spatial subdivision count; scorer and geometry divisions may differ.", "parameters/scoring/misc.html")
  add("^Ge$", "^AssignToRegionNamed$", "Assign this component to a named physics region.", "parameters/physics/modular.html")
  add("^Ge$", "^MaxStepSize$", "Geometry-level transport step-length constraint.", "parameters/geometry/intro.html")
  add("^Ge$", "^IsParallel$", "Place this component in a parallel geometry world.", "parameters/geometry/parallel.html")
  add("^Ge$", "^(Dicom|CloneRTDoseGridFrom)", "External DICOM input or grid configuration; data are not loaded by this reader.", "parameters/geometry/patient.html")
  add("^Ge$", "^(Color|Invisible|DrawingStyle|Include)$", "Geometry display or inclusion control; Include can affect construction.", "parameters/geometry/intro.html")
  add("^Ma$", "^Density$", "Material mass density.", "parameters/material.html")
  add("^Ma$", "^Components$", "Constituent element names, or material names when BuildFromMaterials is enabled.", "parameters/material.html")
  add("^Ma$", "^Fractions$", "Constituent mass fractions.", "parameters/material.html")
  add("^Ma$", "^BuildFromMaterials$", "Choose material constituents instead of elemental constituents.", "parameters/material.html")
  add("^Ma$", "^MeanExcitationEnergy$", "Material mean excitation energy used in charged-particle stopping.", "parameters/material.html")
  add("^Ma$", "^NormalizeFractions$", "Allow constituent fractions to be rescaled to unity.", "parameters/material.html")
  add("^El$", "^(Symbol|IsotopeNames|IsotopeAbundances)$", "Element symbol, isotope identifiers or isotope abundances.", "parameters/material.html")
  add("^Is$", "^(Z|N|A)$", "Isotope atomic number Z, nucleon number N, or molar mass A.", "parameters/material.html")
  add("^So$", "^Type$", "Particle-source generator type.", "parameters/source/intro.html")
  add("^So$", "^Component$", "Geometry component providing the source reference frame.", "parameters/source/intro.html")
  add("^So$", "^BeamParticle$", "Primary particle species for a beam source.", "parameters/source/beam.html")
  add("^So$", "^BeamEnergy$", "Configured beam kinetic energy; not energy per nucleon unless the generator specifies it.", "parameters/source/beam.html")
  add("^So$", "^BeamEnergySpread$", "Energy-spread setting; check the source's distribution convention.", "parameters/source/beam.html")
  add("^So$", "^Beam(Position|Angular)", "Beam spatial or angular distribution setting.", "parameters/source/beam.html")
  add("^So$", "^NumberOfHistories", "Requested source histories for the corresponding run/job mode.", "parameters/source/intro.html")
  add("^So$", "^PhaseSpace", "Phase-space input, coordinate handling or reuse control.", "parameters/source/phasespace.html")
  add("^Ph$", "^ListName$", "Select which declared physics list is used.", "parameters/physics/reference.html")
  add("^Ph$", "^Type$", "Modular or Geant4 reference physics-list selection.", "parameters/physics/reference.html")
  add("^Ph$", "^Modules$", "Physics constructors requested for a modular list.", "parameters/physics/modular.html")
  add("^Ph$", "(^|/)CutFor", "Secondary-production range cut; not generally a particle tracking cutoff.", "parameters/physics/modular.html")
  add("^Ph$", "(^|/)(EMRangeMin|EMRangeMax|EMBins|EMBinsPerDecade)$", "Electromagnetic table energy range or tabulation resolution.", "parameters/physics/modular.html")
  add("^Ph$", "ForRegion/", "Regional physics override within the selected physics list.", "parameters/physics/modular.html")
  add("^Sc$", "^Quantity$", "Scored physical quantity or custom scorer identifier.", "parameters/scoring/intro.html")
  add("^Sc$", "^(Component|Surface)$", "Geometry component or surface to which scoring is attached.", "parameters/scoring/intro.html")
  add("^Sc$", "^Report$", "Reported statistical quantities, in requested output order.", "parameters/scoring/misc.html")
  add("^Sc$", "^EBin", "Energy-bin count, range or energy definition; special bins may be added.", "parameters/scoring/misc.html")
  add("^Sc$", "^TimeBin", "Particle global-time/time-of-flight binning, distinct from the TOPAS timeline.", "parameters/scoring/misc.html")
  add("^Sc$", "^OnlyInclude", "Particle, ancestry, direction or other scoring filter.", "parameters/scoring/filter.html")
  add("^Sc$", "^Include", "Optional output fields, depending on the scorer implementation.", "parameters/scoring/phasespace.html")
  add("^Sc$", "^(Output|IfOutput|SplitByTimeFeature)", "Output destination, format, timing or time-feature splitting.", "parameters/scoring/output.html")
  add("^Sc$", "^Active$", "Enable scoring; can be controlled by a time feature.", "parameters/scoring/misc.html")
  add("^Tf$", "^(TimelineStart|TimelineEnd|NumberOfSequentialTimes|NumberOfRandomTimes)$", "Simulation timeline range or sampling control.", "parameters/overall/time.html")
  add("^Tf$", "^Function$", "Time-feature function type.", "parameters/time.html")
  add("^Tf$", "^(Times|Values|StartValue|Rate|RepetitionInterval)$", "Time-feature schedule or function coefficients.", "parameters/time.html")
  add("^Ts$", "^(Seed|NumberOfThreads)$", "Random-number seed or worker-thread configuration.", "parameters/overall/index.html")
  add("^Ts$", "^Dump", "Parameter inspection/export control.", "parameters/overall/misc.html")
  add("^Ts$", ".*", "Session-level execution, diagnostics or control setting.", "parameters/overall/index.html")
  add("^Vr$", ".*", "Variance-reduction configuration; interpretation depends on technique.", "parameters/variance/index.html")
  add("^Gr$", ".*", "Visualization view, styling or rendering configuration.", "parameters/graphics.html")
  add("^Ch$", ".*", "Chemistry configuration; details depend on installed chemistry extensions.", "https://nbio.readthedocs.io/")
  out <- data.table::rbindlist(records)
  out[grepl("https://nbio", documentation), documentation := "https://nbio.readthedocs.io/"]
  out
}

#' Run Regression Checks for the TOPAS Input Reader
#'
#' Creates temporary synthetic input files and tests inheritance, vectors,
#' aliases, unit conversion, conflicts, dynamics, cycles and source tracking.
#' These checks do not launch TOPAS or validate installed physics modules.
#' @param verbose Print a success message.
#' @return Invisibly TRUE when all checks pass; otherwise an error.
#' @export
topas_input_self_test <- function(verbose = TRUE) {
  directory <- tempfile("topas_input_test_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  put <- function(name, lines) writeLines(lines, file.path(directory, name))
  put("base.txt", c(
    's:Ge/MyBox/Type = "TsBox"',
    's:Ge/MyBox/Parent = "World"',
    's:Ge/MyBox/Material = "Air"',
    'd:Ge/MyBox/HLX = 2.5 m',
    'd:Ge/MyBox/HLY = 2.0 m',
    'd:Ge/MyBox/HLZ = 1.0 m',
    'd:Ge/MyBox/TransX = 2.0 m',
    'd:Ge/MyBox/RotY = 0 deg'))
  put("source file.txt", c(
    's:So/Beam/Type = "Beam"',
    's:So/Beam/Component = "MyBox"',
    'i:So/Beam/NumberOfHistoriesInRun = 100',
    's:So/Beam/BeamParticle = "proton"',
    'd:So/Beam/BeamEnergy = 100 MeV'))
  put("main.txt", c(
    'i:Ts/NumberOfThreads = 4',
    'Ge/MyBox/HLX = 30 cm # parent definition overrides an included value',
    'includeFile = base.txt "source file.txt"',
    'd:AliasLength = Ge/MyBox/HLX mm',
    'i:ForwardAlias = ForwardValue',
    'i:ForwardValue = 12',
    'dv:VectorLength = 3 1 2 3 cm',
    'bv:Flags = 3 "True" "False" "1"',
    'sv:Labels = 2 "First" "Second"',
    'sv:Ph/Default/Modules = 2 "g4decay" "g4h-elastic_HP"',
    's:Sc/Dose/Quantity = "DoseToWater"',
    's:Sc/Dose/Component = "MyBox"',
    's:Tf/Motion/Function = "Step"',
    'dv:Tf/Motion/Times = 2 1 2 s',
    'dv:Tf/Motion/Values = 2 0 10 mm',
    'd:Ge/MyBox/TransZ = Tf/Motion/Value mm',
    'd:Expression = Ge/MyBox/HLX + 1 cm',
    'dc:ChangeableLength = 1 mm',
    's:CaseSensitiveValue = "G4_WATER"',
    's:HashString = "a#b" # real comment',
    'iv:MultiLine = 3 1',
    ' 2 3'))
  sim <- read_topas_input(file.path(directory, "main.txt"))
  stopifnot(
    "key" %in% names(sim$parameters),
    "key" %in% names(sim$definitions),
    identical(topas_get(sim, "Ts/NumberOfThreads"), 4L),
    identical(topas_get(sim, "ge/mybox/hlx"), 30),
    isTRUE(all.equal(topas_get(sim, "AliasLength"), 300)),
    identical(topas_get(sim, "forwardalias"), 12L),
    identical(topas_get(sim, "VectorLength"), c(1,2,3)),
    identical(topas_get(sim, "Flags"), c(TRUE,FALSE,TRUE)),
    identical(topas_get(sim, "Labels"), c("First","Second")),
    identical(topas_get(sim, "MultiLine"), 1:3),
    identical(topas_get(sim, "CaseSensitiveValue"), "G4_WATER"),
    identical(topas_get(sim, "HashString"), "a#b"),
    identical(sim$parameters[key == "ge/mybox/transz", status], "dynamic"),
    identical(sim$parameters[key == "expression", status], "expression"),
    identical(sim$parameters[key == "changeablelength", changeable], TRUE),
    nrow(sim$includes) == 2L,
    sum(sim$definitions$key == "ge/mybox/hlx") == 2L,
    nrow(sim$links[relation == "Parent"]) == 1L,
    nrow(topas_wide(sim$geometries)) == 1L)
  put("a.txt", 'i:Conflict = 1')
  put("b.txt", 'i:Conflict = 2')
  put("conflict.txt", 'includeFile = a.txt b.txt')
  bad <- read_topas_input(file.path(directory,"conflict.txt"), strict = FALSE)
  stopifnot(identical(bad$parameters[key == "conflict", status], "ambiguous"))
  put("reverse.txt", 'includeFile = b.txt a.txt')
  reversed <- read_topas_input(file.path(directory,"reverse.txt"), strict = FALSE)
  stopifnot(identical(reversed$parameters[key == "conflict", status], "ambiguous"))
  put("override.txt", c('includeFile = a.txt b.txt', 'i:Conflict = 3'))
  fixed <- read_topas_input(file.path(directory,"override.txt"))
  stopifnot(identical(topas_get(fixed,"Conflict"),3L))
  put("duplicate.txt", c('i:Duplicate = 1', 'i:DUPLICATE = 2'))
  dup <- read_topas_input(file.path(directory,"duplicate.txt"), strict = FALSE)
  stopifnot(any(dup$issues$code == "duplicate_in_file"))
  put("cycle_a.txt", c('includeFile = cycle_b.txt', 'i:A = 1'))
  put("cycle_b.txt", c('includeFile = cycle_a.txt', 'i:B = 2'))
  cycle <- read_topas_input(file.path(directory,"cycle_a.txt"), strict = FALSE)
  stopifnot(any(cycle$issues$code == "include_cycle"))
  put("defaults.txt", c('i:Ts/Seed = 42', 'i:DefaultOnly = 9'))
  put("with_defaults.txt", 'Ts/Seed = 7')
  with_defaults <- read_topas_input(file.path(directory,"with_defaults.txt"),
    defaults_files = file.path(directory,"defaults.txt"))
  stopifnot(identical(topas_get(with_defaults,"Ts/Seed"),7L),
            identical(topas_get(with_defaults,"DefaultOnly"),9L))
  if (verbose) message("TOPAS input reader regression checks passed.")
  invisible(TRUE)
}

#' Documentation Used to Design the Input Inventory
#' @return A data.table of official documentation and example URLs.
#' @export
topas_input_references <- function() {
  base <- "https://opentopas.readthedocs.io/en/latest/"
  data.table::data.table(
    topic = c("Syntax", "Include graph", "References and expressions", "Materials",
              "Geometry", "Sources", "Physics", "Scoring", "Time features",
              "Defaults", "Changeable parameters", "OneBox example", "Parameter forms example"),
    url = paste0(base, c("parameters/intro/syntax.html", "parameters/intro/hierarchy.html",
      "parameters/intro/relative.html", "parameters/material.html", "parameters/geometry/intro.html",
      "parameters/source/intro.html", "parameters/physics/modular.html", "parameters/scoring/misc.html",
      "parameters/time.html", "parameters/defaults.html", "extension-docs/intro.html",
      "examples-docs/Basic/OneBox.html", "examples-docs/Basic/AllParameterForms.html")))
}
