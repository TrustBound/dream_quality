//// The `terminal` reporter: the problems in groups by rule, with the why
//// of each rule one time at the top of its group, then what did not run,
//// and a last line with the count.

import dream_quality.{type Problem, get_suggestion}
import dream_quality/internal/report/fix_lines.{format_fix_count}
import dream_quality/internal/report/lines.{
  type Group, format_count, format_diagnostic, format_documents,
  format_exceptions, format_gone_places, format_group_header, format_notes,
  format_old_problems, format_problem, format_recorded_problems,
  format_rule_changes, format_rules_not_run, format_settings, format_stale_lines,
  format_strict, format_times, format_types_note, get_groups, get_part_guidance,
  get_shown_guidance, get_shown_why, is_stopped_unchecked, join_lines,
}
import dream_quality/internal/report/numbers.{format_numbers_block}
import dream_quality/result.{
  type DocumentState, type RunResult, DocumentUnread, get_diagnostics,
  get_document_states, get_exit_code, get_off_rules, get_problems, is_numbered,
  is_settings_listed,
}
import gleam/int.{sum}
import gleam/list.{append, filter, flat_map, flatten, length, map}
import gleam/option.{values}
import gleam/string.{join}

/// The text of a run for a person at a terminal. It holds no color codes,
/// so a pipe or a file gets the same text.
pub fn format_terminal(run: RunResult) -> String {
  case is_stopped_unchecked(run) {
    True ->
      get_diagnostics(run)
      |> list.map(format_diagnostic)
      |> join("\n")
    False -> format_checked(run)
  }
}

fn format_checked(run: RunResult) -> String {
  [
    list.map(get_diagnostics(run), format_diagnostic),
    ..list.map(get_groups(run), format_group(_, run))
  ]
  |> append([format_footer(run)])
  |> filter(is_filled)
  |> list.map(join(_, "\n"))
  |> join("\n\n")
}

fn is_filled(section: List(String)) -> Bool {
  section != []
}

fn format_group(group: Group, run: RunResult) -> List(String) {
  let why =
    values([
      option.map(get_shown_why(run, group.rule), format_why),
      option.map(get_shown_guidance(run, group.rule), format_guidance),
    ])
  flatten([
    [format_group_header(group)],
    why,
    flat_map(group.problems, format_guided_problem(_, run)),
  ])
}

/// A problem, and below it the guidance of the team for its part.
fn format_guided_problem(problem: Problem, run: RunResult) -> List(String) {
  [
    format_problem(problem),
    ..values([
      option.map(get_suggestion(problem), format_better),
      option.map(get_part_guidance(run, problem), format_guidance),
    ])
  ]
}

/// The better text of a problem of messages, such as a title with each
/// repair that is certain, for the person to copy.
fn format_better(better: String) -> String {
  "  Better: " <> join_lines(better)
}

fn format_guidance(guidance: String) -> String {
  "  How: " <> join_lines(guidance)
}

fn format_why(why: String) -> String {
  "  " <> join_lines(why)
}

/// The rules that are off, the exceptions, the rules that did not run, the
/// times, and the last line.
fn format_footer(run: RunResult) -> List(String) {
  flatten([
    format_rule_changes(run),
    format_off_rules(run),
    format_settings(run),
    format_exceptions(run),
    format_recorded_problems(run),
    format_strict(run),
    format_old_problems(run),
    format_types_note(run),
    format_stale_lines(run),
    format_gone_places(run),
    format_rules_not_run(run),
    format_notes(run),
    format_times(run),
    format_numbers(run),
    format_fix_count(run),
    [join([format_summary(run), ..format_documents(run)], " ")],
  ])
}

/// The line of the rules that are off. With `--config`, the settings block
/// names them, so the line is not there two times.
fn format_off_rules(run: RunResult) -> List(String) {
  case get_off_rules(run), is_settings_listed(run) {
    [], _ | _, True -> []
    names, False -> [join_lines("Off: " <> join(names, ", "))]
  }
}

/// The count of problems, and for a run with a diagnostic, that it stopped
/// and is not complete, and that the count is for the part that it checked.
fn format_summary(run: RunResult) -> String {
  case get_diagnostics(run) {
    [] -> format_problem_count(run)
    diagnostics ->
      "The run stopped with "
      <> format_count(length(diagnostics), "diagnostic", "diagnostics")
      <> ", so it is not complete. In the part that it checked: "
      <> format_part_count(run)
  }
}

/// A run that could not read the baseline shows none of its problems, so
/// it gives the number that it did not compare.
fn format_part_count(run: RunResult) -> String {
  case length(get_problems(run)), get_unread_count(run) {
    0, 0 -> "no problems."
    count, 0 -> format_count(count, "problem", "problems") <> "."
    _, unread ->
      format_count(unread, "problem", "problems")
      <> ", which it did not compare with the baseline."
  }
}

/// The problems that the run did not compare, because it could not read
/// the baseline.
fn get_unread_count(run: RunResult) -> Int {
  get_document_states(run)
  |> map(get_unread_problems)
  |> sum
}

fn get_unread_problems(state: DocumentState) -> Int {
  case state {
    DocumentUnread(path: _, problems:) -> problems
    _ -> 0
  }
}

/// A check fails with no problem for lines of the baseline that the
/// branch made old, or for a file of the standards in a strict check.
fn format_problem_count(run: RunResult) -> String {
  case length(get_problems(run)), get_exit_code(run) {
    0, 1 -> "No problems, but the check fails."
    0, _ -> "No problems."
    count, _ -> format_count(count, "problem", "problems") <> "."
  }
}

/// The block of the numbers of each rule, with `--numbers`.
fn format_numbers(run: RunResult) -> List(String) {
  case is_numbered(run) {
    True -> format_numbers_block(run)
    False -> []
  }
}
