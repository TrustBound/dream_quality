import dream_quality/result.{
  type RunResult, FileCount, NoStartNumbers, NumbersAtStart, RuleNumbers,
  create_run_result, get_start_numbers, is_numbered, set_numbered,
  set_start_numbers,
}
import gleam/int.{to_string}
import gleam/list.{length}

/// A run of `check --numbers` on a branch, with the numbers of one rule
/// where the branch began.
pub fn create_compared_run() -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_numbered(True)
  |> set_start_numbers(
    NumbersAtStart([
      RuleNumbers(
        rule: "Lint.NoNestedCase",
        problems: 27,
        files: FileCount(clean: 486, whole: 512),
      ),
    ]),
  )
}

/// "numbers shown, 1 rule compared"
pub fn describe_comparison(run: RunResult) -> String {
  let shown = format_numbered(run)
  case get_start_numbers(run) {
    NumbersAtStart(numbers) ->
      shown <> to_string(length(numbers)) <> " rule compared"
    NoStartNumbers(reason) -> shown <> "no comparison: " <> reason
  }
}

fn format_numbered(run: RunResult) -> String {
  case is_numbered(run) {
    True -> "numbers shown, "
    False -> "numbers not shown, "
  }
}
