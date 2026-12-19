//// The diagnostics of a run, as text: a problem of the rules, a file that
//// cannot be read or parsed, and a path outside a package. The console is
//// the edge of the system, so typed errors become text here.

import dream_errors.{type Error as DreamError, get_cause}
import dream_quality.{
  type PatternFault, type QualityError, type ReportedPlace, type RuleProblem,
  BadExampleNotReported, DuplicateRule, EmptyBraces, ExampleUnparseable,
  ExceptionForUnknownRule, ExceptionNotAllowed, ExceptionWithoutReason,
  FileUnreadable, GoodExampleReported, InputNotAllowed, InvalidExceptionPath,
  InvalidLink, InvalidPattern, InvalidRuleName, InvalidTextPath, NestedBraces,
  NoMessageKinds, NoRuleToSet, PartGuidanceTwice, PartGuidanceWithoutParts,
  PlaceOutsideFile, RepeatedException, ReportedBytes, ReportedLine,
  SettingBelowMinimum, SettingDefaultBelowMinimum, SettingValueUnknown,
  SourceUnparseable, UnclosedBrace, UnknownName, UnknownPart, UnopenedBrace,
}
import dream_quality/internal/cli/files.{create_read_diagnostic}
import dream_quality/internal/files/discovery.{type DiscoveryError, format_error}
import dream_quality/internal/report/explain.{format_input}
import dream_quality/internal/settings/choices.{
  UnknownChoice, format_unknown_choice,
}
import dream_quality/internal/system/failure.{type Failure, format_failure}
import dream_quality/result.{type Diagnostic, Diagnostic, Place}
import glance.{UnexpectedEndOfInput, UnexpectedToken}
import gleam/int.{to_string}
import gleam/list.{map}
import gleam/option.{None, Some}
import gleam/string.{join}
import glexer/token

pub fn create_message_diagnostic(message: String) -> Diagnostic {
  Diagnostic(path: "", place: None, message: message)
}

/// A run with no rule that checks the code checks nothing, so it must not
/// look clean.
pub const no_rule_diagnostic =
  Diagnostic(
    path: "",
    place: None,
    message: "No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.",
  )

pub fn format_rule_problem(problem: RuleProblem) -> Diagnostic {
  Diagnostic(path: "", place: None, message: get_rule_problem_message(problem))
}

/// A diagnostic from the engine's error. The typed cause says what went
/// wrong; the path is the one the target named, so the diagnostic matches
/// the problems of the same file.
pub fn format_lint_error(
  error: DreamError(QualityError),
  path: String,
) -> Diagnostic {
  format_standards_error(get_cause(error), path)
}

/// A diagnostic from an error in finding the package, with the path that
/// the error names.
pub fn format_discovery_error(error: DiscoveryError) -> Diagnostic {
  let #(path, text) = format_error(error)
  Diagnostic(path: path, place: None, message: text)
}

/// A diagnostic from a file that could not be read or written, a program
/// that failed, or a text that does not parse.
pub fn create_failure_diagnostic(failure: Failure) -> Diagnostic {
  Diagnostic(path: "", place: None, message: format_failure(failure))
}

fn get_rule_problem_message(problem: RuleProblem) -> String {
  case problem {
    DuplicateRule(name:) ->
      "two rules are named "
      <> name
      <> ": replace the first with set_rule, or give one of them its own name with set_name"
    InvalidRuleName(name: "") ->
      "a rule has an empty name: give it a name with set_name"
    InvalidRuleName(name:) ->
      "the rule name \""
      <> name
      <> "\" must have the form Department.Name, with only letters, digits and underscores in each part"
    InvalidTextPath(rule:, path:) ->
      rule
      <> ": the path \""
      <> path
      <> "\" of OnTexts is not the path of a text file in the package: give a path relative to the root of the package, with no empty, . or .. part, such as gleam.toml. A check of modules reads a Gleam module"
    InvalidLink(rule:, link:) ->
      rule
      <> ": the link \""
      <> link
      <> "\" is not a URI: give a full address with its scheme, such as https://example.com/standards#rules, and write a space as %20"
    SettingValueUnknown(rule:, setting:, value:, allowed:) ->
      rule
      <> ": "
      <> format_unknown_choice(UnknownChoice(setting:, value:, allowed:))
    SettingDefaultBelowMinimum(rule:, setting:, default:, minimum:) ->
      rule
      <> ": the default of "
      <> setting
      <> " is "
      <> to_string(default)
      <> ", the least it can be is "
      <> to_string(minimum)
      <> ": give create_int_setting a default of at least the minimum"
    SettingBelowMinimum(rule:, setting:, value:, minimum:) ->
      rule
      <> ": "
      <> setting
      <> " is "
      <> to_string(value)
      <> ", the least it can be is "
      <> to_string(minimum)
    InvalidPattern(rule:, setting:, pattern:, fault:) ->
      rule
      <> ": the pattern \""
      <> pattern
      <> "\" of "
      <> setting
      <> " does not parse: "
      <> format_pattern_fault(fault)
    UnknownPart(rule:, part:, parts:) ->
      rule
      <> ": the guidance of a part names \""
      <> part
      <> "\", which is no part of the rule: write one of "
      <> join(map(parts, format_quoted_part), ", ")
    PartGuidanceTwice(rule:, part:) ->
      rule
      <> ": the guidance of the part \""
      <> part
      <> "\" is there two times: keep one"
    NoMessageKinds(rule:) ->
      rule
      <> " reads no kind of message, so it checks nothing: give set_message_kinds a kind, such as [Commit]"
    PartGuidanceWithoutParts(rule:, part:) ->
      rule
      <> ": the guidance of the part \""
      <> part
      <> "\" is on a rule that has no parts: give it with set_guidance"
    NoRuleToSet(name:) ->
      "set_rule found no rule named "
      <> name
      <> " to replace: add a new rule or a copy with add_rule"
    InputNotAllowed(rule:, input:) ->
      rule <> " does not allow the input " <> format_input(input)
    ExampleUnparseable(rule:, path:, cause:) ->
      rule
      <> ": the example "
      <> path
      <> " does not parse: "
      <> format_parse_error(cause)
    BadExampleNotReported(rule:, path:) ->
      rule
      <> " finds nothing in the bad source of its example "
      <> path
      <> ": correct the check or the example"
    GoodExampleReported(rule:, path:) ->
      rule
      <> " reports the good source of its example "
      <> path
      <> ": correct the check or the example"
    ExceptionForUnknownRule(rule:, path:) ->
      "add_exception for "
      <> path
      <> " names "
      <> rule
      <> ", which is not a rule of the standards: add the rule with add_rule, or remove the exception"
    ExceptionNotAllowed(rule:, path:) ->
      rule
      <> " allows no exception, so add_exception for "
      <> path
      <> " covers nothing: remove it, and change the code"
    ExceptionWithoutReason(rule:, path:) ->
      "add_exception for "
      <> rule
      <> " in "
      <> path
      <> " has no reason: write why the rule does not hold in the file"
    InvalidExceptionPath(rule:, path:) ->
      rule
      <> ": the path \""
      <> path
      <> "\" of add_exception is not relative to the root of the package: give a path such as src/shop/parser.gleam, with no empty, . or .. part"
    RepeatedException(rule:, path:) ->
      "add_exception repeats an exception for "
      <> rule
      <> " in "
      <> path
      <> ": remove one of them"
  }
}

fn format_standards_error(error: QualityError, path: String) -> Diagnostic {
  case error {
    FileUnreadable(cause:, ..) -> create_read_diagnostic(path, cause)
    SourceUnparseable(line:, column:, cause:, ..) ->
      Diagnostic(
        path: path,
        place: Some(Place(line:, column:)),
        message: "could not parse: " <> format_parse_error(cause),
      )
    PlaceOutsideFile(rule:, place: reported, ..) ->
      Diagnostic(
        path: path,
        place: None,
        message: rule
          <> " reported "
          <> format_reported_place(reported)
          <> ", which is not a place in the file: correct the check of the rule",
      )
  }
}

fn format_parse_error(error: glance.Error) -> String {
  case error {
    UnexpectedToken(token:, ..) ->
      "unexpected token \"" <> token.to_source(token) <> "\""
    UnexpectedEndOfInput -> "unexpected end of file"
  }
}

fn format_reported_place(place: ReportedPlace) -> String {
  case place {
    ReportedBytes(start:, end:) ->
      "the bytes " <> to_string(start) <> " to " <> to_string(end)
    ReportedLine(line:) -> "the line " <> to_string(line)
  }
}

fn format_pattern_fault(fault: PatternFault) -> String {
  case fault {
    UnclosedBrace(column) ->
      "column "
      <> to_string(column)
      <> ": the { does not close: write {{} for a {"
    UnopenedBrace(column) ->
      "column " <> to_string(column) <> ": the } has no {: write {}} for a }"
    EmptyBraces(column) ->
      "column "
      <> to_string(column)
      <> ": the braces are empty: write {}} for a }"
    UnknownName(column:, name:) ->
      "column "
      <> to_string(column)
      <> ": {"
      <> name
      <> "} is no name of a pattern: write {digits}, {word}, {a,b}, {*}, {{} or {}}"
    NestedBraces(column) ->
      "column " <> to_string(column) <> ": braces cannot be inside braces"
  }
}

fn format_quoted_part(part: String) -> String {
  "\"" <> part <> "\""
}
