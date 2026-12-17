//// A reporter turns the result of a run into the text that the command
//// prints. The tool has two: `terminal`, the default, and `agent`, a short
//// form for a coding agent. A team adds its own with
//// `standards.add_reporter`, and `--reporter=<name>` chooses one.
////
//// ### Write a reporter of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/count_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
////
//// ```gleam
//// import dream_quality/reporter.{type Reporter, create_reporter}
//// import dream_quality/result.{type RunResult, get_problems}
//// import gleam/int.{to_string}
//// import gleam/list.{length}
////
//// /// A reporter that prints only the number of problems, for a script that
//// /// counts them. `--reporter=count` chooses it.
//// pub fn count_reporter() -> Reporter {
////   create_reporter(name: "count", format: format_count)
//// }
////
//// fn format_count(run: RunResult) -> String {
////   run
////   |> get_problems
////   |> length
////   |> to_string
//// }
//// ```

import dream_quality/result.{type RunResult}

/// A name, and a function from the result of a run to text.
pub opaque type Reporter {
  Reporter(name: String, format: fn(RunResult) -> String)
}

/// Makes a reporter from its name and its function.
///
/// Returns the reporter. `--reporter=<name>` chooses it. The name can hold
/// only letters, digits, `_` and `-`, and must not be `terminal` or
/// `agent`, which the tool has. A run with a reporter of a wrong or second
/// name stops with exit code 2.
///
/// ### Write a reporter of your own <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/count_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{type Reporter, create_reporter}
/// import dream_quality/result.{type RunResult, get_problems}
/// import gleam/int.{to_string}
/// import gleam/list.{length}
///
/// /// A reporter that prints only the number of problems, for a script that
/// /// counts them. `--reporter=count` chooses it.
/// pub fn count_reporter() -> Reporter {
///   create_reporter(name: "count", format: format_count)
/// }
///
/// fn format_count(run: RunResult) -> String {
///   run
///   |> get_problems
///   |> length
///   |> to_string
/// }
/// ```
pub fn create_reporter(
  name name: String,
  format format: fn(RunResult) -> String,
) -> Reporter {
  Reporter(name: name, format: format)
}

/// Gets the name of a reporter.
///
/// Returns the name that `create_reporter` gave it.
///
/// ### Try a reporter on a result <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/try_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Problem}
/// import dream_quality/reporter.{format_result, get_name}
/// import dream_quality/result.{create_run_result, set_quiet}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       rule: "Lint.NoNestedCase",
///       severity: Error,
///       path: "src/grade.gleam",
///       span: Span(start: 60, end: 110),
///       line: 3,
///       column: 10,
///       message: "case nested inside case, factor it into a helper",
///       code: "    case score {",
///     )
///   let run =
///     create_run_result(rules: [], problems: [problem], diagnostics: [])
///     |> set_quiet(True)
///   let reporter = count_reporter()
///   #(get_name(reporter), format_result(reporter, run))
/// }
/// ```
pub fn get_name(reporter: Reporter) -> String {
  reporter.name
}

/// Formats the result of a run with a reporter.
///
/// Returns the text that the command prints for this result.
///
/// ### Try a reporter on a result <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/try_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{Problem}
/// import dream_quality/reporter.{format_result, get_name}
/// import dream_quality/result.{create_run_result, set_quiet}
/// import dream_quality/severity.{Error}
/// import glance.{Span}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       rule: "Lint.NoNestedCase",
///       severity: Error,
///       path: "src/grade.gleam",
///       span: Span(start: 60, end: 110),
///       line: 3,
///       column: 10,
///       message: "case nested inside case, factor it into a helper",
///       code: "    case score {",
///     )
///   let run =
///     create_run_result(rules: [], problems: [problem], diagnostics: [])
///     |> set_quiet(True)
///   let reporter = count_reporter()
///   #(get_name(reporter), format_result(reporter, run))
/// }
/// ```
pub fn format_result(reporter: Reporter, run: RunResult) -> String {
  reporter.format(run)
}
