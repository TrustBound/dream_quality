//// The exceptions of the standards for whole files, from `add_exception`.
//// They cover the problems of their rule in their file after the rules
//// ran, as a `nolint-file:` comment does in a file that can hold one.

import dream_quality.{
  type Exception, type FileOutcome, type LintReport, type PackageFile,
  type Problem, type ProblemFix, type Rule, CheckedFile, CheckedText, Exception,
  FileOutcome, LintReport, ListedFile, Problem, UncheckedFile, get_name,
  get_severity,
}
import dream_quality/internal/exceptions/exception_rules.{unused}
import dream_quality/severity.{type Severity, Off}
import dream_quality/standards.{type FileException}
import glance.{Span}
import gleam/list.{
  any, append, contains, filter, filter_map, find, map, partition, unique,
}
import gleam/option.{None}
import gleam/result.{try}
import gleam/string.{split_once}

/// The outcome of each file with the exceptions of the standards applied.
/// A covered problem becomes an exception with the reason, and loses its
/// fix. An exception whose rule ran on the file and found nothing is a
/// problem of `Exceptions.Unused`, when that rule runs on the file.
pub fn apply_file_exceptions(
  outcomes: List(FileOutcome),
  files files: List(PackageFile),
  exceptions exceptions: List(FileException),
  rules rules: List(Rule),
) -> List(FileOutcome) {
  case exceptions {
    [] -> outcomes
    _ -> map(outcomes, apply_to_outcome(_, files:, exceptions:, rules:))
  }
}

/// An outcome for each path of an exception of the standards that is not
/// a file of the package, with a problem of `Exceptions.Unused` for each
/// exception of that path whose rule is on. The read path of each outcome
/// is the path of the exception, from the root.
pub fn get_gone_outcomes(
  exceptions: List(FileException),
  known known: List(String),
  rules rules: List(Rule),
) -> List(FileOutcome) {
  exceptions
  |> filter(is_gone(_, known:, rules:))
  |> map(get_exception_path)
  |> unique
  |> filter_map(create_gone_outcome(_, exceptions:, rules:))
}

fn is_gone(
  exception: FileException,
  known known: List(String),
  rules rules: List(Rule),
) -> Bool {
  !contains(known, exception.path) && any(rules, is_running(_, exception.rule))
}

fn get_exception_path(exception: FileException) -> String {
  exception.path
}

fn create_gone_outcome(
  path: String,
  exceptions exceptions: List(FileException),
  rules rules: List(Rule),
) -> Result(FileOutcome, Nil) {
  use rule <- result.map(find(rules, is_running(_, unused)))
  let problems =
    exceptions
    |> filter(has_path(_, path))
    |> map(create_gone_problem(_, severity: get_severity(rule)))
  FileOutcome(
    read_path: path,
    report: Ok(LintReport(source: "", problems:, exceptions: [], fixes: [])),
  )
}

/// A problem of `Exceptions.Unused` for the whole file, which has no
/// line because the file does not exist.
fn create_gone_problem(
  exception: FileException,
  severity severity: Severity,
) -> Problem {
  Problem(
    suggestion: None,
    part: None,
    path: exception.path,
    rule: unused,
    severity:,
    span: Span(start: 0, end: 0),
    line: 0,
    column: 0,
    message: "the exception of the standards for "
      <> exception.rule
      <> " names a file that the package does not have: correct the path, or remove its add_exception",
    code: "",
  )
}

fn apply_to_outcome(
  outcome: FileOutcome,
  files files: List(PackageFile),
  exceptions exceptions: List(FileException),
  rules rules: List(Rule),
) -> FileOutcome {
  case outcome.report, find(files, has_read_path(_, outcome.read_path)) {
    Ok(report), Ok(file) ->
      FileOutcome(
        ..outcome,
        report: Ok(apply_to_report(report, file:, exceptions:, rules:)),
      )
    _, _ -> outcome
  }
}

fn has_read_path(file: PackageFile, path: String) -> Bool {
  file.read_path == path
}

fn apply_to_report(
  report: LintReport,
  file file: PackageFile,
  exceptions exceptions: List(FileException),
  rules rules: List(Rule),
) -> LintReport {
  let mine = filter(exceptions, has_path(_, file.report_path))
  let #(covered, kept) = partition(report.problems, is_covered(_, mine))
  let unused =
    filter(mine, is_unused(_, file:, problems: report.problems, rules:))
  LintReport(
    ..report,
    problems: append(
      kept,
      filter_map(unused, create_unused_problem(_, report:, file:, rules:)),
    ),
    exceptions: append(
      report.exceptions,
      filter_map(covered, create_exception(_, mine)),
    ),
    fixes: filter(report.fixes, has_kept_problem(_, kept)),
  )
}

fn has_path(exception: FileException, path: String) -> Bool {
  exception.path == path
}

fn is_covered(problem: Problem, exceptions: List(FileException)) -> Bool {
  any(exceptions, is_match(_, problem))
}

fn is_match(exception: FileException, problem: Problem) -> Bool {
  exception.rule == problem.rule
}

fn has_kept_problem(fix: ProblemFix, kept: List(Problem)) -> Bool {
  contains(kept, fix.problem)
}

fn create_exception(
  problem: Problem,
  exceptions: List(FileException),
) -> Result(Exception, Nil) {
  use exception <- result.map(find(exceptions, is_match(_, problem)))
  Exception(problem:, reason: exception.reason)
}

/// The rule of the exception ran on the file, and none of the problems of
/// the file is its own.
fn is_unused(
  exception: FileException,
  file file: PackageFile,
  problems problems: List(Problem),
  rules rules: List(Rule),
) -> Bool {
  case get_running_rule(exception.rule, file:, rules:) {
    Ok(_rule) -> !any(problems, has_rule(_, exception.rule))
    Error(Nil) -> False
  }
}

fn has_rule(problem: Problem, name: String) -> Bool {
  problem.rule == name
}

/// The rule of this name, when it is on and reports in the file.
fn get_running_rule(
  name: String,
  file file: PackageFile,
  rules rules: List(Rule),
) -> Result(Rule, Nil) {
  use skipped <- try(get_skipped_rules(file))
  use rule <- try(find(rules, is_running(_, name)))
  case contains(skipped, rule) {
    True -> Error(Nil)
    False -> Ok(rule)
  }
}

/// The rules that do not report in a checked file. A file that is not
/// checked reports nothing.
fn get_skipped_rules(file: PackageFile) -> Result(List(Rule), Nil) {
  case file {
    CheckedFile(skipped_rules:, ..) -> Ok(skipped_rules)
    CheckedText(skipped_rules:, ..) -> Ok(skipped_rules)
    UncheckedFile(..) | ListedFile(..) -> Error(Nil)
  }
}

fn is_running(rule: Rule, name: String) -> Bool {
  get_name(rule) == name && get_severity(rule) != Off
}

/// A problem of `Exceptions.Unused` at the start of the file.
fn create_unused_problem(
  exception: FileException,
  report report: LintReport,
  file file: PackageFile,
  rules rules: List(Rule),
) -> Result(Problem, Nil) {
  use rule <- result.map(get_running_rule(unused, file:, rules:))
  Problem(
    suggestion: None,
    part: None,
    path: file.report_path,
    rule: unused,
    severity: get_severity(rule),
    span: Span(start: 0, end: 0),
    line: 1,
    column: 1,
    message: "the exception of the standards for "
      <> exception.rule
      <> " covers no problem in this file: remove its add_exception",
    code: get_first_line(report.source),
  )
}

fn get_first_line(source: String) -> String {
  case split_once(source, "\n") {
    Ok(#(line, _rest)) -> line
    Error(Nil) -> source
  }
}
