import dream_quality/result.{
  type FileCount, type RuleNumbers, type RunResult, FileCount, UnknownFiles,
  get_percent, get_rule_numbers,
}
import gleam/int.{to_string}
import gleam/list.{map}
import gleam/option.{None, Some}
import gleam/string.{join}

/// "Lint.NoNestedCase: 24 problems, 489 of 512 files have none, 95.5%"
pub fn describe_numbers(run: RunResult) -> String {
  get_rule_numbers(run)
  |> map(describe_rule_numbers)
  |> join("\n")
}

fn describe_rule_numbers(numbers: RuleNumbers) -> String {
  numbers.rule
  <> ": "
  <> to_string(numbers.problems)
  <> " problems"
  <> describe_files(numbers.files)
  <> describe_percent(numbers)
}

fn describe_files(files: FileCount) -> String {
  case files {
    FileCount(clean:, whole:) ->
      ", "
      <> to_string(clean)
      <> " of "
      <> to_string(whole)
      <> " files have none"
    UnknownFiles -> ""
  }
}

fn describe_percent(numbers: RuleNumbers) -> String {
  case get_percent(numbers) {
    Some(percent) -> ", " <> percent <> "%"
    None -> ""
  }
}
