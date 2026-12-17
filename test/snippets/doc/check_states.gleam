import dream_quality.{type Problem}
import dream_quality/result.{
  type RunResult, type StaleLines, StaleLines, create_run_result,
  get_old_problems, get_stale_lines, is_strict, set_old_problems,
  set_stale_lines, set_strict,
}
import gleam/int.{to_string}
import gleam/list.{count, length}

/// A strict check with old problems, and lines that the branch made old.
pub fn create_checked_run(old: List(Problem)) -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_old_problems(old)
  |> set_stale_lines([
    StaleLines(
      path: "src/shop/cart.gleam",
      place: "fn load_cart",
      rule: "Lint.NoNestedCase",
      lines: 2,
      caused: True,
    ),
  ])
  |> set_strict(True)
}

/// "2 old problems, 1 place with old lines of this branch, strict"
pub fn describe_check(run: RunResult) -> String {
  to_string(length(get_old_problems(run)))
  <> " old problems, "
  <> to_string(count(get_stale_lines(run), is_caused))
  <> " place with old lines of this branch"
  <> describe_strict(is_strict(run))
}

fn is_caused(stale: StaleLines) -> Bool {
  stale.caused
}

fn describe_strict(strict: Bool) -> String {
  case strict {
    True -> ", strict"
    False -> ""
  }
}
