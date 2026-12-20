import dream_quality.{Exception, Problem}
import dream_quality/result.{
  type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
  create_run_result, get_diagnostics, get_exceptions, get_exit_code,
  get_fact_name, get_notes, get_off_rules, get_problems, get_rule_facts,
  get_rules, get_rules_not_run, is_checked, is_exceptions_listed, is_quiet,
  is_settings_listed, is_timed, is_warn_failing, set_exceptions,
  set_exceptions_listed, set_notes, set_off_rules, set_rules_not_run,
  set_settings_listed, set_timed, set_warn_fails,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Error}
import glance.{Span}
import gleam/int.{to_string}
import gleam/list.{length, map}
import gleam/option.{None, Some}
import gleam/string.{join}

/// Makes a run that stopped on a file it could not parse, with one rule
/// that ran, one rule that is off, one rule that `--only` left out, one
/// note and one exception that `--exceptions` lists.
pub fn create_stopped_run() -> RunResult {
  let ran =
    RuleResult(
      facts: get_rule_facts(no_nested_case(max_depth: 1)),
      files: 4,
      microseconds: 1200,
    )
  let broken =
    Diagnostic(
      path: "src/broken.gleam",
      place: Some(Place(line: 1, column: 16)),
      message: "could not parse: unexpected token \"{\"",
    )
  let kept =
    Exception(
      problem: Problem(
        suggestion: None,
        part: None,
        rule: "Lint.NoNestedCase",
        severity: Error,
        path: "src/legacy.gleam",
        span: Span(start: 70, end: 120),
        line: 3,
        column: 5,
        message: "case nested inside case, factor it into a helper",
        code: "    case b {",
      ),
      reason: "the old parser goes in the next release",
    )
  create_run_result(rules: [ran], problems: [], diagnostics: [broken])
  |> set_exceptions([kept])
  |> set_exceptions_listed(True)
  |> set_off_rules(["Lint.NoErrorDiscard"])
  |> set_rules_not_run(["Functions.FewParameters"])
  |> set_notes([
    "Git checked out no branch, so the rules of the branch name did not run.",
  ])
  |> set_warn_fails(True)
  |> set_timed(True)
  |> set_settings_listed(True)
}

/// Describes a run in one line, with every reader of a result.
pub fn describe_run(run: RunResult) -> String {
  let ran = map(get_rules(run), get_rule_line)
  join(
    [
      "ran " <> join(ran, ", "),
      "off " <> join(get_off_rules(run), ", "),
      "not run " <> join(get_rules_not_run(run), ", "),
      to_string(length(get_notes(run))) <> " notes",
      to_string(length(get_problems(run))) <> " problems",
      to_string(length(get_diagnostics(run))) <> " diagnostics",
      to_string(length(get_exceptions(run))) <> " exceptions",
      "exceptions listed " <> bool_to_word(is_exceptions_listed(run)),
      "quiet " <> bool_to_word(is_quiet(run)),
      "timed " <> bool_to_word(is_timed(run)),
      "settings listed " <> bool_to_word(is_settings_listed(run)),
      "warn fails " <> bool_to_word(is_warn_failing(run)),
      "checked " <> bool_to_word(is_checked(run)),
      "exit code " <> to_string(get_exit_code(run)),
    ],
    "; ",
  )
}

fn get_rule_line(ran: RuleResult) -> String {
  get_fact_name(ran.facts) <> " on " <> to_string(ran.files) <> " files"
}

fn bool_to_word(value: Bool) -> String {
  case value {
    True -> "yes"
    False -> "no"
  }
}
