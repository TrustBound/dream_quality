import dream_errors.{type Error}
import dream_standards.{
  type Offense, type StandardsError, default_rules, run_rules_on_file,
}
import gleam/list
import gleam/result

/// Runs the default rules over one file and returns the rule of each
/// offense, in the order of the file.
pub fn get_rule_names_in_file(
  path: String,
) -> Result(List(String), Error(StandardsError)) {
  use report <- result.map(run_rules_on_file(path, default_rules()))
  list.map(report.offenses, get_rule)
}

fn get_rule(offense: Offense) -> String {
  offense.rule
}
