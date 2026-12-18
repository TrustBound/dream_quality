import dream_quality.{type ProblemFix, Edit, Fix, Problem, ProblemFix, Safe}
import dream_quality/result.{
  type RunResult, create_run_result, get_fixes, set_fixes,
}
import dream_quality/severity.{Error}
import glance.{Span}
import gleam/list.{map}
import gleam/option.{None}

/// A run with one problem and a safe fix of it, as a test of a reporter
/// makes it.
pub fn create_fixed_run() -> RunResult {
  let problem =
    Problem(
      suggestion: None,
      part: None,
      rule: "Shop.NoFloatTotal",
      severity: Error,
      path: "src/cart.gleam",
      span: Span(start: 31, end: 36),
      line: 2,
      column: 10,
      message: "this total is a Float",
      code: "  total: Float,",
    )
  let fix =
    Fix(title: "Count cents", safety: Safe, edits: [
      Edit(path: "src/cart.gleam", span: Span(start: 31, end: 36), text: "Int"),
    ])
  create_run_result(rules: [], problems: [problem], diagnostics: [])
  |> set_fixes([ProblemFix(problem:, fix:)])
}

/// The title of each fix of the run.
pub fn get_fix_titles(run: RunResult) -> List(String) {
  map(get_fixes(run), get_title)
}

fn get_title(fixed: ProblemFix) -> String {
  fixed.fix.title
}
