# Column names evaluated by data.table and ggplot2 rather than as R bindings.
# "." is data.table's list shorthand inside [.data.table, not an imported function.
# Keep this list limited to names used in those data expressions.
utils::globalVariables(c(
  ".", "bin", "bin_width", "category", "changeable", "column", "count",
  "dataset", "definition_id", "display_label", "documentation", "effective",
  "energy", "energy_high", "energy_low", "energy_mid", "entity", "extra_id",
  "high", "horizontal", "label", "leaf", "low", "meaning", "meaning_source",
  "mid", "n_particles", "name", "particle", "plotted", "position", "prefix",
  "property", "raw_value", "relation", "severity", "source_file", "spectrum",
  "status", "sum_weight", "total_records", "total_weight", "unit", "value",
  "value_text", "vertical", "voxel_id", "weight", "width"
))
