//// The numbers of each rule, as `--numbers` and the summary of a pull
//// request show them: the count of problems, the files with none and the
//// percentage. On a branch with the numbers of its start, each line shows
//// the change, or "no change". A rule that a person judges has no line,
//// because the tool cannot count for it.

import dream_quality/internal/report/lines.{format_count}
import dream_quality/result.{
  type FileCount, type RuleFacts, type RuleInput, type RuleNumbers,
  type RuleResult, type RunResult, FileCount, Messages, NoStartNumbers,
  NumbersAtStart, Reader, UnknownFiles, get_fact_input, get_percent,
  get_rule_numbers, get_rules, get_start_numbers,
}
import gleam/int.{max, to_string}
import gleam/list.{append, drop, filter_map, find, fold, map, reverse, zip}
import gleam/option.{type Option, None, Some}
import gleam/string.{join, pad_end, trim_end}

/// The parts of the line of one rule, in the order of the line.
pub type NumberLine {
  /// The name of the rule, the parts of its line, and whether the run
  /// compared it with the commit where the branch began and found no
  /// change.
  NumberLine(rule: String, parts: List(String), unchanged: Bool)
}

/// The numbers of one rule that the tool counts for.
pub type CountedNumbers {
  /// The numbers, and what the whole counts: `files` or `messages`.
  CountedNumbers(numbers: RuleNumbers, unit: String)
}

/// The line of each rule that the tool counts for, in the order of the
/// rules of the run.
pub fn get_number_lines(run: RunResult) -> List(NumberLine) {
  let start = case get_start_numbers(run) {
    NumbersAtStart(numbers) -> numbers
    NoStartNumbers(_reason) -> []
  }
  get_rules(run)
  |> zip(get_rule_numbers(run))
  |> filter_map(create_line(_, start:))
}

/// The numbers of each rule that the tool counts for, in the order of the
/// rules of the run. A rule that a person judges has none.
pub fn get_counted_numbers(run: RunResult) -> List(CountedNumbers) {
  get_rules(run)
  |> zip(get_rule_numbers(run))
  |> filter_map(create_counted)
}

/// The sentence that says why the lines show no change, or nothing when
/// the run has the numbers of the start of its branch.
pub fn get_no_comparison(run: RunResult) -> Option(String) {
  case get_start_numbers(run) {
    NumbersAtStart(_numbers) -> None
    NoStartNumbers(reason) ->
      Some(
        "No comparison with the commit where the branch began: "
        <> reason
        <> ".",
      )
  }
}

/// The block of `--numbers` in the terminal: a heading, one line for each
/// rule with its parts in columns, and the reason when there is no
/// comparison.
pub fn format_numbers_block(run: RunResult) -> List(String) {
  let lines = get_number_lines(run)
  let widths = fold(lines, [], add_widths)
  let reason = case get_no_comparison(run) {
    Some(sentence) -> [sentence]
    None -> []
  }
  ["Numbers:", ..map(lines, format_columns(_, widths:))]
  |> append(reason)
}

/// The numbers of a rule come from its result, so each result has its
/// numbers at the same place in the two lists.
fn create_line(
  pair: #(RuleResult, RuleNumbers),
  start start: List(RuleNumbers),
) -> Result(NumberLine, Nil) {
  create_counted_line(pair.1, facts: pair.0.facts, start:)
}

fn create_counted(
  pair: #(RuleResult, RuleNumbers),
) -> Result(CountedNumbers, Nil) {
  count_rule(pair.1, get_fact_input(pair.0.facts))
}

fn count_rule(
  numbers: RuleNumbers,
  input: RuleInput,
) -> Result(CountedNumbers, Nil) {
  case input {
    Reader(..) -> Error(Nil)
    _ -> Ok(CountedNumbers(numbers:, unit: get_unit(input)))
  }
}

fn create_counted_line(
  numbers: RuleNumbers,
  facts facts: RuleFacts,
  start start: List(RuleNumbers),
) -> Result(NumberLine, Nil) {
  case get_fact_input(facts), find(start, is_same_rule(_, numbers)) {
    Reader(..), _ -> Error(Nil)
    input, Ok(before) ->
      Ok(NumberLine(
        numbers.rule,
        create_change_parts(before, numbers, unit: get_unit(input)),
        unchanged: is_unchanged(before, numbers),
      ))
    input, Error(Nil) ->
      Ok(NumberLine(
        numbers.rule,
        create_plain_parts(numbers, unit: get_unit(input)),
        unchanged: False,
      ))
  }
}

fn is_same_rule(before: RuleNumbers, now: RuleNumbers) -> Bool {
  before.rule == now.rule
}

/// A rule of messages counts the messages that it read.
fn get_unit(input: RuleInput) -> String {
  case input {
    Messages(..) -> "messages"
    _ -> "files"
  }
}

fn create_plain_parts(numbers: RuleNumbers, unit unit: String) -> List(String) {
  [format_problems(numbers.problems), ..create_file_parts(numbers, unit:)]
}

fn create_file_parts(numbers: RuleNumbers, unit unit: String) -> List(String) {
  case numbers.files, get_percent(numbers) {
    FileCount(clean:, whole:), Some(percent) -> [
      format_files(clean:, whole:, unit:),
      percent <> "%",
    ]
    FileCount(clean:, whole:), None -> [format_files(clean:, whole:, unit:)]
    UnknownFiles, _ -> []
  }
}

/// "no change: 705 problems, 73.8%", or "27 -> 24 problems" and the change
/// of the files with none.
fn create_change_parts(
  before: RuleNumbers,
  now: RuleNumbers,
  unit unit: String,
) -> List(String) {
  case is_unchanged(before, now) {
    True -> [format_no_change(now)]
    False -> [
      to_string(before.problems) <> " -> " <> format_problems(now.problems),
      ..create_file_change(before, now, unit:)
    ]
  }
}

/// The two pairs that a line prints are the same: the problems, and the
/// percentages, or the counts of a rule with no percentage.
fn is_unchanged(before: RuleNumbers, now: RuleNumbers) -> Bool {
  before.problems == now.problems && is_same_share(before, now)
}

fn is_same_share(before: RuleNumbers, now: RuleNumbers) -> Bool {
  case get_percent(before), get_percent(now) {
    Some(old), Some(new) -> old == new
    _, _ -> before.files == now.files
  }
}

fn format_no_change(now: RuleNumbers) -> String {
  case get_percent(now) {
    Some(percent) ->
      "no change: " <> format_problems(now.problems) <> ", " <> percent <> "%"
    None -> "no change: " <> format_problems(now.problems)
  }
}

/// The percentages when both sides have one. Else the counts, and nothing
/// for a rule that knows no files.
fn create_file_change(
  before: RuleNumbers,
  now: RuleNumbers,
  unit unit: String,
) -> List(String) {
  case get_percent(before), get_percent(now) {
    Some(old), Some(new) -> [
      old <> "% -> " <> new <> "% of " <> unit <> " have none",
    ]
    _, _ -> create_count_change(before.files, now.files, unit:)
  }
}

fn create_count_change(
  before: FileCount,
  now: FileCount,
  unit unit: String,
) -> List(String) {
  case before, now {
    FileCount(clean: old_clean, whole: old_whole), FileCount(clean:, whole:) -> [
      to_string(old_clean)
      <> " of "
      <> to_string(old_whole)
      <> " -> "
      <> format_files(clean:, whole:, unit:),
    ]
    _, _ -> []
  }
}

fn format_problems(count: Int) -> String {
  format_count(count, singular: "problem", plural: "problems")
}

fn format_files(
  clean clean: Int,
  whole whole: Int,
  unit unit: String,
) -> String {
  to_string(clean) <> " of " <> to_string(whole) <> " " <> unit <> " have none"
}

/// The widest text of each column: the rule, then each part.
/// The last cell of a line gets no padding, so it sets no width: a short
/// line such as "no change: 0 problems, 100%" does not widen a column.
fn add_widths(widths: List(Int), line: NumberLine) -> List(Int) {
  [line.rule, ..line.parts]
  |> reverse
  |> drop(1)
  |> reverse
  |> map(string.length)
  |> find_max_widths(widths, _)
}

fn find_max_widths(widths: List(Int), lengths: List(Int)) -> List(Int) {
  case widths, lengths {
    [width, ..rest], [length, ..more] -> [
      max(width, length),
      ..find_max_widths(rest, more)
    ]
    [], more -> more
    rest, [] -> rest
  }
}

fn format_columns(line: NumberLine, widths widths: List(Int)) -> String {
  "  "
  <> join(format_padded_cells([line.rule, ..line.parts], widths), "   ")
  |> trim_end
}

fn format_padded_cells(cells: List(String), widths: List(Int)) -> List(String) {
  case cells, widths {
    [cell, ..rest], [width, ..more] -> [
      pad_end(cell, to: width, with: " "),
      ..format_padded_cells(rest, more)
    ]
    _, _ -> cells
  }
}
