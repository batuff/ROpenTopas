#' Build an Interactive 3D View from a Parsed TOPAS Input
#'
#' @param sim Output of read_topas_input().
#' @param components Optional component names to draw. Ancestor placements
#'   are still evaluated even when the ancestors are not selected for drawing.
#' @param coordinate_unit Length unit for the scene: nm, um, mm, cm or m.
#' @param opacity Surface opacity, from 0 to 1.
#' @param show_world Draw World when its shape is explicitly reconstructible.
#' @param respect_invisible Respect Ge/Component/Invisible. Default FALSE so
#'   the input geometry can be inspected independently of TOPAS display flags.
#' @param show_sources Draw labelled source-component origin markers.
#'   These are reference-frame origins, not sampled particle positions or rays.
#' @param background Scene and page background colour.
#' @param colour_by Either "material" or "component".
#' @param resolution Number of azimuthal subdivisions for curved surfaces.
#' @param overrides Optional named list of parameter overrides for this view.
#'   Numeric parameters require list(value = ..., unit = ...), for example
#'   list("Ge/Gantry/RotY" = list(value = 30, unit = "deg")).
#'   String and logical parameters can be supplied directly. Does not modify sim.
#'
#' @details
#' Supported meshes: TsBox, full-azimuth TsCylinder (solid or hollow),
#' full-angle TsSphere (solid or hollow), G4Orb, full G4Ellipsoid and Group.
#' Group has a transform but no surface. Curved shapes are triangulated.
#' Angularly clipped shapes and clipped ellipsoids are reported as unsupported.
#'
#' Placement uses actual Parent values, recursively composed to World. TOPAS's
#' frame matrix is F = Rz %*% Ry %*% Rx; local-to-parent is t(F) p + T.
#' Missing translations/rotations use zero. Missing RMin uses zero; missing
#' angular extents use the full solid. Every used default is listed in
#' assumptions. Required dimensions are never guessed.
#'
#' Unresolved arithmetic or time-feature parameters are skipped with a reason,
#' unless explicitly overridden. This is a static envelope viewer, not a
#' Geant4 geometry engine, overlap checker or particle-transport simulation.
#' It does not reconstruct daughter structures generated internally by an
#' extension, DICOM anatomy, scorer grids, CAD data, fields or PHSP particles.
#' Mesh triangles are not clipped/subtracted against daughter volumes.
#'
#' @return A list with plot (plotly widget), components (summary data.table),
#'   sources (source-frame markers), issues, assumptions, meshes (local and
#'   World coordinates plus triangle indices), and transforms (4x4 matrices).
#'
#' @examples
#' \dontrun{
#' sim <- read_topas_input("Main.txt")
#' view <- plot_topas_geometry(sim)
#' view$plot
#' view$issues
#' htmlwidgets::saveWidget(view$plot, "geometry.html", selfcontained = TRUE)
#' }
#' @export
plot_topas_geometry <- function(sim, components = NULL, coordinate_unit = "mm",
    opacity = 0.2, show_world = FALSE, respect_invisible = FALSE,
    show_sources = TRUE, background = "black",
    colour_by = c("material", "component"), resolution = 40L,
    overrides = NULL) {
  required_packages <- c("data.table", "plotly")
  installed <- vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
  if (!all(installed)) stop("Install: ", paste(required_packages[!installed], collapse = ", "))
  if (is.null(sim$parameters)) stop("sim must contain a parameters table.")
  needed <- c("name", "key", "status", "value", "unit")
  if (!all(needed %in% names(sim$parameters))) stop("Unsupported parameter-table schema.")
  colour_by <- match.arg(colour_by)
  if (!is.numeric(opacity) || length(opacity) != 1L || !is.finite(opacity) ||
      opacity < 0 || opacity > 1) stop("opacity must be between 0 and 1.")
  if (!is.numeric(resolution) || length(resolution) != 1L || !is.finite(resolution) ||
      resolution < 8 || resolution != floor(resolution)) stop("resolution must be an integer >= 8.")
  resolution <- as.integer(resolution)
  length_units <- c(nm = 1e-6, um = 1e-3, mm = 1, cm = 10, m = 1000)
  if (!coordinate_unit %in% names(length_units)) stop("Unsupported coordinate unit.")
  if (!is.null(overrides) && (!is.list(overrides) || is.null(names(overrides)) ||
      anyDuplicated(tolower(names(overrides))))) stop("overrides must be a uniquely named list.")
  parameters <- data.table::copy(sim$parameters)
  override_keys <- tolower(names(overrides))
  issue_rows <- list(); assumption_rows <- list(); summary_rows <- list()
  meshes <- list(); transforms <- list(); marker_rows <- list()
  add_issue <- function(name, stage, reason) {
    issue_rows[[length(issue_rows) + 1L]] <<- data.table::data.table(
      component = name, stage = stage, reason = reason)
  }
  assumed <- function(name, parameter, value) {
    assumption_rows[[length(assumption_rows) + 1L]] <<- data.table::data.table(
      component = name, parameter = parameter, assumed_value = as.character(value))
  }
  lookup <- function(full_name) {
    requested_key <- tolower(full_name)
    at <- match(requested_key, override_keys)
    if (!is.na(at)) {
      supplied <- overrides[[at]]
      if (is.list(supplied)) {
        if (is.null(supplied$value)) stop("Override missing value: ", full_name)
        return(list(value = supplied$value, unit = if (is.null(supplied$unit))
          NA_character_ else supplied$unit))
      }
      if (is.numeric(supplied)) stop("Numeric override needs value and unit: ", full_name)
      return(list(value = supplied, unit = NA_character_))
    }
    row <- parameters[key == requested_key]
    if (!nrow(row)) return(NULL)
    if (nrow(row) != 1L || !row$status[1L] %in% c("literal", "alias"))
      stop("Unresolved parameter ", full_name, " [", paste(row$status, collapse = ", "), "]")
    list(value = row$value[[1L]], unit = row$unit[1L])
  }
  get_string <- function(name, property, default = NULL) {
    item <- lookup(paste0("Ge/", name, "/", property))
    if (is.null(item)) {
      if (is.null(default)) stop("Missing Ge/", name, "/", property)
      assumed(name, property, default)
      return(default)
    }
    if (!is.character(item$value) || length(item$value) != 1L || is.na(item$value))
      stop("Expected a string for Ge/", name, "/", property)
    item$value
  }
  get_flag <- function(name, property, default) {
    item <- lookup(paste0("Ge/", name, "/", property))
    if (is.null(item)) return(default)
    if (!is.logical(item$value) || length(item$value) != 1L || is.na(item$value))
      stop("Expected a boolean for Ge/", name, "/", property)
    item$value
  }
  get_number <- function(name, property, dimension = "length", default = NULL) {
    item <- lookup(paste0("Ge/", name, "/", property))
    if (is.null(item)) {
      if (is.null(default)) stop("Missing dimension Ge/", name, "/", property)
      assumed(name, property, paste(default, if (dimension == "angle") "rad" else coordinate_unit))
      return(default)
    }
    if (!is.numeric(item$value) || length(item$value) != 1L || !is.finite(item$value))
      stop("Expected a finite scalar for Ge/", name, "/", property)
    unit <- gsub("[\u00b5\u03bc]", "u", item$unit)
    if (length(unit) != 1L || is.na(unit)) stop("Missing unit for Ge/", name, "/", property)
    if (dimension == "angle") {
      factors <- c(deg = pi / 180, rad = 1)
      if (!unit %in% names(factors)) stop("Unsupported angle unit: ", unit)
      item$value * factors[[unit]]
    } else {
      if (!unit %in% names(length_units)) stop("Unsupported length unit: ", unit)
      item$value * length_units[[unit]] / length_units[[coordinate_unit]]
    }
  }
  frame_matrix <- function(name) {
    a <- vapply(c("RotX", "RotY", "RotZ"), function(p)
      get_number(name, p, "angle", 0), numeric(1))
    v <- vapply(c("TransX", "TransY", "TransZ"), function(p)
      get_number(name, p, "length", 0), numeric(1))
    cx <- cos(a[1]); sx <- sin(a[1]); cy <- cos(a[2]); sy <- sin(a[2])
    cz <- cos(a[3]); sz <- sin(a[3])
    Rx <- matrix(c(1,0,0, 0,cx,-sx, 0,sx,cx), 3, byrow = TRUE)
    Ry <- matrix(c(cy,0,sy, 0,1,0, -sy,0,cy), 3, byrow = TRUE)
    Rz <- matrix(c(cz,-sz,0, sz,cz,0, 0,0,1), 3, byrow = TRUE)
    H <- diag(4); H[1:3,1:3] <- t(Rz %*% Ry %*% Rx); H[1:3,4] <- v
    H
  }
  cache <- new.env(parent = emptyenv())
  world_transform <- function(name, stack = character()) {
    key_name <- tolower(name)
    if (key_name == "world") return(diag(4))
    if (key_name %in% stack) stop("Geometry Parent cycle involving ", name)
    if (exists(key_name, envir = cache, inherits = FALSE)) return(get(key_name, envir = cache))
    if (!get_flag(name, "Include", TRUE)) stop("Component is excluded: ", name)
    parent <- get_string(name, "Parent")
    H <- world_transform(parent, c(stack, key_name)) %*% frame_matrix(name)
    assign(key_name, H, envir = cache)
    H
  }
  combine_mesh <- function(a, b, reverse = FALSE) {
    faces <- b$faces
    if (reverse) faces <- faces[, c(1,3,2), drop = FALSE]
    list(vertices = rbind(a$vertices, b$vertices),
         faces = rbind(a$faces, faces + nrow(a$vertices)))
  }
  box_mesh <- function(h) {
    v <- as.matrix(expand.grid(x = c(-h[1],h[1]), y = c(-h[2],h[2]), z = c(-h[3],h[3])))
    faces <- matrix(c(1,3,4, 1,4,2, 5,6,8, 5,8,7,
                      1,2,6, 1,6,5, 3,7,8, 3,8,4,
                      1,5,7, 1,7,3, 2,4,8, 2,8,6), ncol = 3, byrow = TRUE)
    list(vertices = v, faces = faces)
  }
  sphere_mesh <- function(radius) {
    n <- resolution; nl <- max(4L, as.integer(ceiling(n / 2)))
    phi <- 2*pi*(0:(n-1))/n
    vertices <- rbind(c(0,0,radius), do.call(rbind, lapply(1:(nl-1), function(k) {
      theta <- pi*k/nl
      cbind(radius*sin(theta)*cos(phi), radius*sin(theta)*sin(phi), rep(radius*cos(theta), n))
    })), c(0,0,-radius))
    ring <- function(k,j) 2L + (k-1L)*n + ((j-1L) %% n)
    triangles <- list(); at <- 0L
    add <- function(a,b,c) { at <<- at+1L; triangles[[at]] <<- c(a,b,c) }
    for (j in 1:n) add(1, ring(1,j), ring(1,j+1L))
    for (k in 1:(nl-2L)) for (j in 1:n) {
      a <- ring(k,j); b <- ring(k,j+1L); c <- ring(k+1L,j+1L); d <- ring(k+1L,j)
      add(a,d,c); add(a,c,b)
    }
    for (j in 1:n) add(nrow(vertices), ring(nl-1L,j+1L), ring(nl-1L,j))
    list(vertices = vertices, faces = do.call(rbind,triangles))
  }
  cylinder_mesh <- function(ro, ri, h) {
    n <- resolution; phi <- 2*pi*(0:(n-1))/n
    ring <- function(r,z) cbind(r*cos(phi), r*sin(phi), rep(z,n))
    vertices <- rbind(ring(ro,-h),ring(ro,h))
    triangles <- list(); at <- 0L
    add <- function(a,b,c) { at <<- at+1L; triangles[[at]] <<- c(a,b,c) }
    for (j in 1:n) {
      k <- j %% n + 1L
      add(j,k,n+k); add(j,n+k,n+j)
    }
    if (ri == 0) {
      vertices <- rbind(vertices,c(0,0,-h),c(0,0,h))
      for (j in 1:n) {
        k <- j %% n + 1L
        add(2*n+1L,k,j); add(2*n+2L,n+j,n+k)
      }
    } else {
      vertices <- rbind(vertices,ring(ri,-h),ring(ri,h))
      for (j in 1:n) {
        k <- j %% n + 1L
        add(2*n+j,3*n+k,2*n+k); add(2*n+j,3*n+j,3*n+k)
        add(j,2*n+j,2*n+k); add(j,2*n+k,k)
        add(n+j,n+k,3*n+k); add(n+j,3*n+k,3*n+j)
      }
    }
    list(vertices = vertices, faces = do.call(rbind,triangles))
  }
  full_angle <- function(name, property, expected, default) {
    value <- get_number(name, property, "angle", default)
    if (abs(value-expected) > 1e-8)
      stop("Angularly clipped geometry is not supported: ", property)
  }
  make_mesh <- function(name, type) {
    type <- tolower(type)
    if (type == "tsbox") {
      h <- vapply(c("HLX","HLY","HLZ"), function(p) get_number(name,p), numeric(1))
      if (any(h <= 0)) stop("Box half-lengths must be positive.")
      return(box_mesh(h))
    }
    if (type == "tscylinder") {
      ro <- get_number(name,"RMax"); ri <- get_number(name,"RMin",default = 0)
      h <- get_number(name,"HL")
      if (ro <= 0 || ri < 0 || ri >= ro || h <= 0) stop("Invalid cylinder dimensions.")
      full_angle(name,"DPhi",2*pi,2*pi)
      # For a full cylinder, SPhi does not change its surface.
      get_number(name,"SPhi","angle",0)
      return(cylinder_mesh(ro,ri,h))
    }
    if (type %in% c("tssphere","g4orb")) {
      ro <- get_number(name,if (type == "g4orb") "R" else "RMax")
      ri <- if (type == "g4orb") 0 else get_number(name,"RMin",default = 0)
      if (ro <= 0 || ri < 0 || ri >= ro) stop("Invalid sphere radii.")
      if (type == "tssphere") {
        full_angle(name,"DPhi",2*pi,2*pi)
        full_angle(name,"STheta",0,0)
        full_angle(name,"DTheta",pi,pi)
        get_number(name,"SPhi","angle",0)
      }
      mesh <- sphere_mesh(ro)
      if (ri > 0) mesh <- combine_mesh(mesh,sphere_mesh(ri),reverse = TRUE)
      return(mesh)
    }
    if (type == "g4ellipsoid") {
      h <- vapply(c("HLX","HLY","HLZ"), function(p) get_number(name,p), numeric(1))
      if (any(h <= 0)) stop("Ellipsoid half-lengths must be positive.")
      bottom <- get_number(name,"ZBottom",default = -h[3])
      top <- get_number(name,"ZTop",default = h[3])
      if (abs(bottom+h[3]) > 1e-8 || abs(top-h[3]) > 1e-8)
        stop("Clipped ellipsoids are not supported.")
      mesh <- sphere_mesh(1)
      mesh$vertices <- sweep(mesh$vertices,2,h,"*")
      return(mesh)
    }
    stop("Unsupported component Type: ", type)
  }
  # Discover geometry components from their declared Type or Parent parameters.
  ge <- parameters[grepl("^ge/", key)]
  declarations <- ge[grepl("/(type|parent)$", key), name]
  discovered <- unique(sub("/[^/]+$", "", sub("^[^/]+/", "", declarations)))
  world_present <- any(grepl("^ge/world/", parameters$key))
  if (show_world && world_present) discovered <- unique(c("World",discovered))
  if (!show_world) discovered <- discovered[tolower(discovered) != "world"]
  if (!is.null(components)) {
    missing <- setdiff(tolower(components),tolower(discovered))
    if (length(missing)) warning("Requested components not discovered: ",paste(missing,collapse=", "))
    discovered <- discovered[tolower(discovered) %in% tolower(components)]
  }
  for (name in discovered) {
    type <- NA_character_; material <- "unspecified"
    status <- "skipped"; reason <- ""; H <- NULL
    tryCatch({
      if (!get_flag(name,"Include",TRUE)) stop("Component is excluded by Include = False.")
      type <- get_string(name,"Type")
      H <- world_transform(name)
      transforms[[name]] <- H
      if (tolower(type) == "group") {
        status <- "group"
      } else if (respect_invisible && get_flag(name,"Invisible",FALSE)) {
        status <- "hidden"
      } else {
        material <- tryCatch(get_string(name,"Material"),error = function(e) {
          add_issue(name,"material",conditionMessage(e)); "unspecified"
        })
        mesh <- make_mesh(name,type)
        mesh$local_vertices <- mesh$vertices
        mesh$vertices <- sweep(mesh$local_vertices %*% t(H[1:3,1:3]),2,H[1:3,4],"+")
        mesh$component <- name; mesh$type <- type; mesh$material <- material
        meshes[[name]] <- mesh
        status <- "rendered"
      }
    }, error = function(e) { reason <<- conditionMessage(e); add_issue(name,"geometry",reason) })
    summary_rows[[length(summary_rows)+1L]] <- data.table::data.table(
      component = name,type = type,material = material,status = status,reason = reason)
  }
  # Source markers identify frames only, without claiming a beam distribution.
  if (show_sources) {
    source_names <- unique(sub("/[^/]+$","",sub("^[^/]+/","",
      parameters[grepl("^so/.+/(type|component)$",key),name])))
    for (source_name in source_names) tryCatch({
      item <- lookup(paste0("So/",source_name,"/Component"))
      if (is.null(item) || !is.character(item$value) || length(item$value) != 1L)
        stop("Missing resolved source Component.")
      parent <- item$value
      H <- world_transform(parent)
      transforms[[paste0("source:",source_name)]] <- H
      marker_rows[[length(marker_rows)+1L]] <- data.table::data.table(
        source = source_name,component = parent,x = H[1,4],y = H[2,4],z = H[3,4])
    },error = function(e) add_issue(source_name,"source_frame",conditionMessage(e)))
  }
  summary <- if (length(summary_rows)) data.table::rbindlist(summary_rows) else
    data.table::data.table(component=character(),type=character(),material=character(),status=character(),reason=character())
  sources <- if (length(marker_rows)) data.table::rbindlist(marker_rows) else
    data.table::data.table(source=character(),component=character(),x=numeric(),y=numeric(),z=numeric())
  issues <- if (length(issue_rows)) data.table::rbindlist(issue_rows) else
    data.table::data.table(component=character(),stage=character(),reason=character())
  assumptions <- if (length(assumption_rows)) unique(data.table::rbindlist(assumption_rows)) else
    data.table::data.table(component=character(),parameter=character(),assumed_value=character())
  groups <- unique(vapply(meshes,function(m) if (colour_by == "material") m$material else m$component,character(1)))
  colours <- stats::setNames(grDevices::hcl.colors(max(1L,length(groups)),"Dark 3"),
                           if (length(groups)) groups else "none")
  escape_html <- function(text) {
    text <- gsub("&","&amp;",text,fixed=TRUE)
    text <- gsub("<","&lt;",text,fixed=TRUE)
    gsub(">","&gt;",text,fixed=TRUE)
  }
  plot <- plotly::plot_ly()
  for (name in names(meshes)) {
    mesh <- meshes[[name]]; v <- mesh$vertices; f <- mesh$faces - 1L
    group <- if (colour_by == "material") mesh$material else name
    hover <- paste0("Component: ",escape_html(name),"<br>Type: ",escape_html(mesh$type),
                    "<br>Material: ",escape_html(mesh$material))
    plot <- plotly::add_trace(plot,type="mesh3d",x=v[,1],y=v[,2],z=v[,3],
      i=f[,1],j=f[,2],k=f[,3],name=name,legendgroup=name,showlegend=TRUE,
      color=unname(colours[group]),opacity=opacity,text=hover,hoverinfo="text",
      flatshading=TRUE,
      lighting = list(
        ambient = 1,
        diffuse = 0,
        specular = 0,
        fresnel = 0,
        roughness = 1
      ),
      
      inherit=FALSE)
  }
  if (nrow(sources)) plot <- plotly::add_trace(plot,type="scatter3d",mode="markers+text",
    x=sources$x,y=sources$y,z=sources$z,text=paste0(sources$source," (frame origin)"),
    textposition="top center",marker=list(size=4,color="#ffcc33"),
    name="Source frames",showlegend=TRUE,inherit=FALSE)
  rgb <- grDevices::col2rgb(background)/255
  foreground <- if (sum(rgb*c(0.2126,0.7152,0.0722)) < 0.5) "white" else "black"
  axis <- function(label) list(title=paste0(label," [",coordinate_unit,"]"),
    backgroundcolor=background,showbackground=TRUE,color=foreground,
    gridcolor=if (foreground == "white") "#333333" else "#dddddd",zeroline=FALSE)
  plot <- plotly::layout(plot,title=list(text="TOPAS geometry (input reconstruction)"),
    paper_bgcolor=background,font=list(color=foreground),
    scene=list(aspectmode="data",bgcolor=background,xaxis=axis("x"),yaxis=axis("y"),zaxis=axis("z")),
    legend=list(title=list(text="Components")))
  plot <- plotly::config(plot,displaylogo=FALSE)
  if (nrow(issues)) warning(nrow(issues)," geometry/source items could not be reconstructed; inspect view$issues.")
  if (!length(meshes) && !nrow(sources)) warning("No renderable geometry or source markers.")
  list(plot=plot,components=summary,sources=sources,issues=issues,assumptions=assumptions,
       meshes=meshes,transforms=transforms,coordinate_unit=coordinate_unit)
}

#' Check Geometry Reconstruction on a Small Synthetic Input
#' @return Invisibly TRUE if placements, mesh indices and a cylinder volume
#'   agree with known values. Requires the optional plotly package.
#' @export
topas_geometry_self_test <- function() {
  file <- tempfile(fileext=".txt")
  on.exit(unlink(file),add=TRUE)
  writeLines(c(
    's:Ge/Assembly/Type = "Group"',
    's:Ge/Assembly/Parent = "World"',
    'd:Ge/Assembly/TransX = 10 mm',
    'd:Ge/Assembly/RotZ = 90 deg',
    's:Ge/Box/Type = "TsBox"',
    's:Ge/Box/Parent = "Assembly"',
    's:Ge/Box/Material = "G4_WATER"',
    'd:Ge/Box/HLX = 1 mm',
    'd:Ge/Box/HLY = 2 mm',
    'd:Ge/Box/HLZ = 3 mm',
    'd:Ge/Box/TransX = 2 mm',
    's:Ge/Tube/Type = "TsCylinder"',
    's:Ge/Tube/Parent = "World"',
    's:Ge/Tube/Material = "G4_WATER"',
    'd:Ge/Tube/RMax = 2 mm',
    'd:Ge/Tube/RMin = 1 mm',
    'd:Ge/Tube/HL = 3 mm',
    's:Ge/Ball/Type = "TsSphere"',
    's:Ge/Ball/Parent = "World"',
    's:Ge/Ball/Material = "G4_WATER"',
    'd:Ge/Ball/RMax = 1 mm',
    's:So/Beam/Type = "Beam"',
    's:So/Beam/Component = "Box"'),file)
  view <- plot_topas_geometry(read_topas_input(file),resolution=40)
  stopifnot(nrow(view$issues)==0L,
    isTRUE(all.equal(unname(view$transforms$Box[1:3,4]),c(10,-2,0),tolerance=1e-10)),
    max(abs(colMeans(view$meshes$Box$vertices)-c(10,-2,0))) < 1e-10,
    max(abs(as.numeric(unlist(view$sources[1,c("x","y","z"),with=FALSE],use.names=FALSE))-c(10,-2,0))) < 1e-10)
  for (mesh in view$meshes) {
    f <- mesh$faces
    stopifnot(all(f >= 1L),all(f <= nrow(mesh$vertices)),ncol(f)==3L)
    edges <- rbind(f[,c(1,2)],f[,c(2,3)],f[,c(3,1)])
    edge_keys <- apply(edges,1,function(x) paste(sort(x),collapse=":"))
    stopifnot(all(table(edge_keys)==2L))
  }
  mesh <- view$meshes$Tube
  a <- mesh$vertices[mesh$faces[,1],,drop=FALSE]
  b <- mesh$vertices[mesh$faces[,2],,drop=FALSE]
  c <- mesh$vertices[mesh$faces[,3],,drop=FALSE]
  cross <- cbind(b[,2]*c[,3]-b[,3]*c[,2],b[,3]*c[,1]-b[,1]*c[,3],b[,1]*c[,2]-b[,2]*c[,1])
  volume <- abs(sum(rowSums(a*cross))/6)
  expected <- pi*(2^2-1^2)*6
  stopifnot(abs(volume/expected-1)<0.01)
  message("Geometry reconstruction checks passed.")
  invisible(TRUE)
}
