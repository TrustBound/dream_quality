//// The text of `explain RULE`, and the names of the parts of a rule that
//// other texts share.

import dream_quality.{
  type Input, type Rule, type SettingValue, AllFiles, EachFile,
}
import dream_quality/internal/report/lines
import dream_quality/severity.{type Severity}
import gleam/list
import gleam/option
import gleam/string

/// The rule as the run has it, one part on each line: its name, severity
/// and input, its description, its settings, its files, its why and its
/// link.
pub fn format_rule(rule: Rule) -> String {
  [
    [
      dream_quality.get_name(rule)
        <> ": "
        <> format_severity(dream_quality.get_severity(rule))
        <> ", "
        <> format_rule_input(rule),
      dream_quality.get_description(rule),
    ],
    list.map(dream_quality.get_setting_values(rule), format_setting),
    format_patterns("include", dream_quality.get_include(rule)),
    format_patterns("exclude", dream_quality.get_exclude(rule)),
    option.values([dream_quality.get_why(rule), dream_quality.get_link(rule)]),
  ]
  |> list.flatten
  |> list.map(lines.join_lines)
  |> string.join("\n")
}

/// What the check of the rule gets: each file, all files, or the text
/// files that it names, such as "reads gleam.toml".
pub fn format_rule_input(rule: Rule) -> String {
  case dream_quality.get_text_paths(rule) {
    [] -> format_input(dream_quality.get_input(rule))
    paths -> "reads " <> string.join(paths, ", ")
  }
}

/// The name of an input: "each file" or "all files".
pub fn format_input(input: Input) -> String {
  case input {
    EachFile -> "each file"
    AllFiles -> "all files"
  }
}

fn format_setting(value: SettingValue) -> String {
  dream_quality.get_setting_name(value)
  <> " = "
  <> dream_quality.format_setting_value(value)
  <> ": "
  <> dream_quality.get_setting_description(value)
}

fn format_patterns(label: String, patterns: List(String)) -> List(String) {
  case patterns {
    [] -> []
    _ -> [label <> ": " <> string.join(patterns, ", ")]
  }
}

/// An unknown rule name. Names tell capitals apart, so a name that differs
/// only in capitals names the rule that the standards have.
pub fn format_unknown_rule(name: String, rules: List(Rule)) -> String {
  let lower = string.lowercase(name)
  case list.find(rules, has_lowercase_name(_, lower)) {
    Ok(rule) ->
      "unknown rule: "
      <> name
      <> ". The standards have "
      <> dream_quality.get_name(rule)
      <> ", and a rule name tells capitals apart"
    Error(Nil) ->
      "unknown rule: "
      <> name
      <> ". The rules of the standards are "
      <> string.join(list.map(rules, dream_quality.get_name), ", ")
  }
}

fn has_lowercase_name(rule: Rule, lower: String) -> Bool {
  string.lowercase(dream_quality.get_name(rule)) == lower
}

pub fn format_severity(chosen: Severity) -> String {
  case chosen {
    severity.Error -> "error"
    severity.Warn -> "warn"
    severity.Off -> "off"
  }
}
