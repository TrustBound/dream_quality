import dream_errors.{type Error}
import dream_quality.{
  type Problem, type QualityError, type RuleProblem, type ValidRules,
  run_rules_on_file, validate_rules,
}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// The two rules of the run, checked one time before any file is read.
pub fn get_rules() -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([no_nested_case(max_depth: 1), no_error_discard()])
}

/// Runs the rules over one file and returns the rule of each problem, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
  rules: ValidRules,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.problems, get_rule)
}

fn get_rule(problem: Problem) -> String {
  problem.rule
}
