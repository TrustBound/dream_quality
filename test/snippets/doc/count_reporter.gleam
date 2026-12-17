import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{type RunResult, get_problems}
import gleam/int
import gleam/list

/// A reporter that prints only the number of problems, for a script that
/// counts them. `--reporter=count` chooses it.
pub fn count_reporter() -> Reporter {
  create_reporter(name: "count", format: format_count)
}

fn format_count(run: RunResult) -> String {
  run
  |> get_problems
  |> list.length
  |> int.to_string
}
