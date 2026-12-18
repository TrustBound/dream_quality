//// Problems, diagnostics and rule results for the tests of a run result.

import dream_quality.{type Problem, Problem}
import dream_quality/result.{
  type Diagnostic, type RuleResult, Diagnostic, RuleResult, get_rule_facts,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{type Severity, Error}
import glance.{Span}
import gleam/option.{None}

/// A problem of `Lint.NoNestedCase` in src/grade.gleam, at this severity.
pub fn create_problem(severity: Severity) -> Problem {
  Problem(
    suggestion: None,
    part: None,
    path: "src/grade.gleam",
    rule: "Lint.NoNestedCase",
    severity:,
    span: Span(start: 40, end: 52),
    line: 3,
    column: 13,
    message: "case nested 2 deep, the most is 1",
    code: "    1 -> case b {",
  )
}

/// A problem of `rule` in the file at `path`.
pub fn create_problem_at(path: String, rule rule: String) -> Problem {
  Problem(..create_problem(Error), path:, rule:)
}

/// A diagnostic of a file that did not parse.
pub fn create_diagnostic() -> Diagnostic {
  Diagnostic(path: "src/broken.gleam", place: None, message: "could not parse")
}

/// The result of `Lint.NoNestedCase` on this many files.
pub fn create_rule_result(files: Int) -> RuleResult {
  RuleResult(
    facts: get_rule_facts(no_nested_case(max_depth: 1)),
    files:,
    microseconds: 10,
  )
}
