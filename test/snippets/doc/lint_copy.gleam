import dream_errors.{type Error}
import dream_quality.{
  type Offense, type StandardsError, default_rules, run_rules_on_file_at,
}
import gleam/list
import gleam/result

/// Lints a copy of a file, and reports each offense at the path of the
/// original.
pub fn get_offense_paths(
  copy: String,
  original: String,
) -> Result(List(String), Error(StandardsError)) {
  use report <- result.map(run_rules_on_file_at(
    read_path: copy,
    snapshot_path: original,
    rules: default_rules(),
  ))
  list.map(report.offenses, get_path)
}

fn get_path(offense: Offense) -> String {
  offense.path
}
