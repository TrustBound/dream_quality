//// The lines about fixes: how many problems have one and which command
//// makes it, for each reporter, and each fix of a problem, for the
//// `agent` reporter. Only the fixes of the problems that the run shows
//// count.

import dream_quality.{
  type Edit, type Problem, type ProblemFix, Safe, Suggestion, Unsafe,
}
import dream_quality/internal/report/lines.{format_count}
import dream_quality/result.{type RunResult, get_fixes, get_problems}
import gleam/int.{to_string}
import gleam/list.{contains, filter, length, map, unique}
import gleam/string.{inspect, join}

/// One line with the number of problems that have a safe fix, an unsafe
/// fix and suggestions, each with what to run. A run with no fix has none.
pub fn format_fix_count(run: RunResult) -> List(String) {
  let fixes = get_shown_fixes(run)
  let parts =
    [
      #(count_problems(fixes, is_safe), "a safe fix: run fix"),
      #(count_problems(fixes, is_unsafe), "an unsafe fix: run fix --unsafe"),
      #(count_problems(fixes, is_suggestion), "suggestions: fix lists them"),
    ]
    |> filter(has_count)
    |> map(format_part)
  case parts {
    [] -> []
    _ -> ["Fixes: " <> join(parts, "; ") <> "."]
  }
}

/// Each fix of the problem: its title, its safety and its edits.
pub fn format_problem_fixes(run: RunResult, problem: Problem) -> List(String) {
  get_fixes(run)
  |> filter(has_problem(_, problem))
  |> map(format_fix)
}

fn get_shown_fixes(run: RunResult) -> List(ProblemFix) {
  let problems = get_problems(run)
  filter(get_fixes(run), is_shown(_, problems))
}

fn is_shown(fixed: ProblemFix, problems: List(Problem)) -> Bool {
  contains(problems, fixed.problem)
}

fn has_problem(fixed: ProblemFix, problem: Problem) -> Bool {
  fixed.problem == problem
}

fn count_problems(
  fixes: List(ProblemFix),
  kind: fn(ProblemFix) -> Bool,
) -> Int {
  filter(fixes, kind) |> map(get_problem) |> unique |> length
}

fn get_problem(fixed: ProblemFix) -> Problem {
  fixed.problem
}

fn is_safe(fixed: ProblemFix) -> Bool {
  fixed.fix.safety == Safe
}

fn is_unsafe(fixed: ProblemFix) -> Bool {
  !is_safe(fixed) && !is_suggestion(fixed)
}

fn is_suggestion(fixed: ProblemFix) -> Bool {
  fixed.fix.safety == Suggestion
}

fn has_count(part: #(Int, String)) -> Bool {
  part.0 > 0
}

fn format_part(part: #(Int, String)) -> String {
  format_count(part.0, "problem", "problems") <> " with " <> part.1
}

fn format_fix(fixed: ProblemFix) -> String {
  "  fix: "
  <> fixed.fix.title
  <> " ("
  <> format_safety(fixed)
  <> "), edits: "
  <> join(map(fixed.fix.edits, format_edit), "; ")
}

fn format_safety(fixed: ProblemFix) -> String {
  case fixed.fix.safety {
    Safe -> "safe, fix makes it"
    Unsafe(because:) -> "unsafe, " <> because <> ", fix --unsafe makes it"
    Suggestion -> "suggestion, fix lists its --choose place"
  }
}

/// The path, the bytes from the start of the file, and the new text as a
/// Gleam string, so a new line or a quote stays visible.
fn format_edit(edit: Edit) -> String {
  edit.path
  <> " bytes "
  <> to_string(edit.span.start)
  <> "-"
  <> to_string(edit.span.end)
  <> " "
  <> inspect(edit.text)
}
