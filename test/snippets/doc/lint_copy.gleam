import dream_errors.{type Error}
import dream_quality.{
  type Problem, type QualityError, type ValidRules, run_rules_on_file_at,
}
import gleam/list
import gleam/result

/// Lints a copy of a file with rules that `validate_rules` checked, and
/// reports each problem at the path of the original.
pub fn get_problem_paths(
  copy: String,
  original: String,
  rules rules: ValidRules,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(run_rules_on_file_at(
    read_path: copy,
    snapshot_path: original,
    rules:,
  ))
  list.map(report.problems, get_path)
}

fn get_path(problem: Problem) -> String {
  problem.path
}
