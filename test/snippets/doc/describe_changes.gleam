import dream_quality.{ValueChange}
import dream_quality/result.{
  type RuleChange, type RunResult, RuleChange, create_run_result,
  get_rule_changes, set_rule_changes,
}
import gleam/int
import gleam/list

/// A run in which the team made a rule of a package a warning.
pub fn create_changed_run() -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_rule_changes([
    RuleChange(rule: "Lint.NoNestedCase", package: "shop_standards", changes: [
      ValueChange(part: "severity", before: "error", after: "warn"),
    ]),
  ])
}

/// One line for each changed rule: "Lint.NoNestedCase of shop_standards,
/// 1 change".
pub fn describe_changes(run: RunResult) -> List(String) {
  list.map(get_rule_changes(run), describe_change)
}

fn describe_change(change: RuleChange) -> String {
  change.rule
  <> " of "
  <> change.package
  <> ", "
  <> int.to_string(list.length(change.changes))
  <> " change"
}
