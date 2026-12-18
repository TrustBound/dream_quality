//// Reporters of the tests.

import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{type RunResult, get_problems}
import gleam/list.{map}
import gleam/string.{inspect, join}

/// The reporter `lines`: each problem of the run as Gleam shows the value,
/// one on each line, so two runs with the same text have the same problems.
pub fn create_line_reporter() -> Reporter {
  create_reporter(name: "lines", format: format_problem_lines)
}

fn format_problem_lines(run: RunResult) -> String {
  run
  |> get_problems
  |> map(inspect)
  |> join("\n")
}
