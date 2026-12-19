//// The text of `STANDARDS.md` and of the section for agents, made from the
//// rules of the standards, and the part of a file between the two markers
//// of the tool. The text reads the rules, never the result of a run, so
//// it is true also when the code does not parse.

import dream_quality.{
  type Example, type Rule, type SettingValue, Example, IntValue, TextsValue,
  format_setting_value, get_description, get_examples, get_exclude, get_guidance,
  get_include, get_link, get_name, get_part_guidances, get_reader_fix,
  get_reader_good, get_reader_steps, get_setting_name, get_setting_values,
  get_severity, get_why, is_ordered_setting, is_reader_check,
}
import dream_quality/severity.{Off, Warn}
import gleam/int.{add, max, to_string}
import gleam/list.{
  filter, first, flat_map, flatten, fold, index_map, map, partition, reverse,
  unique,
}
import gleam/option.{type Option, None, Some}
import gleam/result.{unwrap}
import gleam/string.{
  contains, ends_with, join, length, repeat, replace, split, trim_start,
}

/// The most characters of a setting that the section for agents writes on
/// the line of its rule. A longer setting goes below the rule as a list.
const longest_inline_setting = 120

/// The line before the part that the tool writes.
pub const start_marker = "<!-- dream_quality:start -->"

/// The line after the part that the tool writes.
pub const end_marker = "<!-- dream_quality:end -->"

/// The two lines around the part that the tool writes in one file.
pub type Markers {
  Markers(start: String, end: String)
}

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

/// The markers of the full text and of the template of a pull request.
pub const document_markers = Markers(start: start_marker, end: end_marker)

/// The markers of the section for agents of one package, with its name.
/// Packages in one repository can share a file, and each keeps a section
/// of its own.
pub fn create_agent_markers(package: String) -> Markers {
  Markers(
    start: "<!-- dream_quality:agents:start " <> package <> " -->",
    end: "<!-- dream_quality:agents:end " <> package <> " -->",
  )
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

/// The text for agents between the markers, for an agent that knows
/// nothing about the tool. The first line says what to do, with the
/// package and the command that checks the first list. The first list has
/// one line for each rule that the tool checks, with its description, its
/// settings, its files and whether a problem is a warning. The second list
/// has each rule that no tool checks, with its steps, what is good, and
/// what to do if not. A rule that is off is left out, because nobody
/// checks it. The rules of the boxes of the pull request repeat the second
/// list, so one line stands for them.
pub fn create_agent_part(
  rules: List(Rule),
  package package: String,
  command command: String,
) -> String {
  let #(boxes, own) = partition(filter(rules, is_on), is_box_rule)
  let #(read, checked) = partition(own, is_reader_check)
  [
    "Follow these rules in each change to the package `"
      <> package
      <> "`. `"
      <> command
      <> "` checks the first list.",
    join(map(checked, format_checked_rule), "\n"),
    format_read_rules(read),
    format_box_line(boxes, read:),
  ]
  |> filter(is_not_empty)
  |> join("\n\n")
}

/// The file with the part between its markers in place of the old part.
/// The text before the start marker and after the end marker stays as it
/// is, byte for byte.
pub fn set_marked_part(
  text: String,
  part: String,
  markers markers: Markers,
) -> Result(String, MarkerError) {
  case split(text, markers.start) {
    [before, after] -> set_part_after_start(before, after:, part:, markers:)
    [_] -> Error(NoMarkers)
    _ -> Error(TwoMarkers)
  }
}

/// The text of a new file: the two markers with the part between them.
pub fn create_marked_file(part: String, markers markers: Markers) -> String {
  create_marked_part(part, markers) <> "\n"
}

pub fn format_agent_step(step: String, index: Int) -> String {
  "  " <> to_string(index + 1) <> ". " <> step
}

fn set_part_after_start(
  before: String,
  after after: String,
  part part: String,
  markers markers: Markers,
) -> Result(String, MarkerError) {
  case split(after, markers.end), contains(before, markers.end) {
    _, True -> Error(MarkersOutOfOrder)
    [_old, rest], False ->
      Ok(before <> create_marked_part(part, markers) <> rest)
    [_], False -> Error(NoMarkers)
    _, False -> Error(TwoMarkers)
  }
}

fn create_marked_part(part: String, markers: Markers) -> String {
  markers.start <> "\n\n" <> part <> "\n\n" <> markers.end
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

/// A rule: its heading, its description, its why, its guidance, its
/// examples, how it runs, and its link.
fn format_rule(rule: Rule) -> String {
  [
    ["### " <> get_name(rule), get_description(rule)],
    format_why(get_why(rule)),
    format_guidance(rule),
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

/// The guidance of the team as its own paragraph, then one item for each
/// part that has guidance. A part with no guidance has no item.
fn format_guidance(rule: Rule) -> List(String) {
  [
    get_guidance_lines(rule),
    format_part_list(get_part_guidances(rule)),
  ]
  |> flatten
}

fn get_guidance_lines(rule: Rule) -> List(String) {
  case get_guidance(rule) {
    Some(text) -> [text]
    None -> []
  }
}

fn format_part_list(parts: List(#(String, String))) -> List(String) {
  case parts {
    [] -> []
    _ -> [join(map(parts, format_part_item(_, indent: "")), "\n")]
  }
}

/// An item of the guidance of a part. The lines of the text after the
/// first keep their breaks, indented within the item.
fn format_part_item(part: #(String, String), indent indent: String) -> String {
  indent
  <> "- `"
  <> part.0
  <> "`: "
  <> format_indented_lines(part.1, indent <> "  ")
}

fn format_indented_lines(text: String, indent: String) -> String {
  replace(text, "\n", "\n" <> indent)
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
  |> trim_blank_lines
  |> reverse
  |> join("\n")
}

fn trim_blank_lines(lines: List(String)) -> List(String) {
  case lines {
    ["", ..rest] -> trim_blank_lines(rest)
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
  |> format_italics
}

fn format_italics(text: String) -> String {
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
  format_text(format_setting_value(value))
}

/// A text as code, or "empty". A line end is written as `\n`, so the
/// text stays on its line, and a text with a backtick gets a longer fence.
fn format_text(text: String) -> String {
  case replace(text, "\r", "\\r") |> replace("\n", "\\n") {
    "" -> "empty"
    flat -> format_fenced_text(flat, fence: get_fence(flat, "`"))
  }
}

fn format_fenced_text(text: String, fence fence: String) -> String {
  case fence {
    "`" -> fence <> text <> fence
    _ -> fence <> " " <> text <> " " <> fence
  }
}

/// The shortest run of backticks that the text does not hold.
fn get_fence(text: String, fence: String) -> String {
  case contains(text, fence) {
    True -> get_fence(text, fence <> "`")
    False -> fence
  }
}

fn add_only_in(pattern: String) -> String {
  "only in `" <> pattern <> "`"
}

fn add_not_in(pattern: String) -> String {
  "not in `" <> pattern <> "`"
}

/// The two rules that the standards add for the boxes of the pull request.
fn is_box_rule(rule: Rule) -> Bool {
  case get_name(rule) {
    "Checklist.MissingBox" | "Checklist.OpenBox" -> True
    _ -> False
  }
}

fn format_checked_rule(rule: Rule) -> String {
  format_rule_line(rule, format_agent_severity(rule))
}

/// The line of a rule: its name, its description, its settings and its
/// files, then the words of `end`.
fn format_rule_line(rule: Rule, end: List(String)) -> String {
  let #(long, short) = partition(get_setting_values(rule), is_long_setting)
  let line =
    [
      ["- `" <> get_name(rule) <> "`: " <> add_full_stop(get_description(rule))],
      map(short, format_agent_setting),
      map(get_include(rule), format_agent_include),
      map(get_exclude(rule), format_agent_exclude),
      end,
    ]
    |> flatten
    |> join(" ")
  [
    [line],
    map(long, format_long_setting),
    format_agent_guidance(rule),
  ]
  |> flatten
  |> join("\n")
}

/// The guidance of the team below the line of its rule, as an item, then
/// one item for each part that has guidance.
fn format_agent_guidance(rule: Rule) -> List(String) {
  [
    map(get_guidance_lines(rule), format_guidance_item),
    map(get_part_guidances(rule), format_part_item(_, indent: "  ")),
  ]
  |> flatten
}

fn format_guidance_item(text: String) -> String {
  "  - " <> format_indented_lines(text, "    ")
}

/// The text of a rule with a full stop at its end, when it ends with no
/// mark of a sentence, so that the next words start a sentence of their
/// own.
fn add_full_stop(text: String) -> String {
  case is_sentence_ended(text) {
    True -> text
    False -> text <> "."
  }
}

/// Whether the text ends with a full stop, a mark of exclamation or a
/// question mark.
fn is_sentence_ended(text: String) -> Bool {
  ends_with(text, ".") || is_exclaimed_or_asked(text)
}

fn is_exclaimed_or_asked(text: String) -> Bool {
  ends_with(text, "!") || ends_with(text, "?")
}

fn is_long_setting(value: SettingValue) -> Bool {
  get_long_texts(value) != Error(Nil)
}

/// The texts of a setting that is too long for the line of its rule. A
/// whole number is always short.
fn get_long_texts(value: SettingValue) -> Result(List(String), Nil) {
  case value {
    TextsValue(value: texts, ..) -> find_long_texts(texts)
    IntValue(..) -> Error(Nil)
  }
}

fn find_long_texts(texts: List(String)) -> Result(List(String), Nil) {
  case length(join(texts, "; ")) > longest_inline_setting {
    True -> Ok(texts)
    False -> Error(Nil)
  }
}

/// A long setting below its rule: its name, then one item for each text,
/// numbered when the order of the texts is their meaning.
fn format_long_setting(value: SettingValue) -> String {
  let texts = unwrap(get_long_texts(value), [])
  join([format_long_name(value), ..format_long_items(value, texts)], "\n")
}

fn format_long_name(value: SettingValue) -> String {
  case is_ordered_setting(value) {
    True -> "  - `" <> get_setting_name(value) <> "`, in order:"
    False -> "  - `" <> get_setting_name(value) <> "`:"
  }
}

fn format_long_items(value: SettingValue, texts: List(String)) -> List(String) {
  case is_ordered_setting(value) {
    True -> index_map(texts, format_numbered_item)
    False -> map(texts, format_bullet_item)
  }
}

fn format_numbered_item(text: String, index: Int) -> String {
  "    " <> to_string(index + 1) <> ". " <> format_text(text)
}

fn format_bullet_item(text: String) -> String {
  "    - " <> format_text(text)
}

fn format_agent_setting(value: SettingValue) -> String {
  format_setting(value) <> "."
}

fn format_agent_include(pattern: String) -> String {
  "Only in `" <> pattern <> "`."
}

fn format_agent_exclude(pattern: String) -> String {
  "Not in `" <> pattern <> "`."
}

fn format_agent_severity(rule: Rule) -> List(String) {
  case get_severity(rule) {
    Warn -> ["A problem is a warning."]
    _ -> []
  }
}

fn format_read_rules(rules: List(Rule)) -> String {
  case rules {
    [] -> ""
    _ ->
      join(
        [
          "No tool checks these rules. Do each check before you commit.",
          ..map(rules, format_read_rule)
        ],
        "\n",
      )
  }
}

fn format_read_rule(rule: Rule) -> String {
  [
    [format_rule_line(rule, [])],
    index_map(get_reader_steps(rule), format_agent_step),
    [
      "  - Good: " <> get_reader_good(rule),
      "  - If not: " <> get_reader_fix(rule),
    ],
  ]
  |> flatten
  |> join("\n")
}

fn format_box_line(boxes: List(Rule), read read: List(Rule)) -> String {
  case boxes, read {
    [_, ..], [_, ..] ->
      "The pull request has a box for each check of the second list. Tick each box after you do its check."
    _, _ -> ""
  }
}

fn format_off_rules(rules: List(Rule)) -> List(String) {
  case rules {
    [] -> []
    _ -> ["## Rules that are off", format_off_names(rules)]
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
