//// The parts of text that the reporters of the tool share: one line for
//// each problem and diagnostic, the groups by rule, the counts and the
//// times.

import dream_quality.{type Exception, type Problem}
import dream_quality/result.{
  type Diagnostic, type RuleResult, type RunResult, Place,
}
import dream_quality/severity
import gleam/dict
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/string

/// The problems of one rule, in the order of the result.
pub type Group {
  Group(rule: String, problems: List(Problem))
}

/// Text that holds a line break becomes one line: each break becomes a
/// space, so one report or one part of an explanation is one line. The
/// breaks are a line feed, a carriage return, both together, a next line
/// character, a line separator and a paragraph separator.
pub fn join_lines(text: String) -> String {
  text
  |> string.replace("\r\n", " ")
  |> string.replace("\n", " ")
  |> string.replace("\r", " ")
  |> string.replace("\u{0085}", " ")
  |> string.replace("\u{2028}", " ")
  |> string.replace("\u{2029}", " ")
}

/// The problems of the result, in groups by rule, with the groups in order
/// of rule name.
pub fn get_groups(run: RunResult) -> List(Group) {
  run
  |> result.get_problems
  |> list.group(get_problem_rule)
  |> group_to_list
  |> list.sort(compare_groups)
}

fn get_problem_rule(problem: Problem) -> String {
  problem.rule
}

fn group_to_list(groups: dict.Dict(String, List(Problem))) -> List(Group) {
  groups
  |> dict.to_list
  |> list.map(create_group)
}

fn create_group(entry: #(String, List(Problem))) -> Group {
  Group(rule: entry.0, problems: list.reverse(entry.1))
}

fn compare_groups(a: Group, b: Group) -> order.Order {
  string.compare(a.rule, b.rule)
}

/// The header of a group: the rule, and its count of errors or warnings.
pub fn format_group_header(group: Group) -> String {
  let count = list.length(group.problems)
  join_lines(group.rule) <> ", " <> format_severity_count(count, group)
}

/// The problems of one rule share the severity of the rule.
fn format_severity_count(count: Int, group: Group) -> String {
  case list.any(group.problems, is_warning) {
    True -> format_count(count, "warning", "warnings")
    False -> format_count(count, "error", "errors")
  }
}

fn is_warning(problem: Problem) -> Bool {
  problem.severity == severity.Warn
}

/// The why of a rule of the result, unless the run is quiet or the rule
/// has none.
pub fn get_shown_why(run: RunResult, rule: String) -> Option(String) {
  case result.is_quiet(run) {
    True -> None
    False ->
      run
      |> result.get_rules
      |> list.find(has_rule_name(_, rule))
      |> option.from_result
      |> option.then(get_rule_why)
  }
}

fn has_rule_name(rule_result: RuleResult, name: String) -> Bool {
  dream_quality.get_name(rule_result.rule) == name
}

fn get_rule_why(rule_result: RuleResult) -> Option(String) {
  dream_quality.get_why(rule_result.rule)
}

/// A problem as `path:line:column: [Rule] message`, on one line.
pub fn format_problem(problem: Problem) -> String {
  join_lines(
    format_place(problem) <> ": [" <> problem.rule <> "] " <> problem.message,
  )
}

/// A problem as `path:line:column: message`, on one line.
pub fn format_problem_message(problem: Problem) -> String {
  join_lines(format_place(problem) <> ": " <> problem.message)
}

fn format_place(problem: Problem) -> String {
  problem.path
  <> ":"
  <> int.to_string(problem.line)
  <> ":"
  <> int.to_string(problem.column)
}

/// A diagnostic as `path:line:column: message`, `path: message`, or only
/// the message when it has no path, on one line.
pub fn format_diagnostic(diagnostic: Diagnostic) -> String {
  case diagnostic.path, diagnostic.place {
    "", _ -> diagnostic.message
    path, None -> path <> ": " <> diagnostic.message
    path, Some(Place(line:, column:)) ->
      path
      <> ":"
      <> int.to_string(line)
      <> ":"
      <> int.to_string(column)
      <> ": "
      <> diagnostic.message
  }
  |> join_lines
}

/// A count with the singular or the plural word.
pub fn format_count(
  count: Int,
  singular singular: String,
  plural plural: String,
) -> String {
  case count {
    1 -> "1 " <> singular
    _ -> int.to_string(count) <> " " <> plural
  }
}

/// The count of the exceptions and of their files, and with
/// `--exceptions` one line for each, with its reason. A run with no
/// exception has no line.
pub fn format_exceptions(run: RunResult) -> List(String) {
  let exceptions = result.get_exceptions(run)
  case exceptions, result.is_exceptions_listed(run) {
    [], _ -> []
    _, False -> [format_exception_count(exceptions)]
    _, True -> [
      format_exception_count(exceptions),
      ..list.map(exceptions, format_exception)
    ]
  }
}

fn format_exception_count(exceptions: List(Exception)) -> String {
  let files =
    exceptions
    |> list.map(get_exception_path)
    |> list.unique
    |> list.length
  "Exceptions: "
  <> int.to_string(list.length(exceptions))
  <> " in "
  <> format_count(files, singular: "file", plural: "files")
}

fn get_exception_path(exception: Exception) -> String {
  exception.problem.path
}

fn format_exception(exception: Exception) -> String {
  join_lines(
    "  " <> format_problem(exception.problem) <> " -- " <> exception.reason,
  )
}

/// The line that names each rule of a rule package that the standards
/// changed, with what changed, or none when the team changed nothing.
pub fn format_rule_changes(run: RunResult) -> List(String) {
  case result.get_rule_changes(run) {
    [] -> []
    changes -> [
      join_lines(
        "Changed: " <> string.join(list.map(changes, format_rule_change), ", "),
      ),
    ]
  }
}

fn format_rule_change(change: result.RuleChange) -> String {
  change.rule
  <> " ("
  <> string.join(list.map(change.changes, format_setting_change), ", ")
  <> ")"
}

fn format_setting_change(change: dream_quality.SettingChange) -> String {
  case change {
    dream_quality.ValueChange(part:, before:, after:) ->
      part <> ": " <> before <> " -> " <> after
    dream_quality.OtherChange(part:) -> part <> " changed"
  }
}

/// The line that names the rules that did not run, or none when each rule
/// that is on ran.
pub fn format_rules_not_run(run: RunResult) -> List(String) {
  case result.get_rules_not_run(run) {
    [] -> []
    names -> [
      join_lines(
        "Not run: "
        <> string.join(names, ", ")
        <> ". Only a part of the rules ran.",
      ),
    ]
  }
}

/// The time block: a header, then one line for each rule that ran, or
/// nothing when the run did not ask for `--times`.
pub fn format_times(run: RunResult) -> List(String) {
  case result.is_timed(run) {
    False -> []
    True -> ["Times:", ..list.map(result.get_rules(run), format_rule_time)]
  }
}

fn format_rule_time(rule_result: RuleResult) -> String {
  join_lines(
    "  "
    <> dream_quality.get_name(rule_result.rule)
    <> ": "
    <> format_milliseconds(rule_result.microseconds)
    <> ", "
    <> format_count(rule_result.files, "file", "files")
    <> format_text_paths(rule_result.rule),
  )
}

/// The files that a rule of texts reads, after the count of its files.
fn format_text_paths(rule: dream_quality.Rule) -> String {
  case dream_quality.get_text_paths(rule) {
    [] -> ""
    paths -> ", reads " <> string.join(paths, ", ")
  }
}

/// Microseconds as milliseconds with one decimal, rounded down.
fn format_milliseconds(microseconds: Int) -> String {
  int.to_string(microseconds / 1000)
  <> "."
  <> int.to_string(microseconds % 1000 / 100)
  <> " ms"
}

/// Checks whether a run stopped before it checked a file. Such a run has no
/// count of problems, no rules that are off and no rules that did not run:
/// it shows only its diagnostics, which say what to do.
pub fn is_stopped_unchecked(run: RunResult) -> Bool {
  result.get_diagnostics(run) != [] && !result.is_checked(run)
}
