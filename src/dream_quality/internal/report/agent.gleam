//// The `agent` reporter: a short form for a coding agent. Each group has
//// its rule, its severity and its why one time, then each problem with its
//// line of code. Then what did not run, and the exit code.

import dream_quality.{type Problem, get_suggestion}
import dream_quality/internal/report/fix_lines.{
  format_fix_count, format_problem_fixes,
}
import dream_quality/internal/report/lines.{
  type Group, format_count, format_documents, format_exceptions,
  format_gone_places, format_group_header, format_notes, format_old_problems,
  format_problem_message, format_recorded_problems, format_rule_changes,
  format_rules_not_run, format_settings, format_stale_lines, format_strict,
  format_times, format_types_note, get_groups, get_part_guidance,
  get_shown_guidance, get_shown_why, is_stopped_unchecked, join_lines,
}
import dream_quality/result.{
  type Diagnostic, type RunResult, get_diagnostics, get_exit_code, get_problems,
}
import gleam/int.{to_string}
import gleam/list.{append, flat_map, flatten, length, map}
import gleam/option.{type Option, None, Some}
import gleam/string.{join, trim}

/// The text of a run for a coding agent.
pub fn format_agent(run: RunResult) -> String {
  case is_stopped_unchecked(run) {
    True -> format_unchecked(run)
    False -> format_checked(run)
  }
}

/// A run that stopped before it checked a file: its diagnostics, and no
/// count.
fn format_unchecked(run: RunResult) -> String {
  [
    "The run stopped before it checked a file:",
    ..map(get_diagnostics(run), format_diagnostic)
  ]
  |> append([
    "Result: nothing checked, exit code "
    <> to_string(get_exit_code(run))
    <> ".",
  ])
  |> join("\n")
}

fn format_checked(run: RunResult) -> String {
  flatten([
    flat_map(get_groups(run), format_group(_, run)),
    format_stop(run),
    format_rule_changes(run),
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
    format_documents(run),
    format_fix_count(run),
    [format_result_line(run)],
  ])
  |> join("\n")
}

fn format_group(group: Group, run: RunResult) -> List(String) {
  let header =
    format_group_header(group)
    <> format_note(". Why: ", get_shown_why(run, group.rule))
    <> format_note(". How: ", get_shown_guidance(run, group.rule))
  [join_lines(header), ..flat_map(group.problems, format_problem(_, run))]
}

/// A problem about a whole file has no line, so it has no code. Each fix
/// of the problem comes after it.
fn format_problem(problem: Problem, run: RunResult) -> List(String) {
  flatten([
    format_shown(problem),
    format_better(problem),
    format_guidance(run, problem),
    format_problem_fixes(run, problem),
  ])
}

/// The line of the problem, and its code when it has a line.
fn format_shown(problem: Problem) -> List(String) {
  case problem.line {
    0 -> ["- " <> format_problem_message(problem)]
    _ -> ["- " <> format_problem_message(problem), format_code(problem)]
  }
}

fn format_better(problem: Problem) -> List(String) {
  case get_suggestion(problem) {
    Some(text) -> [join_lines("  better: " <> text)]
    None -> []
  }
}

fn format_guidance(run: RunResult, problem: Problem) -> List(String) {
  case get_part_guidance(run, problem) {
    Some(text) -> [join_lines("  how: " <> text)]
    None -> []
  }
}

/// A note of the header of a group, when there is one.
fn format_note(label: String, note: Option(String)) -> String {
  case note {
    Some(text) -> label <> text
    None -> ""
  }
}

fn format_code(problem: Problem) -> String {
  join_lines("  code: " <> trim(problem.code))
}

/// For a run with a diagnostic: that it stopped, and each diagnostic.
fn format_stop(run: RunResult) -> List(String) {
  case get_diagnostics(run) {
    [] -> []
    diagnostics -> [
      "The run stopped, so it is not complete:",
      ..map(diagnostics, format_diagnostic)
    ]
  }
}

fn format_diagnostic(diagnostic: Diagnostic) -> String {
  "- " <> lines.format_diagnostic(diagnostic)
}

fn format_result_line(run: RunResult) -> String {
  let part = case get_diagnostics(run) {
    [] -> ""
    _ -> " in the part that it checked"
  }
  "Result: "
  <> format_count(length(get_problems(run)), "problem", "problems")
  <> part
  <> ", exit code "
  <> to_string(get_exit_code(run))
  <> "."
}
