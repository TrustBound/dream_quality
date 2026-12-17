import dream_errors.{type Error}
import dream_quality.{type Offense, type QualityError, run_rules_on_file_at}
import dream_quality/rules/code.{no_nested_case}
import gleam/list
import gleam/result

/// Lints a copy of a file, and reports each offense at the path of the
/// original.
pub fn get_offense_paths(
  copy: String,
  original: String,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(
    run_rules_on_file_at(read_path: copy, snapshot_path: original, rules: [
      no_nested_case(max_depth: 1),
    ]),
  )
  list.map(report.offenses, get_path)
}

fn get_path(offense: Offense) -> String {
  offense.path
}
