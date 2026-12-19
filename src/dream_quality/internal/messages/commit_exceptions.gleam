//// Exceptions for earlier commits. A pushed commit cannot change its
//// message without a force push, so a later commit of the branch can hold
//// `Nolint: Rule 1a2b3c4 -- reason`, with the short or the full name of
//// the commit. It covers that rule in that commit. The run checks the
//// line as it checks each exception: a rule that the run does not have, no
//// reason, a name that is not one commit of the run, and a line that
//// covers no problem are problems of the exception rules.

import dream_quality.{
  type Problem, type Rule, type SourceMessage, Problem, get_name, get_severity,
}
import dream_quality/internal/exceptions/exception_rules.{
  no_reason, unknown_rule, unused,
}
import dream_quality/internal/syntax/byte.{get_utf8_byte_count}
import dream_quality/severity.{Off}
import glance.{Span}
import gleam/int.{clamp}
import gleam/list.{
  all, any, append, contains, filter, filter_map, find, flat_map, map, wrap,
}
import gleam/option.{None}
import gleam/result.{try, unwrap}
import gleam/string.{
  length, lowercase, slice, split, split_once, starts_with, to_graphemes, trim,
}

/// One `Nolint:` line that names a commit.
type CommitException {
  CommitException(
    /// The place of the message that holds the line.
    carrier: String,
    /// The line in that message, from 1.
    line: Int,
    /// The byte where the line starts.
    byte: Int,
    /// The text of the line.
    text: String,
    rule: String,
    /// The name of the commit, as the line writes it.
    name: String,
    reason: String,
  )
}

/// What the name of an exception finds among the commits of the run.
type Target {
  /// One commit, by its place, such as `commit 1a2b3c4`.
  OneCommit(place: String)
  /// No commit, or more than one: the text says which.
  NoOneCommit(message: String)
}

/// Applies the `Nolint:` lines that name a commit to the problems of the
/// rules of messages. `commits` are the full names of the commits that the
/// run read.
///
/// Returns the problems with those that the lines cover left out, and with
/// a problem for each wrong line.
pub fn apply_commit_exceptions(
  problems: List(Problem),
  messages messages: List(SourceMessage),
  commits commits: List(String),
  rules rules: List(Rule),
) -> List(Problem) {
  let exceptions = flat_map(messages, find_commit_exceptions)
  let names = map(rules, get_name)
  let covered = filter_map(exceptions, get_cover(_, commits:, names:))
  problems
  |> filter(is_not_hidden(_, exceptions))
  |> filter(is_not_covered(_, covered))
  |> append(
    flat_map(exceptions, find_exception_problems(
      _,
      problems:,
      commits:,
      rules: filter(rules, is_on),
    )),
  )
}

/// The lines of a commit message that name a commit.
fn find_commit_exceptions(source: SourceMessage) -> List(CommitException) {
  case starts_with(source.place, "commit ") {
    True -> parse_exception_lines(source)
    False -> []
  }
}

fn parse_exception_lines(source: SourceMessage) -> List(CommitException) {
  split(get_text(source), "\n")
  |> create_numbered_lines(number: 1, byte: 0)
  |> filter_map(parse_line(_, source.place))
}

/// The text of a message, as the run gives it to the rules.
fn get_text(source: SourceMessage) -> String {
  case source.message.body {
    "" -> source.message.title
    body -> source.message.title <> "\n\n" <> body
  }
}

/// Each line, its number from 1, and the byte where it starts.
fn create_numbered_lines(
  lines: List(String),
  number number: Int,
  byte byte: Int,
) -> List(#(String, Int, Int)) {
  case lines {
    [] -> []
    [text, ..rest] -> [
      #(text, number, byte),
      ..create_numbered_lines(
        rest,
        number: number + 1,
        byte: add_line_bytes(byte, text),
      )
    ]
  }
}

fn add_line_bytes(total: Int, line: String) -> Int {
  total + get_utf8_byte_count(line) + 1
}

fn parse_line(
  line: #(String, Int, Int),
  carrier: String,
) -> Result(CommitException, Nil) {
  case line.0 {
    "Nolint:" <> body -> parse_body(body, line:, carrier:)
    _ -> Error(Nil)
  }
}

fn parse_body(
  body: String,
  line line: #(String, Int, Int),
  carrier carrier: String,
) -> Result(CommitException, Nil) {
  let #(names, reason) = split_reason(body)
  case filter(split(names, " "), is_word) {
    [rule, name] -> create_exception(rule:, name:, reason:, line:, carrier:)
    _ -> Error(Nil)
  }
}

fn split_reason(body: String) -> #(String, String) {
  case split_once(body, "--") {
    Ok(#(names, reason)) -> #(trim(names), trim(reason))
    Error(Nil) -> #(trim(body), "")
  }
}

fn is_word(text: String) -> Bool {
  text != ""
}

fn create_exception(
  rule rule: String,
  name name: String,
  reason reason: String,
  line line: #(String, Int, Int),
  carrier carrier: String,
) -> Result(CommitException, Nil) {
  case is_commit_name(name) {
    True ->
      Ok(CommitException(
        carrier:,
        line: line.1,
        byte: line.2,
        text: line.0,
        rule:,
        name:,
        reason:,
      ))
    False -> Error(Nil)
  }
}

/// From 4 to 40 hex digits, as Git writes the name of a commit.
fn is_commit_name(name: String) -> Bool {
  let size = length(name)
  clamp(size, 4, 40) == size && all(to_graphemes(name), is_hex)
}

fn is_hex(letter: String) -> Bool {
  string.contains("0123456789abcdefABCDEF", letter)
}

/// The place and the rule that a valid line covers.
fn get_cover(
  exception: CommitException,
  commits commits: List(String),
  names names: List(String),
) -> Result(#(String, String), Nil) {
  use place <- try(get_valid_place(exception, commits:, names:))
  Ok(#(place, exception.rule))
}

fn get_valid_place(
  exception: CommitException,
  commits commits: List(String),
  names names: List(String),
) -> Result(String, Nil) {
  case is_valid(exception, names), find_target(exception, commits) {
    True, OneCommit(place:) -> Ok(place)
    _, _ -> Error(Nil)
  }
}

fn is_valid(exception: CommitException, names: List(String)) -> Bool {
  contains(names, exception.rule) && exception.reason != ""
}

fn find_target(exception: CommitException, commits: List(String)) -> Target {
  case filter(commits, starts_with(_, lowercase(exception.name))) {
    [commit] -> create_target(commit)
    [] ->
      create_no_commit(
        exception,
        "which is not a commit of this run: write the name of a commit of the branch",
      )
    _ ->
      create_no_commit(
        exception,
        "which fits more than one commit of this run: write more of its name",
      )
  }
}

fn create_target(commit: String) -> Target {
  OneCommit(place: "commit " <> slice(commit, 0, 7))
}

fn create_no_commit(exception: CommitException, why: String) -> Target {
  NoOneCommit(
    "this exception names the commit " <> exception.name <> ", " <> why,
  )
}

/// The scan of the message that holds the line reads `Rule 1a2b3c4` as the
/// name of a rule, and reports it. This line is checked here instead.
fn is_not_hidden(problem: Problem, exceptions: List(CommitException)) -> Bool {
  !any(exceptions, is_scan_problem(problem, _))
}

fn is_scan_problem(problem: Problem, exception: CommitException) -> Bool {
  #(problem.path, problem.line, problem.rule)
  == #(exception.carrier, exception.line, unknown_rule)
}

fn is_not_covered(problem: Problem, covered: List(#(String, String))) -> Bool {
  !contains(covered, #(problem.path, problem.rule))
}

/// The problem of a wrong line, when the exception rule of its kind runs.
fn find_exception_problems(
  exception: CommitException,
  problems problems: List(Problem),
  commits commits: List(String),
  rules rules: List(Rule),
) -> List(Problem) {
  find_fault(exception, problems:, commits:, rules:)
  |> try(create_fault_problem(_, exception: exception, rules: rules))
  |> result.map(wrap)
  |> unwrap([])
}

/// The rule and the text of what is wrong with a line, or `Error(Nil)` for
/// a line that covers a problem.
fn find_fault(
  exception: CommitException,
  problems problems: List(Problem),
  commits commits: List(String),
  rules rules: List(Rule),
) -> Result(#(String, String), Nil) {
  case contains(map(rules, get_name), exception.rule), exception.reason {
    False, _ -> Ok(#(unknown_rule, create_unknown_text(exception)))
    True, "" -> Ok(#(no_reason, create_no_reason_text(exception)))
    True, _ -> find_target_fault(exception, problems:, commits:)
  }
}

fn find_target_fault(
  exception: CommitException,
  problems problems: List(Problem),
  commits commits: List(String),
) -> Result(#(String, String), Nil) {
  case find_target(exception, commits) {
    NoOneCommit(message:) -> Ok(#(unknown_rule, message))
    OneCommit(place:) -> find_unused(exception, place:, problems:)
  }
}

fn find_unused(
  exception: CommitException,
  place place: String,
  problems problems: List(Problem),
) -> Result(#(String, String), Nil) {
  case any(problems, is_problem_of(_, place:, rule: exception.rule)) {
    True -> Error(Nil)
    False ->
      Ok(#(
        unused,
        "this exception covers no problem of "
          <> exception.rule
          <> " in "
          <> place
          <> ": remove it",
      ))
  }
}

fn is_problem_of(
  problem: Problem,
  place place: String,
  rule rule: String,
) -> Bool {
  #(problem.path, problem.rule) == #(place, rule)
}

fn create_unknown_text(exception: CommitException) -> String {
  "this exception names "
  <> exception.rule
  <> ", which is not a rule of the run: correct the name, or remove the exception"
}

fn create_no_reason_text(exception: CommitException) -> String {
  "this exception for "
  <> exception.rule
  <> " has no reason: write why after --, such as Nolint: "
  <> exception.rule
  <> " "
  <> exception.name
  <> " -- the reason"
}

fn create_fault_problem(
  fault: #(String, String),
  exception exception: CommitException,
  rules rules: List(Rule),
) -> Result(Problem, Nil) {
  use rule <- result.map(find(rules, has_name(_, fault.0)))
  Problem(
    suggestion: None,
    part: None,
    path: exception.carrier,
    rule: fault.0,
    severity: get_severity(rule),
    span: Span(start: exception.byte, end: exception.byte),
    line: exception.line,
    column: 1,
    message: fault.1,
    code: exception.text,
  )
}

fn has_name(rule: Rule, name: String) -> Bool {
  get_name(rule) == name
}

fn is_on(rule: Rule) -> Bool {
  get_severity(rule) != Off
}
