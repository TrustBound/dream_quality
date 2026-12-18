//// The standards and the reporters of the team in the tests of the
//// reporters.

import dream_quality.{type Exception, type Rule, set_name, set_severity, set_why}
import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{
  type RunResult, get_exceptions, get_exit_code, get_problems,
  is_exceptions_listed,
}
import dream_quality/severity.{Off}
import dream_quality/standards.{type Standards, add_rule, create_standards}
import fixtures/rules.{line_rule, message_rule, span_rule}
import gleam/bool
import gleam/int
import gleam/list.{drop, length, map}
import gleam/string.{join, split}

/// Two rules that report, one with a why and one without, and a rule that
/// is off.
pub fn groups_standards() -> Standards {
  create_standards()
  |> add_rule(message_rule("first") |> set_why("Short whys help a reader."))
  |> add_rule(line_rule(2))
  |> add_rule(span_rule(start: 0, end: 0) |> set_severity(Off))
}

/// A reporter of the team that prints the number of problems.
pub fn count_reporter() -> Reporter {
  create_reporter(name: "count", format: format_count)
}

/// The number of problems of the run.
pub fn format_count(run: RunResult) -> String {
  run |> get_problems |> length |> int.to_string
}

/// A reporter of the team that prints the exit code of the run.
pub fn exit_reporter() -> Reporter {
  create_reporter(name: "exit", format: format_exit)
}

/// The exit code of the run.
pub fn format_exit(run: RunResult) -> String {
  run |> get_exit_code |> int.to_string
}

/// The rule `Test.Line` on line 3, for the modules with exceptions.
pub fn exceptions_standards() -> Standards {
  create_standards()
  |> add_rule(line_rule(3))
}

/// A rule that reports line 5, under a second name.
pub fn line_five_rule() -> Rule {
  line_rule(5) |> set_name("Test.Every")
}

/// A reporter of the team that prints each exception with the end of its
/// path, its line, its rule and its reason.
pub fn format_reasons(run: RunResult) -> String {
  run
  |> get_exceptions
  |> map(format_reason)
  |> join("|")
}

/// The end of the path, the line, the rule and the reason of an exception.
pub fn format_reason(exception: Exception) -> String {
  let path =
    exception.problem.path
    |> split("/")
    |> drop(2)
    |> join("/")
  path
  <> ":"
  <> int.to_string(exception.problem.line)
  <> " "
  <> exception.problem.rule
  <> " "
  <> exception.reason
}

/// Whether the run lists its exceptions.
pub fn format_listed(run: RunResult) -> String {
  run |> is_exceptions_listed |> bool.to_string
}

/// A reporter of the team that prints each exception with the end of its
/// path, its line, its rule and its reason. `--reporter=reasons` chooses it.
pub fn reasons_reporter() -> Reporter {
  create_reporter(name: "reasons", format: format_reasons)
}

/// A reporter of the team that prints whether the run lists its
/// exceptions. `--reporter=listed` chooses it.
pub fn listed_reporter() -> Reporter {
  create_reporter(name: "listed", format: format_listed)
}
