//// The comparison of the problems of a run with the lines of the
//// baseline. Only the amounts are certain: for each file, place and rule,
//// the problems now and the lines of the baseline. A place with more
//// problems than lines fails, with each of its problems. A place with as
//// many lines or more is recorded.

import dream_quality.{
  type Exception, type Problem, type Rule, type SettingValue, IntValue, Problem,
  TextsValue, get_exclude, get_include, get_name, get_setting_name,
  get_setting_values, get_severity,
}
import dream_quality/internal/baseline/baseline_files.{
  type BaselineLine, ExceptionLine, ProblemLine,
}
import dream_quality/internal/baseline/places.{
  type Item, file_place, is_item_of, module_place,
}
import dream_quality/result.{type GonePlace, GoneFile, GoneItem} as _run_result
import dream_quality/severity.{Off, Warn}
import gleam/dict.{type Dict, get, new, to_list, upsert}
import gleam/int.{to_string}
import gleam/json.{type Json, array, object}
import gleam/list.{
  append, count, filter, filter_map, flat_map, fold, length, map, partition,
  sort, unique,
}
import gleam/option.{type Option, unwrap}
import gleam/order.{type Order}
import gleam/string.{compare, join, split, trim}

/// A problem with the path of its file from the root of the package, and
/// its place, such as `fn load_cart`.
pub type Placed {
  Placed(problem: Problem, path: String, place: String)
}

/// An exception with the path and the place of its problem.
pub type PlacedException {
  PlacedException(exception: Exception, path: String, place: String)
}

/// The problems that fail, and the problems that the baseline has.
pub type Comparison {
  Comparison(failing: List(Problem), recorded: List(Problem))
}

/// The file, the place and the rule of a problem or a line.
type Key {
  Key(path: String, place: String, rule: String)
}

/// Compares the problems with the lines. A problem of a place with more
/// problems than lines fails. When the baseline has lines for that place,
/// the message says how many.
pub fn compare_with_lines(
  placed: List(Placed),
  lines: Dict(String, List(BaselineLine)),
) -> Comparison {
  let problems = fold(placed, new(), add_placed)
  let accepted = count_lines(lines)
  let #(recorded, failing) =
    partition(placed, is_covered(_, problems:, accepted:))
  Comparison(
    failing: map(failing, add_counts(_, problems:, accepted:)),
    recorded: map(recorded, get_problem),
  )
}

/// The lines of the problems and exceptions of a run, by the path of
/// their file.
pub fn create_lines(
  placed: List(Placed),
  excepted: List(PlacedException),
) -> Dict(String, List(BaselineLine)) {
  append(map(placed, create_problem_line), map(excepted, create_exception_line))
  |> fold(new(), add_line)
}

/// The lines after `baseline record`: the lines of `rule` from the run, and
/// the lines of each other rule as they were.
pub fn record_rule(
  old: Dict(String, List(BaselineLine)),
  current current: Dict(String, List(BaselineLine)),
  rule rule: String,
) -> Dict(String, List(BaselineLine)) {
  let kept =
    flat_map(to_list(old), get_entry_lines)
    |> filter(is_other_rule(_, rule))
  let added =
    flat_map(to_list(current), get_entry_lines)
    |> filter(is_rule(_, rule))
  append(kept, added)
  |> fold(new(), add_line)
}

/// The places of the baseline that are gone: a file that is not there, or
/// a definition that its file does not have now. `items` has the
/// definitions of each file that is there.
pub fn get_gone_places(
  lines: Dict(String, List(BaselineLine)),
  items items: Dict(String, List(Item)),
) -> List(GonePlace) {
  to_list(lines)
  |> flat_map(get_gone_of_file(_, items))
  |> sort(compare_gone)
}

/// The text of `rules.jsonl`: one line for each rule that is on, with its
/// severity, its settings and its paths.
pub fn create_rules_text(rules: List(Rule)) -> String {
  rules
  |> filter(is_on)
  |> sort(compare_rules)
  |> map(format_rule)
  |> join("")
}

/// The number of problems of a rule that the baseline accepts, by key.
fn count_lines(lines: Dict(String, List(BaselineLine))) -> Dict(Key, Int) {
  to_list(lines)
  |> flat_map(create_line_keys)
  |> fold(new(), add_key)
}

fn create_line_keys(entry: #(String, List(BaselineLine))) -> List(Key) {
  filter_map(entry.1, create_line_key(_, entry.0))
}

fn create_line_key(line: BaselineLine, path: String) -> Result(Key, Nil) {
  case line {
    ProblemLine(place:, rule:, ..) -> Ok(Key(path:, place:, rule:))
    ExceptionLine(..) -> Error(Nil)
  }
}

fn add_placed(counts: Dict(Key, Int), placed: Placed) -> Dict(Key, Int) {
  add_key(counts, get_key(placed))
}

fn add_key(counts: Dict(Key, Int), key: Key) -> Dict(Key, Int) {
  upsert(counts, key, increment)
}

fn increment(count: Option(Int)) -> Int {
  unwrap(count, 0) + 1
}

fn get_key(placed: Placed) -> Key {
  Key(path: placed.path, place: placed.place, rule: placed.problem.rule)
}

fn is_covered(
  placed: Placed,
  problems problems: Dict(Key, Int),
  accepted accepted: Dict(Key, Int),
) -> Bool {
  let key = get_key(placed)
  get_count(problems, key) <= get_count(accepted, key)
}

fn get_count(counts: Dict(Key, Int), key: Key) -> Int {
  get(counts, key) |> result_unwrap(0)
}

fn result_unwrap(value: Result(Int, Nil), default: Int) -> Int {
  case value {
    Ok(count) -> count
    Error(Nil) -> default
  }
}

/// A problem of a place that the baseline has lines for says how many
/// problems the place has, and how many the baseline has.
fn add_counts(
  placed: Placed,
  problems problems: Dict(Key, Int),
  accepted accepted: Dict(Key, Int),
) -> Problem {
  let key = get_key(placed)
  case get_count(accepted, key) {
    0 -> placed.problem
    lines ->
      Problem(
        ..placed.problem,
        message: placed.problem.message
          <> " ("
          <> format_place(placed.place)
          <> " has "
          <> to_string(get_count(problems, key))
          <> " problems of this rule, and the baseline has "
          <> to_string(lines)
          <> ")",
      )
  }
}

fn format_place(place: String) -> String {
  case place {
    "module" -> "this module"
    "file" -> "this file"
    _ -> place
  }
}

fn get_problem(placed: Placed) -> Problem {
  placed.problem
}

fn create_problem_line(placed: Placed) -> #(String, BaselineLine) {
  #(
    placed.path,
    ProblemLine(
      place: placed.place,
      rule: placed.problem.rule,
      code: get_short_code(placed.problem.code),
    ),
  )
}

fn create_exception_line(excepted: PlacedException) -> #(String, BaselineLine) {
  let problem = excepted.exception.problem
  #(
    excepted.path,
    ExceptionLine(
      place: excepted.place,
      rule: problem.rule,
      reason: excepted.exception.reason,
    ),
  )
}

/// The code of the line of a problem, with each run of spaces as one.
fn get_short_code(code: String) -> String {
  split(trim(code), " ")
  |> filter(is_word)
  |> join(" ")
}

fn is_word(part: String) -> Bool {
  part != ""
}

fn add_line(
  lines: Dict(String, List(BaselineLine)),
  entry: #(String, BaselineLine),
) -> Dict(String, List(BaselineLine)) {
  upsert(lines, entry.0, prepend_line(_, entry.1))
}

fn prepend_line(
  lines: Option(List(BaselineLine)),
  line: BaselineLine,
) -> List(BaselineLine) {
  [line, ..option.unwrap(lines, [])]
}

fn get_entry_lines(
  entry: #(String, List(BaselineLine)),
) -> List(#(String, BaselineLine)) {
  map(entry.1, pair_with(entry.0, _))
}

fn pair_with(path: String, line: BaselineLine) -> #(String, BaselineLine) {
  #(path, line)
}

fn is_rule(entry: #(String, BaselineLine), rule: String) -> Bool {
  { entry.1 }.rule == rule
}

fn is_other_rule(entry: #(String, BaselineLine), rule: String) -> Bool {
  !is_rule(entry, rule)
}

fn get_gone_of_file(
  entry: #(String, List(BaselineLine)),
  items: Dict(String, List(Item)),
) -> List(GonePlace) {
  case get(items, entry.0) {
    Ok(found) -> get_gone_items(entry, found)
    Error(Nil) -> [GoneFile(path: entry.0, lines: length(entry.1))]
  }
}

fn get_gone_items(
  entry: #(String, List(BaselineLine)),
  items: List(Item),
) -> List(GonePlace) {
  entry.1
  |> map(get_line_place)
  |> unique
  |> filter(is_gone_place(_, items))
  |> map(create_gone_item(_, entry))
}

fn get_line_place(line: BaselineLine) -> String {
  line.place
}

fn is_gone_place(place: String, items: List(Item)) -> Bool {
  is_definition_place(place) && !is_item_of(items, place)
}

fn is_definition_place(place: String) -> Bool {
  place != module_place && place != file_place
}

fn create_gone_item(
  place: String,
  entry: #(String, List(BaselineLine)),
) -> GonePlace {
  GoneItem(path: entry.0, lines: count(entry.1, has_place(_, place)), place:)
}

fn has_place(line: BaselineLine, place: String) -> Bool {
  line.place == place
}

fn compare_gone(a: GonePlace, b: GonePlace) -> Order {
  compare(format_gone(a), format_gone(b))
}

fn format_gone(gone: GonePlace) -> String {
  case gone {
    GoneFile(path:, ..) -> path
    GoneItem(path:, place:, ..) -> path <> ":" <> place
  }
}

fn is_on(rule: Rule) -> Bool {
  get_severity(rule) != Off
}

fn compare_rules(a: Rule, b: Rule) -> Order {
  compare(get_name(a), get_name(b))
}

fn format_rule(rule: Rule) -> String {
  object([
    #("rule", json.string(get_name(rule))),
    #("severity", json.string(format_severity(rule))),
    #("settings", object(map(get_setting_values(rule), format_setting))),
    #("include", array(get_include(rule), json.string)),
    #("exclude", array(get_exclude(rule), json.string)),
  ])
  |> json.to_string
  <> "\n"
}

/// The severity of a rule that is on.
fn format_severity(rule: Rule) -> String {
  case get_severity(rule) == Warn {
    True -> "warn"
    False -> "error"
  }
}

fn format_setting(value: SettingValue) -> #(String, Json) {
  #(get_setting_name(value), format_setting_json(value))
}

fn format_setting_json(value: SettingValue) -> Json {
  case value {
    IntValue(value:, ..) -> json.int(value)
    TextsValue(value:, ..) -> array(value, json.string)
  }
}
