import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{type RunResult, get_problems}
import gleam/int.{to_string}
import gleam/list.{length}

/// A reporter that prints only the number of problems, for a script that
/// counts them. `--reporter=count` chooses it.
pub fn count_reporter() -> Reporter {
  create_reporter(name: "count", format: format_count)
}

fn format_count(run: RunResult) -> String {
  run
  |> get_problems
  |> length
  |> to_string
}
