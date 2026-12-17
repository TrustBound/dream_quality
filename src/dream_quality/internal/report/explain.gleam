//// The text of `explain RULE`, and the names of the parts of a rule that
//// other texts share.

import dream_quality.{
  type Input, type MessageKind, type Rule, type SettingValue, AllFiles,
  BranchName, Commit, EachFile, FixupCommit, MergeCommit, PullRequest,
  format_setting_value, get_description, get_exclude, get_include, get_input,
  get_link, get_message_kinds, get_name, get_setting_description,
  get_setting_name, get_setting_values, get_severity, get_text_paths, get_why,
  is_text_check,
}
import dream_quality/internal/report/lines.{join_lines}
import dream_quality/severity.{type Severity, Off, Warn}
import gleam/list.{find, flatten, map}
import gleam/option.{values}
import gleam/string.{join, lowercase}

/// The rule as the run has it, one part on each line: its name, severity
/// and input, its description, its settings, its files, its why and its
/// link.
pub fn format_rule(rule: Rule) -> String {
  [
    [
      get_name(rule)
        <> ": "
        <> format_severity(get_severity(rule))
        <> ", "
        <> format_rule_input(rule),
      get_description(rule),
    ],
    map(get_setting_values(rule), format_setting),
    format_patterns("include", get_include(rule)),
    format_patterns("exclude", get_exclude(rule)),
    values([get_why(rule), get_link(rule)]),
  ]
  |> flatten
  |> map(join_lines)
  |> join("\n")
}

/// What the check of the rule gets: each file, all files, the text files
/// that it names, such as "reads gleam.toml", or messages, such as
/// "reads commits, pull requests".
pub fn format_rule_input(rule: Rule) -> String {
  case get_message_kinds(rule) {
    [] -> format_file_input(rule)
    kinds -> "reads " <> join(map(kinds, format_message_kind), ", ")
  }
}

/// The name of an input: "each file" or "all files".
pub fn format_input(input: Input) -> String {
  case input {
    EachFile -> "each file"
    AllFiles -> "all files"
  }
}

/// An unknown rule name. Names tell capitals apart, so a name that differs
/// only in capitals names the rule that the standards have.
pub fn format_unknown_rule(name: String, rules: List(Rule)) -> String {
  let lower = lowercase(name)
  case find(rules, has_lowercase_name(_, lower)) {
    Ok(rule) ->
      "unknown rule: "
      <> name
      <> ". The standards have "
      <> get_name(rule)
      <> ", and a rule name tells capitals apart"
    Error(Nil) ->
      "unknown rule: "
      <> name
      <> ". The rules of the standards are "
      <> join(map(rules, get_name), ", ")
  }
}

pub fn format_severity(chosen: Severity) -> String {
  case chosen {
    severity.Error -> "error"
    Warn -> "warn"
    Off -> "off"
  }
}

fn format_message_kind(kind: MessageKind) -> String {
  case kind {
    Commit -> "commits"
    MergeCommit -> "merge commits"
    FixupCommit -> "fixup commits"
    BranchName -> "the name of the branch"
    PullRequest -> "pull requests"
  }
}

fn format_file_input(rule: Rule) -> String {
  case is_text_check(rule), get_text_paths(rule) {
    False, _ -> format_input(get_input(rule))
    True, [] -> "reads only the paths of the files of the package"
    True, paths -> "reads " <> join(paths, ", ")
  }
}

fn format_setting(value: SettingValue) -> String {
  get_setting_name(value)
  <> " = "
  <> format_setting_value(value)
  <> ": "
  <> get_setting_description(value)
}

fn format_patterns(label: String, patterns: List(String)) -> List(String) {
  case patterns {
    [] -> []
    _ -> [label <> ": " <> join(patterns, ", ")]
  }
}

fn has_lowercase_name(rule: Rule, lower: String) -> Bool {
  lowercase(get_name(rule)) == lower
}
