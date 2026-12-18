import dream_quality.{Problem}
import dream_quality/reporter.{format_result, get_name}
import dream_quality/result.{create_run_result, set_quiet}
import dream_quality/severity.{Error}
import glance.{Span}
import gleam/option.{None}
import snippets/doc/count_reporter.{count_reporter}

/// Gives a reporter a result made by hand, as a test of the reporter does,
/// and returns the name of the reporter and its text.
pub fn try_count_reporter() -> #(String, String) {
  let problem =
    Problem(
      suggestion: None,
      part: None,
      rule: "Lint.NoNestedCase",
      severity: Error,
      path: "src/grade.gleam",
      span: Span(start: 60, end: 110),
      line: 3,
      column: 10,
      message: "case nested inside case, factor it into a helper",
      code: "    case score {",
    )
  let run =
    create_run_result(rules: [], problems: [problem], diagnostics: [])
    |> set_quiet(True)
  let reporter = count_reporter()
  #(get_name(reporter), format_result(reporter, run))
}
