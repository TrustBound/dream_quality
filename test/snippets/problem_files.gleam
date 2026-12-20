import dream_quality.{type Problem}
import dream_quality/command.{run_standards}
import dream_quality/result.{get_problems}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{add_rule, create_standards, set_root}
import gleam/list.{map, unique}

/// The files where the standards of the team find a problem in the package
/// at `root`, for a dashboard of the team. It runs the same check as the
/// command, prints nothing and does not end the program.
pub fn run_problem_files(root root: String) -> List(String) {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> set_root(root)
  |> run_standards
  |> get_problems
  |> map(get_problem_path)
  |> unique
}

fn get_problem_path(problem: Problem) -> String {
  problem.path
}
