//// The numbers of a branch over time, for the word `numbers`. The file
//// `history.jsonl` has one line for each commit of the branch, the oldest
//// first, with the numbers of each rule. A line with no rule is a commit
//// that was not measured, such as one that does not compile. The page
//// `README.md` shows the numbers of the last measured commit, and what
//// changed in the last 20 commits.

import dream_quality/internal/report/numbers.{type CountedNumbers}
import dream_quality/result.{
  type FileCount, FileCount, RuleNumbers, UnknownFiles, get_percent,
}
import gleam/dict.{to_list}
import gleam/dynamic/decode.{
  type Decoder, dict as dict_of, field, int, optional_field, string, success,
}
import gleam/int.{to_string}
import gleam/json.{type DecodeError, type Json, object, parse}
import gleam/list.{
  filter, find, flat_map, flatten, index_map, map, reverse, sort, take,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/result.{map_error, try} as _
import gleam/string.{compare, join, slice, split, trim}

/// The source line and the original reason a history entry could not be read.
pub type HistoryError {
  /// A JSON field or the JSON document could not be decoded.
  InvalidHistoryLine(line: Int, cause: DecodeError)
  /// The history was written in another report format.
  UnsupportedHistoryVersion(line: Int, version: Int)
}

/// One line of `history.jsonl`.
pub type HistoryLine {
  /// The full name of the commit, its date as `2026-12-16` or an empty
  /// text when the line has none, and the numbers of each rule, sorted
  /// by name. No rule means that the commit was not measured.
  HistoryLine(commit: String, date: String, rules: List(HistoryRule))
}

/// The numbers of one rule in one line.
pub type HistoryRule {
  /// The name of the rule, its problems, the files that it looked at, and
  /// what the whole counts: `files` or `messages`.
  HistoryRule(rule: String, problems: Int, files: FileCount, unit: String)
}

/// The version of the lines that this tool writes.
pub const report_version = 1

/// Render a failed history read for the numbers command.
pub fn format_history_error(error: HistoryError) -> String {
  case error {
    InvalidHistoryLine(line:, ..) -> create_shape_message(line)
    UnsupportedHistoryVersion(line:, version:) ->
      "line "
      <> to_string(line)
      <> " of history.jsonl is report "
      <> to_string(version)
      <> ", and this tool reads only report 1"
  }
}

/// The lines of the text of `history.jsonl`. An empty line is left out.
///
/// Returns why a line cannot be read, with its number.
pub fn parse_history(text: String) -> Result(List(HistoryLine), HistoryError) {
  split(text, "\n")
  |> index_map(create_numbered_line)
  |> filter(has_text)
  |> parse_history_lines([])
}

/// The line of a commit that the run measured.
pub fn create_measured_line(
  commit commit: String,
  date date: String,
  counted counted: List(CountedNumbers),
) -> HistoryLine {
  HistoryLine(
    commit:,
    date:,
    rules: counted |> map(create_history_rule) |> sort(compare_rules),
  )
}

/// The text of one line, with no line break.
pub fn format_line(line: HistoryLine) -> String {
  object([
    #("report", json.int(report_version)),
    #("commit", json.string(line.commit)),
    #("date", json.string(line.date)),
    #("rules", object(map(line.rules, create_rule_json))),
  ])
  |> json.to_string
}

/// The page for people: the numbers of the last measured line, and what
/// changed in the last 20 lines, the newest first. `branch` names the
/// branch in the heading.
pub fn format_page(lines: List(HistoryLine), branch branch: String) -> String {
  let measured = filter(lines, is_measured)
  join(
    [
      "# The standards of `" <> branch <> "`",
      "",
      ..format_today(reverse(measured))
    ],
    "\n",
  )
  <> "\n\n## The last 20 merges\n\n| Date | Commit | What changed |\n| --- | --- | --- |\n"
  <> join(format_changes(lines), "\n")
  <> "\n"
}

/// Whether a line has the numbers of its commit.
pub fn is_measured(line: HistoryLine) -> Bool {
  line.rules != []
}

pub fn create_files(clean: Option(Int), whole: Option(Int)) -> FileCount {
  case clean, whole {
    Some(clean), Some(whole) -> FileCount(clean:, whole:)
    _, _ -> UnknownFiles
  }
}

fn create_numbered_line(text: String, index: Int) -> #(Int, String) {
  #(index + 1, trim(text))
}

fn has_text(line: #(Int, String)) -> Bool {
  line.1 != ""
}

fn parse_history_lines(
  lines: List(#(Int, String)),
  read: List(HistoryLine),
) -> Result(List(HistoryLine), HistoryError) {
  case lines {
    [] -> Ok(reverse(read))
    [line, ..rest] -> {
      use history_line <- try(parse_history_line(line))
      parse_history_lines(rest, [history_line, ..read])
    }
  }
}

fn parse_history_line(
  line: #(Int, String),
) -> Result(HistoryLine, HistoryError) {
  use version <- try(
    parse(line.1, field("report", int, success))
    |> map_error(InvalidHistoryLine(line.0, _)),
  )
  case version {
    1 -> parse_known_line(line)
    _ -> Error(UnsupportedHistoryVersion(line.0, version))
  }
}

fn parse_known_line(line: #(Int, String)) -> Result(HistoryLine, HistoryError) {
  parse(line.1, line_decoder())
  |> map_error(InvalidHistoryLine(line.0, _))
}

fn create_shape_message(number: Int) -> String {
  "line " <> to_string(number) <> " of history.jsonl has another shape"
}

fn line_decoder() -> Decoder(HistoryLine) {
  use commit <- field("commit", string)
  use date <- optional_field("date", "", string)
  use rules <- field("rules", dict_of(string, rule_decoder()))
  success(HistoryLine(
    commit:,
    date:,
    rules: rules |> to_list |> map(name_rule) |> sort(compare_rules),
  ))
}

fn rule_decoder() -> Decoder(HistoryRule) {
  use problems <- field("problems", int)
  use clean <- optional_field("clean", None, decode.map(int, Some))
  use whole <- optional_field("whole", None, decode.map(int, Some))
  use unit <- optional_field("of", "files", string)
  success(HistoryRule(
    rule: "",
    problems:,
    files: create_files(clean, whole),
    unit:,
  ))
}

fn name_rule(pair: #(String, HistoryRule)) -> HistoryRule {
  HistoryRule(..pair.1, rule: pair.0)
}

fn compare_rules(a: HistoryRule, b: HistoryRule) -> Order {
  compare(a.rule, b.rule)
}

fn create_history_rule(counted: CountedNumbers) -> HistoryRule {
  HistoryRule(
    rule: counted.numbers.rule,
    problems: counted.numbers.problems,
    files: counted.numbers.files,
    unit: counted.unit,
  )
}

fn create_rule_json(rule: HistoryRule) -> #(String, Json) {
  #(
    rule.rule,
    object([#("problems", json.int(rule.problems)), ..create_files_json(rule)]),
  )
}

fn create_files_json(rule: HistoryRule) -> List(#(String, Json)) {
  flatten([create_count_json(rule), create_percent_json(rule)])
}

fn create_count_json(rule: HistoryRule) -> List(#(String, Json)) {
  case rule.files {
    FileCount(clean:, whole:) -> [
      #("clean", json.int(clean)),
      #("whole", json.int(whole)),
      #("of", json.string(rule.unit)),
    ]
    UnknownFiles -> []
  }
}

fn create_percent_json(rule: HistoryRule) -> List(#(String, Json)) {
  case get_rule_percent(rule) {
    Some(percent) -> [#("percent", json.string(percent))]
    None -> []
  }
}

fn get_rule_percent(rule: HistoryRule) -> Option(String) {
  get_percent(RuleNumbers(
    rule: rule.rule,
    problems: rule.problems,
    files: rule.files,
  ))
}

/// The line under the heading and the table of the last measured line,
/// from the newest measured line and the one before it.
fn format_today(measured: List(HistoryLine)) -> List(String) {
  case measured {
    [] -> ["No commit was measured yet."]
    [last] -> format_today_table(last, before: [])
    [last, before, ..] -> format_today_table(last, before: before.rules)
  }
}

fn format_today_table(
  last: HistoryLine,
  before before: List(HistoryRule),
) -> List(String) {
  [
    "Commit `"
      <> get_short(last.commit)
      <> "`"
      <> format_date(last.date)
      <> ". A job writes this page after each merge.",
    "",
    "| Rule | Problems | Before this merge | Files with none | Percentage |",
    "| --- | ---: | ---: | ---: | ---: |",
    ..map(last.rules, format_today_row(_, before:))
  ]
}

fn format_date(date: String) -> String {
  case date {
    "" -> ""
    _ -> ", " <> date
  }
}

fn format_today_row(
  rule: HistoryRule,
  before before: List(HistoryRule),
) -> String {
  "| `"
  <> rule.rule
  <> "` | "
  <> to_string(rule.problems)
  <> " | "
  <> format_before(rule, before)
  <> " | "
  <> format_clean(rule)
  <> " | "
  <> format_percent(rule)
  <> " |"
}

fn format_before(rule: HistoryRule, before: List(HistoryRule)) -> String {
  case find(before, has_name(_, rule.rule)) {
    Ok(old) -> to_string(old.problems)
    Error(Nil) -> "-"
  }
}

fn format_clean(rule: HistoryRule) -> String {
  case rule.files {
    FileCount(clean:, whole:) -> to_string(clean) <> " of " <> to_string(whole)
    UnknownFiles -> "-"
  }
}

fn format_percent(rule: HistoryRule) -> String {
  case get_rule_percent(rule) {
    Some(percent) -> percent <> "%"
    None -> "-"
  }
}

fn has_name(rule: HistoryRule, name: String) -> Bool {
  rule.rule == name
}

/// One row for each of the last 20 lines, the newest first. Each measured
/// line is compared with the measured line before it.
fn format_changes(lines: List(HistoryLine)) -> List(String) {
  lines
  |> compare_lines(before: [], rows: [])
  |> take(20)
}

fn compare_lines(
  lines: List(HistoryLine),
  before before: List(HistoryLine),
  rows rows: List(String),
) -> List(String) {
  case lines {
    [] -> rows
    [line, ..rest] ->
      compare_lines(rest, before: add_measured(before, line), rows: [
        format_change_row(line, before),
        ..rows
      ])
  }
}

fn add_measured(
  before: List(HistoryLine),
  line: HistoryLine,
) -> List(HistoryLine) {
  case is_measured(line) {
    True -> [line]
    False -> before
  }
}

fn format_change_row(line: HistoryLine, before: List(HistoryLine)) -> String {
  "| "
  <> line.date
  <> " | `"
  <> get_short(line.commit)
  <> "` | "
  <> format_change(line, before)
  <> " |"
}

fn format_change(line: HistoryLine, before: List(HistoryLine)) -> String {
  case is_measured(line), before {
    False, _ -> "Not measured"
    True, [] -> "The first line"
    True, [old, ..] -> format_rule_changes(old.rules, line.rules)
  }
}

/// The change of each rule, by name: its count, `new` or `gone`.
fn format_rule_changes(
  old: List(HistoryRule),
  new: List(HistoryRule),
) -> String {
  let parts =
    [
      flat_map(new, format_new_rule(_, old:)),
      flat_map(old, format_gone_rule(_, new:)),
    ]
    |> flatten
    |> sort(compare)
  case parts {
    [] -> "No change"
    _ -> join(parts, ", ")
  }
}

fn format_new_rule(
  rule: HistoryRule,
  old old: List(HistoryRule),
) -> List(String) {
  case find(old, has_name(_, rule.rule)) {
    Ok(before) if before.problems == rule.problems -> []
    Ok(before) -> [
      "`"
      <> rule.rule
      <> "` "
      <> to_string(before.problems)
      <> " to "
      <> to_string(rule.problems),
    ]
    Error(Nil) -> ["`" <> rule.rule <> "` new"]
  }
}

fn format_gone_rule(
  rule: HistoryRule,
  new new: List(HistoryRule),
) -> List(String) {
  case find(new, has_name(_, rule.rule)) {
    Ok(_kept) -> []
    Error(Nil) -> ["`" <> rule.rule <> "` gone"]
  }
}

/// The first 7 signs of the name of a commit, as Git shows it.
fn get_short(commit: String) -> String {
  slice(commit, 0, 7)
}
