import dream_errors.{type Error}
import dream_quality.{type Offense, type QualityError, run_rules_on_file}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// Runs two rules over one file and returns the rule of each offense, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
) -> Result(List(String), Error(QualityError)) {
  let rules = [no_nested_case(max_depth: 1), no_error_discard()]
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.offenses, get_rule)
}

fn get_rule(offense: Offense) -> String {
  offense.rule
}
