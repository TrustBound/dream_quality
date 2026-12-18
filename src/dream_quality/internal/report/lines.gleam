//// The parts of text that the reporters of the tool share: one line for
//// each problem and diagnostic, the groups by rule, the counts and the
//// times.

import dream_quality.{
  type Exception, type Problem, type SettingChange, type SettingValue,
  OtherChange, ValueChange, format_setting_value, get_part, get_setting_name,
}
import dream_quality/internal/report/sarif_bag.{get_kind_name}
import dream_quality/result.{
  type Diagnostic, type DocumentState, type GonePlace, type RuleChange,
  type RuleFacts, type RuleInput, type RuleResult, type RunResult,
  type StaleLines, AllModules, AllProblems, DocumentConflicted, DocumentCreated,
  DocumentKept, DocumentNotCompared, DocumentOutOfDate, DocumentTypesNotCompared,
  DocumentUnread, DocumentUpToDate, DocumentWritten, EachModule, GoneFile,
  GoneItem, Messages, NewProblems, Place, Reader, Repository, TextFiles,
  get_diagnostics, get_document_states, get_exceptions, get_fact_exclude,
  get_fact_guidance, get_fact_include, get_fact_input, get_fact_name,
  get_fact_part_guidances, get_fact_settings, get_fact_severity, get_fact_why,
  get_gone_places, get_notes, get_off_rules, get_old_problems, get_problems,
  get_recorded_problems, get_rule_changes, get_rules, get_rules_not_run,
  get_shown_problems, get_stale_lines, is_checked, is_exceptions_listed,
  is_quiet, is_settings_listed, is_strict, is_timed,
}
import dream_quality/severity.{type Severity, Off, Warn}
import gleam/dict.{type Dict, to_list}
import gleam/int.{to_string}
import gleam/list.{
  all, any, append, contains, filter, find, first, flatten, length, map, reverse,
  sort, unique,
}
import gleam/option.{type Option, None, Some, from_result, then, unwrap}
import gleam/order.{type Order}
import gleam/string.{compare, join, replace, split, trim_end}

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
  |> replace("\r\n", " ")
  |> replace("\n", " ")
  |> replace("\r", " ")
  |> replace("\u{0085}", " ")
  |> replace("\u{2028}", " ")
  |> replace("\u{2029}", " ")
}

/// The problems of the result, in groups by rule, with the groups in order
/// of rule name.
pub fn get_groups(run: RunResult) -> List(Group) {
  run
  |> get_problems
  |> list.group(get_problem_rule)
  |> group_to_list
  |> sort(compare_groups)
}

/// The header of a group: the rule, and its count of errors or warnings.
pub fn format_group_header(group: Group) -> String {
  let count = length(group.problems)
  join_lines(group.rule) <> ", " <> format_severity_count(count, group)
}

/// The why of a rule of the result, unless the run is quiet or the rule
/// has none.
pub fn get_shown_why(run: RunResult, rule: String) -> Option(String) {
  case is_quiet(run) {
    True -> None
    False ->
      run
      |> get_rules
      |> find(has_rule_name(_, rule))
      |> from_result
      |> then(get_rule_why)
  }
}

/// The guidance of a team for a rule of the result, unless the run is
/// quiet or the rule has none.
pub fn get_shown_guidance(run: RunResult, rule: String) -> Option(String) {
  case is_quiet(run) {
    True -> None
    False ->
      find_rule(run, rule)
      |> then(get_rule_guidance)
  }
}

/// The guidance of a team for the part of the rule that a problem is
/// about, when the problem names a part and the team gave its guidance.
pub fn get_part_guidance(run: RunResult, problem: Problem) -> Option(String) {
  case get_part(problem), find_rule(run, problem.rule) {
    Some(part), Some(rule_result) ->
      get_fact_part_guidances(rule_result.facts)
      |> find(is_guidance_of(_, part))
      |> from_result
      |> option.map(get_guidance_text)
    _, _ -> None
  }
}

/// A problem as `path:line:column: [Rule] message`, on one line, or as
/// `path: [Rule] message` for a problem about a whole file.
pub fn format_problem(problem: Problem) -> String {
  join_lines(
    format_place(problem) <> ": [" <> problem.rule <> "] " <> problem.message,
  )
}

/// A problem as `path:line:column: message`, on one line.
pub fn format_problem_message(problem: Problem) -> String {
  join_lines(format_place(problem) <> ": " <> problem.message)
}

/// A diagnostic as `path:line:column: message`, `path: message`, or only
/// the message when it has no path, on one line.
pub fn format_diagnostic(diagnostic: Diagnostic) -> String {
  format_diagnostic_text(diagnostic)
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
    _ -> to_string(count) <> " " <> plural
  }
}

/// The count of the exceptions and of their files, and with
/// `--exceptions` one line for each, with its reason. A run with no
/// exception has no line.
pub fn format_exceptions(run: RunResult) -> List(String) {
  format_exception_lines(get_exceptions(run), listed: is_exceptions_listed(run))
}

/// The line that names each rule of a rule package that the standards
/// changed, with what changed, or none when the team changed nothing.
pub fn format_rule_changes(run: RunResult) -> List(String) {
  case get_rule_changes(run) {
    [] -> []
    changes -> [
      join_lines("Changed: " <> join(map(changes, format_rule_change), ", ")),
    ]
  }
}

/// One line for each note of the run.
pub fn format_notes(run: RunResult) -> List(String) {
  map(get_notes(run), join_lines)
}

/// The line that names the rules that did not run, or none when each rule
/// that is on ran.
pub fn format_rules_not_run(run: RunResult) -> List(String) {
  case get_rules_not_run(run) {
    [] -> []
    names -> [
      join_lines(
        "Not run: " <> join(names, ", ") <> ". Only a part of the rules ran.",
      ),
    ]
  }
}

/// One sentence for each file of the standards that the run wrote or
/// compared, such as "STANDARDS.md is up to date.".
pub fn format_documents(run: RunResult) -> List(String) {
  get_document_states(run)
  |> filter(is_file_state)
  |> map(format_run_document(_, run))
}

/// The note of a run whose rules that read types were not compared with
/// the start of the branch, on a line of its own.
pub fn format_types_note(run: RunResult) -> List(String) {
  get_document_states(run)
  |> filter(is_types_state)
  |> map(format_document)
}

/// The line with the number of problems that the baseline has, or none.
pub fn format_recorded(run: RunResult) -> List(String) {
  case get_recorded_problems(run) {
    [] -> []
    recorded -> [
      "Baseline: "
      <> format_count(length(recorded), singular: "problem", plural: "problems")
      <> " in "
      <> format_count(
        length(unique(map(recorded, get_problem_path))),
        singular: "file",
        plural: "files",
      ),
    ]
  }
}

/// The line with the number of problems that the baseline has, and when
/// the run shows all problems, as with `--all`, one line for each of them
/// below it.
pub fn format_recorded_problems(run: RunResult) -> List(String) {
  case get_shown_problems(run) {
    NewProblems -> format_recorded(run)
    AllProblems ->
      append(
        format_recorded(run),
        map(get_recorded_problems(run), format_recorded_problem),
      )
  }
}

/// A strict check says why each problem and each line must match.
pub fn format_strict(run: RunResult) -> List(String) {
  case is_strict(run) {
    True -> [
      "This branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.",
    ]
    False -> []
  }
}

/// The count of the problems that were there before the branch began,
/// with no line in the baseline, and their rules. They do not fail.
pub fn format_old_problems(run: RunResult) -> List(String) {
  case get_old_problems(run) {
    [] -> []
    old -> [
      "Before this branch: "
      <> format_count(length(old), singular: "problem", plural: "problems")
      <> " of "
      <> join(unique(sort(map(old, get_problem_rule), compare)), ", ")
      <> " with no line in the baseline. They do not fail this branch.",
    ]
  }
}

/// One line for each place where the baseline has more lines than
/// problems. Lines that the branch made old fail the check.
pub fn format_stale_lines(run: RunResult) -> List(String) {
  map(get_stale_lines(run), format_stale)
}

/// One line for each place of the baseline that is gone, with the
/// arguments that carry its lines to a new name.
pub fn format_gone_places(run: RunResult) -> List(String) {
  map(get_gone_places(run), format_gone_place)
}

/// The time block: a header, then one line for each rule that ran, or
/// nothing when the run did not ask for `--times`.
pub fn format_times(run: RunResult) -> List(String) {
  case is_timed(run) {
    False -> []
    True -> ["Times:", ..map(get_rules(run), format_rule_time)]
  }
}

/// The settings block of `--config`: a header, then one line for each rule
/// that ran, with its final severity, include, exclude and settings, the
/// package that gave it when the team changed it, and the value in the
/// package of each part that the team changed. A last line names the rules
/// that are off. Nothing when the run did not ask for `--config`.
pub fn format_settings(run: RunResult) -> List(String) {
  case is_settings_listed(run) {
    False -> []
    True ->
      flatten([
        ["Settings:"],
        map(get_rules(run), format_rule_settings(_, get_rule_changes(run))),
        format_off_settings(get_off_rules(run)),
      ])
  }
}

/// Checks whether a run stopped before it checked a file. Such a run has no
/// count of problems, no rules that are off and no rules that did not run:
/// it shows only its diagnostics, which say what to do.
pub fn is_stopped_unchecked(run: RunResult) -> Bool {
  get_diagnostics(run) != [] && !is_checked(run)
}

fn find_rule(run: RunResult, rule: String) -> Option(RuleResult) {
  run
  |> get_rules
  |> find(has_rule_name(_, rule))
  |> from_result
}

fn get_rule_guidance(rule_result: RuleResult) -> Option(String) {
  get_fact_guidance(rule_result.facts)
}

fn is_guidance_of(guidance: #(String, String), part: String) -> Bool {
  trim_end(guidance.0) == trim_end(part)
}

fn get_guidance_text(guidance: #(String, String)) -> String {
  guidance.1
}

/// A baseline that a warning kept: the warning passes the run, so the
/// sentence says how to accept it, with the rules of the warnings.
fn format_run_document(state: DocumentState, run: RunResult) -> String {
  case state, get_warning_rules(get_problems(run)) {
    DocumentKept(..), [_, ..] as rules ->
      format_document(state)
      <> " Each of them is a warning, which does not fail the run. To accept them, run baseline record with each rule: "
      <> join(rules, ", ")
      <> "."
    _, _ -> format_document(state)
  }
}

/// The rules of the problems, when each problem is a warning. A run with
/// an error, or with no problem, has none.
/// Whether the run has problems, and each one is a warning.
fn is_all_warnings(problems: List(Problem)) -> Bool {
  problems != [] && all(problems, is_warning)
}

fn get_warning_rules(problems: List(Problem)) -> List(String) {
  case is_all_warnings(problems) {
    True -> problems |> map(get_problem_rule) |> unique |> sort(string.compare)
    False -> []
  }
}

fn is_file_state(state: DocumentState) -> Bool {
  !is_types_state(state)
}

fn is_types_state(state: DocumentState) -> Bool {
  case state {
    DocumentTypesNotCompared(..) -> True
    _ -> False
  }
}

fn format_recorded_problem(problem: Problem) -> String {
  join_lines("  " <> format_problem(problem))
}

fn format_rule_settings(ran: RuleResult, changes: List(RuleChange)) -> String {
  let name = get_fact_name(ran.facts)
  let #(package, changed) = case find(changes, is_change_of_rule(_, name)) {
    Ok(change) -> #(" from " <> change.package, change.changes)
    Error(Nil) -> #("", [])
  }
  let parts = get_setting_parts(ran.facts)
  let names = map(parts, first_of_pair)
  let shown =
    list.append(
      map(parts, format_setting_part(_, changed)),
      changed |> filter(is_not_shown(_, names)) |> map(format_setting_change),
    )
  join_lines("  " <> name <> package <> ": " <> join(shown, ", "))
}

fn is_change_of_rule(change: RuleChange, name: String) -> Bool {
  change.rule == name
}

fn first_of_pair(pair: #(String, String)) -> String {
  pair.0
}

/// The parts of a rule that have a short value: the severity, the include
/// and the exclude when they hold a pattern, and each setting.
fn get_setting_parts(facts: RuleFacts) -> List(#(String, String)) {
  flatten([
    [#("severity", format_severity(get_fact_severity(facts)))],
    get_pattern_part("include", get_fact_include(facts)),
    get_pattern_part("exclude", get_fact_exclude(facts)),
    get_kinds_part(get_fact_input(facts)),
    map(get_fact_settings(facts), get_value_part),
  ])
}

/// The kinds of message that a rule of messages reads.
fn get_kinds_part(input: RuleInput) -> List(#(String, String)) {
  case input {
    Messages(kinds:) -> [#("kinds", join(map(kinds, get_kind_name), " "))]
    AllModules | EachModule | TextFiles(..) | Reader(..) | Repository(..) -> []
  }
}

fn get_pattern_part(
  part: String,
  patterns: List(String),
) -> List(#(String, String)) {
  case patterns {
    [] -> []
    _ -> [#(part, join(patterns, " "))]
  }
}

fn get_value_part(value: SettingValue) -> #(String, String) {
  #(get_setting_name(value), format_setting_value(value))
}

/// The severity of a rule that ran. A rule that is off does not run, so the
/// line of a result never holds `Off`, as in the level of the SARIF log.
fn format_severity(chosen: Severity) -> String {
  case chosen {
    Warn -> "warn"
    severity.Error | Off -> "error"
  }
}

/// A part and its value, and the value in the package when the team
/// changed it.
fn format_setting_part(
  part: #(String, String),
  changed: List(SettingChange),
) -> String {
  case find(changed, is_value_change_of(_, part.0)) {
    Ok(ValueChange(before:, ..)) ->
      part.0 <> " " <> part.1 <> " (the package has " <> before <> ")"
    Ok(OtherChange(..)) | Error(Nil) -> part.0 <> " " <> part.1
  }
}

fn is_value_change_of(change: SettingChange, name: String) -> Bool {
  case change {
    ValueChange(part:, ..) -> part == name
    OtherChange(..) -> False
  }
}

/// A change of a part that the line does not show with a value, such as
/// the input or the why.
fn is_not_shown(change: SettingChange, names: List(String)) -> Bool {
  case change {
    ValueChange(part:, ..) -> !contains(names, part)
    OtherChange(..) -> True
  }
}

fn format_off_settings(names: List(String)) -> List(String) {
  case names {
    [] -> []
    _ -> [join_lines("  Off: " <> join(names, ", "))]
  }
}

fn format_diagnostic_text(diagnostic: Diagnostic) -> String {
  case diagnostic.path, diagnostic.place {
    "", _ -> diagnostic.message
    path, None -> path <> ": " <> diagnostic.message
    path, Some(Place(line:, column:)) ->
      path
      <> ":"
      <> to_string(line)
      <> ":"
      <> to_string(column)
      <> ": "
      <> diagnostic.message
  }
}

fn format_exception_lines(
  exceptions: List(Exception),
  listed listed: Bool,
) -> List(String) {
  case exceptions, listed {
    [], _ -> []
    _, False -> [format_exception_count(exceptions)]
    _, True -> [
      format_exception_count(exceptions),
      ..map(exceptions, format_exception)
    ]
  }
}

fn get_problem_rule(problem: Problem) -> String {
  problem.rule
}

fn group_to_list(groups: Dict(String, List(Problem))) -> List(Group) {
  groups
  |> to_list
  |> map(create_group)
}

fn create_group(entry: #(String, List(Problem))) -> Group {
  Group(rule: entry.0, problems: reverse(entry.1))
}

fn compare_groups(a: Group, b: Group) -> Order {
  compare(a.rule, b.rule)
}

/// The problems of one rule share the severity of the rule.
fn format_severity_count(count: Int, group: Group) -> String {
  case any(group.problems, is_warning) {
    True -> format_count(count, "warning", "warnings")
    False -> format_count(count, "error", "errors")
  }
}

fn is_warning(problem: Problem) -> Bool {
  problem.severity == Warn
}

fn has_rule_name(rule_result: RuleResult, name: String) -> Bool {
  get_fact_name(rule_result.facts) == name
}

fn get_rule_why(rule_result: RuleResult) -> Option(String) {
  get_fact_why(rule_result.facts)
}

/// The path, the line and the column. A problem about a whole file, such
/// as a file that does not exist, has only its path.
fn format_place(problem: Problem) -> String {
  case problem.line {
    0 -> problem.path
    line ->
      problem.path <> ":" <> to_string(line) <> ":" <> to_string(problem.column)
  }
}

fn format_exception_count(exceptions: List(Exception)) -> String {
  let files =
    exceptions
    |> map(get_exception_path)
    |> unique
    |> length
  "Exceptions: "
  <> to_string(length(exceptions))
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

fn format_rule_change(change: RuleChange) -> String {
  change.rule
  <> " ("
  <> join(map(change.changes, format_setting_change), ", ")
  <> ")"
}

fn format_setting_change(change: SettingChange) -> String {
  case change {
    ValueChange(part:, before:, after:) ->
      part <> ": " <> before <> " -> " <> after
    OtherChange(part:) -> part <> " changed"
  }
}

fn format_rule_time(rule_result: RuleResult) -> String {
  join_lines(
    "  "
    <> get_fact_name(rule_result.facts)
    <> ": "
    <> format_milliseconds(rule_result.microseconds)
    <> ", "
    <> format_count(rule_result.files, "file", "files")
    <> format_text_paths(rule_result.facts),
  )
}

/// The files that a rule of texts reads, after the count of its files.
fn format_text_paths(facts: RuleFacts) -> String {
  case get_fact_input(facts) {
    TextFiles(paths: [_, ..] as paths) -> ", reads " <> join(paths, ", ")
    _ -> ""
  }
}

/// Microseconds as milliseconds with one decimal, rounded down.
fn format_milliseconds(microseconds: Int) -> String {
  to_string(microseconds / 1000)
  <> "."
  <> to_string(microseconds % 1000 / 100)
  <> " ms"
}

fn format_document(state: DocumentState) -> String {
  case state {
    DocumentWritten(path:) -> path <> " was updated."
    DocumentCreated(path:) -> path <> " was written."
    DocumentUpToDate(path:) -> path <> " is up to date."
    DocumentKept(path:) ->
      path
      <> " was not written, because the run found a problem that it does not have."
    DocumentOutOfDate(path:) -> path <> " is out of date. A full run writes it."
    DocumentConflicted(path:, caused: True) ->
      path
      <> " has the conflict signs of Git. A full run reads both sides and writes it."
    DocumentConflicted(path:, caused: False) ->
      path
      <> " has the conflict signs of Git, as it had at the start of this branch. A full run reads both sides and writes it."
    DocumentNotCompared(path: _, reason:) ->
      reason <> ". So each problem with no line fails, as on the base branch."
    DocumentTypesNotCompared(path: _, reason:) -> reason <> "."
    DocumentUnread(path:, problems: _) ->
      path
      <> " could not be read, so the run does not show these problems: correct the baseline, and run again."
  }
}

fn format_stale(stale: StaleLines) -> String {
  stale.path
  <> ": the baseline has "
  <> format_count(stale.lines, singular: "line", plural: "lines")
  <> " of "
  <> stale.rule
  <> " in "
  <> stale.place
  <> " with no problem. "
  <> format_stale_cause(stale.caused, lines: stale.lines)
}

fn format_stale_cause(caused: Bool, lines lines: Int) -> String {
  case caused, lines {
    True, 1 -> "This branch made it old: a full run removes it."
    True, _ -> "This branch made them old: a full run removes them."
    False, 1 -> "The next full run removes it."
    False, _ -> "The next full run removes them."
  }
}

fn format_gone_place(gone: GonePlace) -> String {
  case gone {
    GoneFile(path:, lines:) ->
      format_gone(path, lines:, old: path, new: "<new path>")
    GoneItem(path:, lines:, place:) ->
      format_gone(
        place <> " in " <> path,
        lines:,
        old: path <> ":" <> place,
        new: path <> ":" <> get_kind(place) <> " <new name>",
      )
  }
}

fn format_gone(
  what: String,
  lines lines: Int,
  old old: String,
  new new: String,
) -> String {
  what
  <> " is gone, and the baseline has "
  <> format_count(lines, singular: "line", plural: "lines")
  <> " for it. If it has a new name, carry its lines with the arguments: baseline rename \""
  <> old
  <> "\" \""
  <> new
  <> "\""
}

/// The kind of a definition, such as `fn` for `fn load_cart`.
fn get_kind(place: String) -> String {
  split(place, " ") |> first |> from_result |> unwrap(place)
}

fn get_problem_path(problem: Problem) -> String {
  problem.path
}
