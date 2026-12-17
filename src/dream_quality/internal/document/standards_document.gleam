//// The text of `STANDARDS.md` and `STANDARDS_SHORT.md`, made from the
//// rules of the standards, and the part of a file between the two markers
//// of the tool. The text reads the rules, never the result of a run, so
//// it is true also when the code does not parse.

import dream_quality.{
  type Example, type Rule, type SettingValue, Example, format_setting_value,
  get_description, get_examples, get_exclude, get_include, get_link, get_name,
  get_reader_fix, get_reader_good, get_reader_steps, get_setting_name,
  get_setting_values, get_severity, get_why, is_reader_check,
}
import dream_quality/severity.{Off, Warn}
import gleam/int.{add, max, to_string}
import gleam/list.{
  filter, first, flat_map, flatten, fold, index_map, map, partition, reverse,
  unique,
}
import gleam/option.{type Option, None, Some}
import gleam/result.{unwrap}
import gleam/string.{contains, join, repeat, split, trim_start}

/// The line before the part that the tool writes.
pub const start_marker = "<!-- dream_quality:start -->"

/// The line after the part that the tool writes.
pub const end_marker = "<!-- dream_quality:end -->"

/// Why the part between the markers cannot be written.
pub type MarkerError {
  /// The file has no start marker, or no end marker.
  NoMarkers
  /// The file has more than one start marker or end marker.
  TwoMarkers
  /// The end marker comes before the start marker.
  MarkersOutOfOrder
}

/// The rules of one group: the first part of their names, such as `Lint`.
type Group {
  Group(name: String, rules: List(Rule))
}

/// The full text between the markers: a `##` heading for each group, in
/// the order in which the standards first name it, and a `###` heading for
/// each rule of the group, in the order of the standards. The rules that
/// are off are only names, in a list at the end.
pub fn create_document_part(rules: List(Rule)) -> String {
  let #(on, off) = partition(rules, is_on)
  [
    flat_map(create_groups(on), format_group),
    format_off_rules(off),
  ]
  |> flatten
  |> join("\n\n")
}

/// The short text between the markers: one line for each rule that is on,
/// with its name, its description and whether a problem is a warning.
pub fn create_short_part(rules: List(Rule)) -> String {
  let #(on, off) = partition(rules, is_on)
  [
    [join(map(on, format_short_rule), "\n")],
    format_short_off_rules(off),
  ]
  |> flatten
  |> filter(is_not_empty)
  |> join("\n\n")
}

/// The file with the part between its markers in place of the old part.
/// The text before the start marker and after the end marker stays as it
/// is, byte for byte.
pub fn replace_part(text: String, part: String) -> Result(String, MarkerError) {
  case split(text, start_marker) {
    [before, after] -> replace_after_start(before, after:, part:)
    [_] -> Error(NoMarkers)
    _ -> Error(TwoMarkers)
  }
}

/// The text of a new file: the two markers with the part between them.
pub fn create_marked_file(part: String) -> String {
  start_marker <> "\n\n" <> part <> "\n\n" <> end_marker <> "\n"
}

fn replace_after_start(
  before: String,
  after after: String,
  part part: String,
) -> Result(String, MarkerError) {
  case split(after, end_marker), contains(before, end_marker) {
    _, True -> Error(MarkersOutOfOrder)
    [_old, rest], False -> Ok(before <> create_marked_part(part) <> rest)
    [_], False -> Error(NoMarkers)
    _, False -> Error(TwoMarkers)
  }
}

fn create_marked_part(part: String) -> String {
  start_marker <> "\n\n" <> part <> "\n\n" <> end_marker
}

fn is_on(rule: Rule) -> Bool {
  get_severity(rule) != Off
}

fn is_not_empty(text: String) -> Bool {
  text != ""
}

/// The groups in the order in which the rules first name them.
fn create_groups(rules: List(Rule)) -> List(Group) {
  rules
  |> map(get_group_name)
  |> unique
  |> map(create_group(_, rules))
}

fn create_group(name: String, rules: List(Rule)) -> Group {
  Group(name:, rules: filter(rules, is_in_group(_, name)))
}

fn is_in_group(rule: Rule, name: String) -> Bool {
  get_group_name(rule) == name
}

/// The part of the name before the first dot. A name with no dot is its
/// own group.
/// The part of the name before its first dot. Each rule name has a dot,
/// so the whole name is only a fallback.
fn get_group_name(rule: Rule) -> String {
  let name = get_name(rule)
  split(name, ".") |> first |> unwrap(name)
}

fn format_group(group: Group) -> List(String) {
  ["## " <> group.name, ..map(group.rules, format_rule)]
}

/// A rule: its heading, its description, its why, its examples, how it
/// runs, and its link.
fn format_rule(rule: Rule) -> String {
  [
    ["### " <> get_name(rule), get_description(rule)],
    format_why(get_why(rule)),
    format_reader_check(rule),
    flat_map(get_examples(rule), format_example),
    [format_run(rule)],
    format_link(get_link(rule)),
  ]
  |> flatten
  |> join("\n\n")
}

fn format_why(why: Option(String)) -> List(String) {
  case why {
    Some(text) -> ["**Why?** " <> text]
    None -> []
  }
}

fn format_link(link: Option(String)) -> List(String) {
  case link {
    Some(address) -> ["More: <" <> address <> ">"]
    None -> []
  }
}

fn format_example(example: Example) -> List(String) {
  let Example(path:, bad:, good:) = example
  [
    "❌ **Bad**",
    format_code(path, bad),
    "✅ **Good**",
    format_code(path, good),
  ]
}

/// A code block with the path as its first line. The fence is longer than
/// each fence of backticks in the code, so a fence in an example does not
/// close the block.
fn format_code(path: String, code: String) -> String {
  let fence = repeat("`", get_fence_length(code))
  fence <> "gleam\n// " <> path <> "\n" <> trim_end_lines(code) <> "\n" <> fence
}

fn get_fence_length(code: String) -> Int {
  code
  |> split("\n")
  |> fold(2, add_backtick_count)
  |> add(1)
}

fn add_backtick_count(longest: Int, line: String) -> Int {
  max(longest, count_backticks(trim_start(line), 0))
}

fn count_backticks(text: String, count: Int) -> Int {
  case text {
    "`" <> rest -> count_backticks(rest, count + 1)
    _ -> count
  }
}

fn trim_end_lines(code: String) -> String {
  code
  |> split("\n")
  |> reverse
  |> drop_blank_lines
  |> reverse
  |> join("\n")
}

fn drop_blank_lines(lines: List(String)) -> List(String) {
  case lines {
    ["", ..rest] -> drop_blank_lines(rest)
    _ -> lines
  }
}

/// How the rule runs: whether a problem fails the check, its settings, and
/// its files, in one line of italics.
fn format_run(rule: Rule) -> String {
  [
    [format_checker(rule)],
    map(get_setting_values(rule), format_setting),
    map(get_include(rule), add_only_in),
    map(get_exclude(rule), add_not_in),
  ]
  |> flatten
  |> join(" · ")
  |> wrap_italics
}

fn wrap_italics(text: String) -> String {
  "*" <> text <> "*"
}

/// A reader checks a rule of the checklist, so its severity says nothing.
fn format_checker(rule: Rule) -> String {
  case is_reader_check(rule) {
    True -> "A reader checks it, with the checklist"
    False -> format_severity(rule)
  }
}

fn format_reader_check(rule: Rule) -> List(String) {
  case is_reader_check(rule) {
    True -> [
      "**How to check:**",
      join(index_map(get_reader_steps(rule), format_step), "\n"),
      "**Good:** " <> get_reader_good(rule),
      "**If not:** " <> get_reader_fix(rule),
    ]
    False -> []
  }
}

fn format_step(step: String, index: Int) -> String {
  to_string(index + 1) <> ". " <> step
}

fn format_severity(rule: Rule) -> String {
  case get_severity(rule) {
    Warn -> "A problem is a warning"
    _ -> "A problem fails the check"
  }
}

fn format_setting(value: SettingValue) -> String {
  "`" <> get_setting_name(value) <> "` is " <> format_value(value)
}

fn format_value(value: SettingValue) -> String {
  case format_setting_value(value) {
    "" -> "empty"
    text -> "`" <> text <> "`"
  }
}

fn add_only_in(pattern: String) -> String {
  "only in `" <> pattern <> "`"
}

fn add_not_in(pattern: String) -> String {
  "not in `" <> pattern <> "`"
}

fn format_short_rule(rule: Rule) -> String {
  "- `"
  <> get_name(rule)
  <> "`: "
  <> get_description(rule)
  <> format_short_severity(rule)
}

fn format_short_severity(rule: Rule) -> String {
  case get_severity(rule) {
    Warn -> " A problem is a warning."
    _ -> ""
  }
}

fn format_off_rules(rules: List(Rule)) -> List(String) {
  case rules {
    [] -> []
    _ -> ["## Rules that are off", format_off_names(rules)]
  }
}

fn format_short_off_rules(rules: List(Rule)) -> List(String) {
  case rules {
    [] -> []
    _ -> [format_off_names(rules)]
  }
}

fn format_off_names(rules: List(Rule)) -> String {
  "This repository does not ask for these: "
  <> join(map(rules, format_name), ", ")
  <> "."
}

fn format_name(rule: Rule) -> String {
  "`" <> get_name(rule) <> "`"
}
