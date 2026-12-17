//// The `terminal` reporter: the problems in groups by rule, with the why
//// of each rule one time at the top of its group, then what did not run,
//// and a last line with the count.

import dream_quality/internal/report/lines.{type Group}
import dream_quality/result.{type RunResult}
import gleam/list
import gleam/option
import gleam/string

/// The text of a run for a person at a terminal. It holds no color codes,
/// so a pipe or a file gets the same text.
pub fn format_terminal(run: RunResult) -> String {
  case lines.is_stopped_unchecked(run) {
    True ->
      result.get_diagnostics(run)
      |> list.map(lines.format_diagnostic)
      |> string.join("\n")
    False -> format_checked(run)
  }
}

fn format_checked(run: RunResult) -> String {
  [
    list.map(result.get_diagnostics(run), lines.format_diagnostic),
    ..list.map(lines.get_groups(run), format_group(_, run))
  ]
  |> list.append([format_footer(run)])
  |> list.filter(is_filled)
  |> list.map(string.join(_, "\n"))
  |> string.join("\n\n")
}

fn is_filled(section: List(String)) -> Bool {
  section != []
}

fn format_group(group: Group, run: RunResult) -> List(String) {
  let why =
    option.values([option.map(lines.get_shown_why(run, group.rule), format_why)])
  list.flatten([
    [lines.format_group_header(group)],
    why,
    list.map(group.problems, lines.format_problem),
  ])
}

fn format_why(why: String) -> String {
  "  " <> lines.join_lines(why)
}

/// The rules that are off, the exceptions, the rules that did not run, the
/// times, and the last line.
fn format_footer(run: RunResult) -> List(String) {
  list.flatten([
    lines.format_rule_changes(run),
    format_off_rules(run),
    lines.format_exceptions(run),
    lines.format_rules_not_run(run),
    lines.format_times(run),
    [format_summary(run)],
  ])
}

fn format_off_rules(run: RunResult) -> List(String) {
  case result.get_off_rules(run) {
    [] -> []
    names -> [lines.join_lines("Off: " <> string.join(names, ", "))]
  }
}

/// The count of problems, and for a run with a diagnostic, that it stopped
/// and is not complete, and that the count is for the part that it checked.
fn format_summary(run: RunResult) -> String {
  case result.get_diagnostics(run) {
    [] -> format_problem_count(run)
    diagnostics ->
      "The run stopped with "
      <> lines.format_count(
        list.length(diagnostics),
        "diagnostic",
        "diagnostics",
      )
      <> ", so it is not complete. In the part that it checked: "
      <> format_part_count(run)
  }
}

fn format_part_count(run: RunResult) -> String {
  case list.length(result.get_problems(run)) {
    0 -> "no problems."
    count -> lines.format_count(count, "problem", "problems") <> "."
  }
}

fn format_problem_count(run: RunResult) -> String {
  case list.length(result.get_problems(run)) {
    0 -> "No problems."
    count -> lines.format_count(count, "problem", "problems") <> "."
  }
}
