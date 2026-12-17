import dream_quality.{get_name}
import dream_quality/result.{
  type RuleResult, type RunResult, Diagnostic, Place, RuleResult,
  create_run_result, get_diagnostics, get_exit_code, get_off_rules, get_problems,
  get_rules, get_rules_not_run, is_quiet, is_timed, set_off_rules,
  set_rules_not_run, set_timed, set_warn_fails,
}
import dream_quality/rules/code.{no_nested_case}
import gleam/int
import gleam/list
import gleam/option.{Some}
import gleam/string

/// Makes a run that stopped on a file it could not parse, with one rule
/// that ran, one rule that is off and one rule that `--only` left out.
pub fn create_stopped_run() -> RunResult {
  let ran =
    RuleResult(rule: no_nested_case(max_depth: 1), files: 4, microseconds: 1200)
  let broken =
    Diagnostic(
      path: "src/broken.gleam",
      place: Some(Place(line: 1, column: 16)),
      message: "could not parse: unexpected token \"{\"",
    )
  create_run_result(rules: [ran], problems: [], diagnostics: [broken])
  |> set_off_rules(["Lint.NoErrorDiscard"])
  |> set_rules_not_run(["Functions.FewParameters"])
  |> set_warn_fails(True)
  |> set_timed(True)
}

/// Describes a run in one line, with every reader of a result.
pub fn describe_run(run: RunResult) -> String {
  let ran = list.map(get_rules(run), get_rule_line)
  string.join(
    [
      "ran " <> string.join(ran, ", "),
      "off " <> string.join(get_off_rules(run), ", "),
      "not run " <> string.join(get_rules_not_run(run), ", "),
      int.to_string(list.length(get_problems(run))) <> " problems",
      int.to_string(list.length(get_diagnostics(run))) <> " diagnostics",
      "quiet " <> bool_to_word(is_quiet(run)),
      "timed " <> bool_to_word(is_timed(run)),
      "exit code " <> int.to_string(get_exit_code(run)),
    ],
    "; ",
  )
}

fn get_rule_line(ran: RuleResult) -> String {
  get_name(ran.rule) <> " on " <> int.to_string(ran.files) <> " files"
}

fn bool_to_word(value: Bool) -> String {
  case value {
    True -> "yes"
    False -> "no"
  }
}
