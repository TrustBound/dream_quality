//// The `agent` reporter: a short form for a coding agent. Each group has
//// its rule, its severity and its why one time, then each problem with its
//// line of code. Then what did not run, and the exit code.

import dream_quality.{type Problem}
import dream_quality/internal/report/lines.{type Group}
import dream_quality/result.{type RunResult}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string

/// The text of a run for a coding agent.
pub fn format_agent(run: RunResult) -> String {
  case lines.is_stopped_unchecked(run) {
    True -> format_unchecked(run)
    False -> format_checked(run)
  }
}

/// A run that stopped before it checked a file: its diagnostics, and no
/// count.
fn format_unchecked(run: RunResult) -> String {
  [
    "The run stopped before it checked a file:",
    ..list.map(result.get_diagnostics(run), format_diagnostic)
  ]
  |> list.append([
    "Result: nothing checked, exit code "
    <> int.to_string(result.get_exit_code(run))
    <> ".",
  ])
  |> string.join("\n")
}

fn format_checked(run: RunResult) -> String {
  list.flatten([
    list.flat_map(lines.get_groups(run), format_group(_, run)),
    format_stop(run),
    lines.format_rule_changes(run),
    lines.format_exceptions(run),
    lines.format_rules_not_run(run),
    lines.format_times(run),
    [format_result_line(run)],
  ])
  |> string.join("\n")
}

fn format_group(group: Group, run: RunResult) -> List(String) {
  let header = case lines.get_shown_why(run, group.rule) {
    Some(why) -> lines.format_group_header(group) <> ". Why: " <> why
    None -> lines.format_group_header(group)
  }
  [lines.join_lines(header), ..list.flat_map(group.problems, format_problem)]
}

fn format_problem(problem: Problem) -> List(String) {
  ["- " <> lines.format_problem_message(problem), format_code(problem)]
}

fn format_code(problem: Problem) -> String {
  lines.join_lines("  code: " <> string.trim(problem.code))
}

/// For a run with a diagnostic: that it stopped, and each diagnostic.
fn format_stop(run: RunResult) -> List(String) {
  case result.get_diagnostics(run) {
    [] -> []
    diagnostics -> [
      "The run stopped, so it is not complete:",
      ..list.map(diagnostics, format_diagnostic)
    ]
  }
}

fn format_diagnostic(diagnostic: result.Diagnostic) -> String {
  "- " <> lines.format_diagnostic(diagnostic)
}

fn format_result_line(run: RunResult) -> String {
  let part = case result.get_diagnostics(run) {
    [] -> ""
    _ -> " in the part that it checked"
  }
  "Result: "
  <> lines.format_count(
    list.length(result.get_problems(run)),
    "problem",
    "problems",
  )
  <> part
  <> ", exit code "
  <> int.to_string(result.get_exit_code(run))
  <> "."
}
