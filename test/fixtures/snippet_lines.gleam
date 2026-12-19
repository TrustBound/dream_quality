//// The rules and the lines of the problems of the snippets.

import dream_quality.{
  type LintReport, type Problem, type Rule, byte_to_position,
  run_rules_on_file_at,
}
import fixtures/rule_sets.{get_core_rules}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{map}

/// The rule and the line of each problem of the core rules in the snippet
/// test/snippets/rules/<name>.gleam.
pub fn get_rules_and_lines(name: String) -> List(#(String, Int)) {
  get_rules_and_lines_with(name, get_core_rules())
}

/// The rule and the line of each problem of `rules` in the snippet, read as
/// a file of src.
pub fn get_rules_and_lines_with(
  name: String,
  rules: List(Rule),
) -> List(#(String, Int)) {
  // Read as source, as a file of src would be: some rules skip tests.
  let assert Ok(report) =
    run_rules_on_file_at(
      "test/snippets/rules/" <> name <> ".gleam",
      "src/" <> name <> ".gleam",
      create_valid_rules(rules),
    )
  map(report.problems, get_rule_and_line(_, report.source))
}

/// The rule and the line of the problem in the source.
pub fn get_rule_and_line(problem: Problem, source: String) -> #(String, Int) {
  let #(line, _column) = byte_to_position(source, problem.span.start)
  #(problem.rule, line)
}

/// The message of each problem of the report.
pub fn get_messages(report: LintReport) -> List(String) {
  map(report.problems, get_message)
}

/// The message of the problem.
pub fn get_message(problem: Problem) -> String {
  problem.message
}
