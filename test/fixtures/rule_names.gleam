//// The names of the rules that a run reports, file by file.

import dream_quality.{
  type FileOutcome, type PackageFile, type Problem, type Rule, run_rules_on_file,
  run_rules_on_package,
}
import fixtures/valid_rules.{create_valid_rules}

import dream_errors.{get_message}
import fixtures/rule_sets.{get_core_rules}
import gleam/list.{map}

/// The core rules of the tests.
pub fn get_rules_default() -> List(Rule) {
  get_core_rules()
}

/// The name of the rule of the problem.
pub fn get_rule(problem: Problem) -> String {
  problem.rule
}

/// The rule of each problem of the file, or the error when it cannot be
/// checked.
pub fn get_rule_names(path: String, rules: List(Rule)) -> List(String) {
  case run_rules_on_file(path, create_valid_rules(rules)) {
    Ok(report) -> map(report.problems, get_rule)
    Error(error) -> [get_message(error)]
  }
}

/// The rule of each problem of each file of the package.
pub fn get_package_rule_names(
  files: List(PackageFile),
  rules: List(Rule),
) -> List(List(String)) {
  map(
    run_rules_on_package(files, create_valid_rules(rules)).files,
    get_outcome_rule_names,
  )
}

/// The rule of each problem of the outcome, or its error.
pub fn get_outcome_rule_names(outcome: FileOutcome) -> List(String) {
  case outcome.report {
    Ok(report) -> map(report.problems, get_rule)
    Error(error) -> [get_message(error)]
  }
}
