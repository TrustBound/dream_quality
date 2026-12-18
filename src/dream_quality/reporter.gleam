//// A reporter turns the result of a run into the text that the command
//// prints. The tool has three: `terminal`, the default, `agent`, a short
//// form for a coding agent, and `sarif`, a SARIF log. A team adds its own
//// with `standards.add_reporter`, and `--reporter=<name>` chooses one. A
//// program gives a reporter and the result of `run_standards` to
//// `format_result`.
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

import dream_quality/internal/report/agent.{format_agent}
import dream_quality/internal/report/github.{format_github}
import dream_quality/internal/report/sarif.{format_sarif}
import dream_quality/internal/report/terminal.{format_terminal}
import dream_quality/result.{type RunResult}

/// A name, and a function from the result of a run to text.
pub opaque type Reporter {
  Reporter(name: String, format: fn(RunResult) -> String)
}

/// Makes a reporter from its name and its function.
///
/// Returns the reporter. `--reporter=<name>` chooses it. The name can hold
/// only letters, digits, `_` and `-`, and must not be `terminal`, `agent`
/// or `sarif`, which the tool has. A run with a reporter of a wrong or second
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
/// import gleam/option.{None}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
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
/// import gleam/option.{None}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// Gives a reporter a result made by hand, as a test of the reporter does,
/// /// and returns the name of the reporter and its text.
/// pub fn try_count_reporter() -> #(String, String) {
///   let problem =
///     Problem(
///       suggestion: None,
///       part: None,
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

/// The reporter `terminal`, which the command uses when no `--reporter=` is
/// given: the problems in groups by rule, then a count.
///
/// Returns the reporter. Give it to `format_result` with the result of
/// `run_standards` to get the text that the command prints.
///
/// ### Print the report and go on <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/print_report.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_standards}
/// import dream_quality/reporter.{create_terminal_reporter, format_result}
/// import dream_quality/result.{get_exit_code}
/// import dream_quality/standards.{type Standards}
/// import gleam/io.{println}
///
/// /// Runs the standards, prints the report that the command prints, and gives
/// /// the exit code of the run, so that the program can go on with other work.
/// pub fn print_report(standards: Standards) -> Int {
///   let run = run_standards(standards)
///   println(format_result(create_terminal_reporter(), run))
///   get_exit_code(run)
/// }
/// ```
pub fn create_terminal_reporter() -> Reporter {
  create_reporter(name: "terminal", format: format_terminal)
}

/// The reporter `agent`: a short report for a coding agent, with the line
/// of code of each problem.
///
/// Returns the reporter. `--reporter=agent` chooses it in the command.
///
/// ### Give the report to an agent <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/agent_report.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_standards}
/// import dream_quality/reporter.{create_agent_reporter, format_result}
/// import dream_quality/standards.{type Standards}
///
/// /// The short report of the run for a coding agent, to give it in a prompt.
/// pub fn format_agent_report(standards: Standards) -> String {
///   standards
///   |> run_standards
///   |> format_result(create_agent_reporter(), _)
/// }
/// ```
pub fn create_agent_reporter() -> Reporter {
  create_reporter(name: "agent", format: format_agent)
}

/// The reporter `sarif`: a SARIF 2.1.0 log, for code scanning and editors.
///
/// Returns the reporter. `--reporter=sarif` chooses it in the command.
///
/// ### Write the SARIF log to a file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/sarif_log.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_standards}
/// import dream_quality/reporter.{create_sarif_reporter, format_result}
/// import dream_quality/standards.{type Standards}
/// import simplifile.{type FileError, write}
///
/// /// Writes the SARIF log of the run to `path`, for the code scanning of CI,
/// /// and goes on with the program.
/// pub fn save_sarif_log(
///   standards: Standards,
///   to path: String,
/// ) -> Result(Nil, FileError) {
///   standards
///   |> run_standards
///   |> format_result(create_sarif_reporter(), _)
///   |> write(to: path)
/// }
/// ```
pub fn create_sarif_reporter() -> Reporter {
  create_reporter(name: "sarif", format: format_sarif)
}

/// The reporter `github`: the requests of a check run on a pull request,
/// as one JSON array of the Checks API. Each request has at most 50
/// annotations, and only the last completes the check. A workflow adds
/// `head_sha` and sends them; the tool holds no token.
///
/// Returns the reporter. `--reporter=github` chooses it in the command.
///
/// ### Give the requests of a check run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/check_requests.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{create_github_reporter, format_result}
/// import dream_quality/result.{type RunResult}
///
/// /// The requests of the check run, as JSON text, for a workflow that sends
/// /// them with `gh api`.
/// pub fn get_check_requests(run: RunResult) -> String {
///   format_result(create_github_reporter(), run)
/// }
/// ```
pub fn create_github_reporter() -> Reporter {
  create_reporter(name: "github", format: format_github)
}
