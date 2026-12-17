import dream_errors.{type Error}
import dream_quality.{type Problem, type QualityError, run_rules_on_file_at}
import dream_quality/rules/code.{no_nested_case}
import gleam/list
import gleam/result

/// Lints a copy of a file, and reports each problem at the path of the
/// original.
pub fn get_problem_paths(
  copy: String,
  original: String,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(
    run_rules_on_file_at(read_path: copy, snapshot_path: original, rules: [
      no_nested_case(max_depth: 1),
    ]),
  )
  list.map(report.problems, get_path)
}

fn get_path(problem: Problem) -> String {
  problem.path
}
