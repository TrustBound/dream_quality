import dream_quality.{get_name}
import dream_quality/standards.{
  type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
}
import gleam/list.{map}

/// Reads back the settings of a run: the rule names, the paths, the
/// excluded files, and whether a warning fails the run.
pub fn get_standards_settings(
  standards: Standards,
) -> #(List(String), List(String), List(String), Bool) {
  #(
    map(get_rules(standards), get_name),
    get_paths(standards),
    get_exclude(standards),
    get_warn_fails(standards),
  )
}
