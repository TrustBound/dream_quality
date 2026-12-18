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
import dream_quality/result.{
  type GonePlace, type StaleLines, GoneFile, GoneItem, StaleLines,
} as _run_result
import dream_quality/severity.{Off, Warn}
import gleam/dict.{type Dict, from_list, get, new, to_list, upsert}
import gleam/int.{max, to_string}
import gleam/json.{type Json, array, object}
import gleam/list.{
  append, contains, count, filter, filter_map, flat_map, fold, length, map,
  partition, sort, unique,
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

/// What `check` compares with.
pub type CheckBase {
  /// The run is on the base branch. A problem with no line fails, and an
  /// old line does not.
  OnBaseBranch
  /// The branch changes the rules. Each problem and each line must match.
  StrictBase
  /// The problems and the lines of the commit where the branch began.
  BranchBase(placed: List(Placed), lines: Dict(String, List(BaselineLine)))
}

/// What `check` found: the problems that fail, the problems that the
/// baseline has, the problems with no line that were there before the
/// branch, and the places with more lines than problems.
pub type CheckComparison {
  CheckComparison(
    failing: List(Problem),
    recorded: List(Problem),
    old: List(Problem),
    stale: List(StaleLines),
  )
}

/// The file, the place and the rule of a problem or a line.
type Key {
  Key(path: String, place: String, rule: String)
}

/// The problems and the lines of each key, at one commit.
type Counts {
  Counts(problems: Dict(Key, Int), lines: Dict(Key, Int))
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

/// Compares the problems with the lines for `check`. In a branch, a
/// problem fails when the branch added more problems to its place than
/// lines. Lines fail when the branch made them old: it removed the problem,
/// and kept the line. Only the lines of the rules in `ran` count, so a run
/// with `--only` finds no old line of a rule that did not run.
pub fn compare_for_check(
  placed: List(Placed),
  lines lines: Dict(String, List(BaselineLine)),
  base base: CheckBase,
  ran ran: List(String),
) -> CheckComparison {
  let now = create_counts(placed, lines) |> keep_rules(ran)
  let before = get_base_counts(base, now:) |> keep_rules(ran)
  let #(failing, passing) =
    partition(placed, is_new_problem(_, now:, before:, base:))
  let #(recorded, old) =
    partition(passing, is_covered(
      _,
      problems: now.problems,
      accepted: now.lines,
    ))
  CheckComparison(
    failing: map(failing, add_check_counts(_, now:, before:)),
    recorded: map(recorded, get_problem),
    old: map(old, get_problem),
    stale: to_list(now.lines)
      |> filter_map(get_stale(_, now:, before:, base:))
      |> sort(compare_stale),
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

pub fn add_line(
  lines: Dict(String, List(BaselineLine)),
  entry: #(String, BaselineLine),
) -> Dict(String, List(BaselineLine)) {
  upsert(lines, entry.0, prepend_line(_, entry.1))
}

pub fn prepend_line(
  lines: Option(List(BaselineLine)),
  line: BaselineLine,
) -> List(BaselineLine) {
  [line, ..option.unwrap(lines, [])]
}

pub fn get_entry_lines(
  entry: #(String, List(BaselineLine)),
) -> List(#(String, BaselineLine)) {
  map(entry.1, pair_with(entry.0, _))
}

fn create_counts(
  placed: List(Placed),
  lines: Dict(String, List(BaselineLine)),
) -> Counts {
  Counts(problems: fold(placed, new(), add_placed), lines: count_lines(lines))
}

fn keep_rules(counts: Counts, ran: List(String)) -> Counts {
  Counts(
    ..counts,
    lines: to_list(counts.lines)
      |> filter(is_ran_entry(_, ran))
      |> from_list,
  )
}

fn is_ran_entry(entry: #(Key, Int), ran: List(String)) -> Bool {
  contains(ran, { entry.0 }.rule)
}

/// The counts at the commit where the branch began. On the base branch
/// and in a strict check, the counts now take their place: then only a
/// count now can fail.
fn get_base_counts(base: CheckBase, now now: Counts) -> Counts {
  case base {
    BranchBase(placed:, lines:) -> create_counts(placed, lines)
    OnBaseBranch -> now
    StrictBase -> now
  }
}

/// On the base branch and in a strict check, each problem with no line
/// fails. In a branch, a problem fails when the branch added it, also when
/// an old line of the baseline would cover it.
fn is_new_problem(
  placed: Placed,
  now now: Counts,
  before before: Counts,
  base base: CheckBase,
) -> Bool {
  case base {
    BranchBase(..) -> is_added_in_branch(get_key(placed), now:, before:)
    OnBaseBranch ->
      !is_covered(placed, problems: now.problems, accepted: now.lines)
    StrictBase ->
      !is_covered(placed, problems: now.problems, accepted: now.lines)
  }
}

/// A problem that fails says how many problems its place has, and how many
/// lines. When the lines are enough, they are old lines that do not cover
/// a problem that came back.
fn add_check_counts(
  placed: Placed,
  now now: Counts,
  before before: Counts,
) -> Problem {
  case is_covered(placed, problems: now.problems, accepted: now.lines) {
    False -> add_removed_line_note(placed, now:, before:)
    True ->
      Problem(
        ..placed.problem,
        message: placed.problem.message
          <> " (this branch brought the problem back to "
          <> format_place(placed.place)
          <> ", and the line of the baseline is from before, so it does not cover it)",
      )
  }
}

/// A problem with no line says how many problems and lines its place has.
/// When the start of the branch had more lines for the place, it also says
/// that this branch removed the line.
fn add_removed_line_note(
  placed: Placed,
  now now: Counts,
  before before: Counts,
) -> Problem {
  let counted = add_counts(placed, problems: now.problems, accepted: now.lines)
  let key = get_key(placed)
  case get_count(before.lines, key) > get_count(now.lines, key) {
    False -> counted
    True ->
      Problem(
        ..counted,
        message: counted.message
          <> " (the baseline at the start of this branch has a line for "
          <> format_place(placed.place)
          <> ", and this branch removed it)",
      )
  }
}

/// The branch added more problems to the place than lines, or the place
/// has more problems with no line than at the start of the branch. The
/// second case is a line that the branch removed while its problem
/// stayed: the commit where the branch began has the line, so the problem
/// is not from before the branch.
fn is_added_in_branch(
  key: Key,
  now now: Counts,
  before before: Counts,
) -> Bool {
  let added = get_count(now.problems, key) - get_count(before.problems, key)
  let recorded = get_count(now.lines, key) - get_count(before.lines, key)
  max(0, added) - max(0, recorded) > 0
  || get_uncovered(key, now) > get_uncovered(key, before)
}

/// The number of problems of a place that have no line.
fn get_uncovered(key: Key, counts: Counts) -> Int {
  max(0, get_count(counts.problems, key) - get_count(counts.lines, key))
}

/// A place with more lines than problems. The lines are old because of
/// the branch when it removed more problems than lines.
fn get_stale(
  entry: #(Key, Int),
  now now: Counts,
  before before: Counts,
  base base: CheckBase,
) -> Result(StaleLines, Nil) {
  let #(key, lines) = entry
  let extra = lines - get_count(now.problems, key)
  let extra_before =
    get_count(before.lines, key) - get_count(before.problems, key)
  case extra > 0 {
    False -> Error(Nil)
    True ->
      Ok(StaleLines(
        path: key.path,
        place: key.place,
        rule: key.rule,
        lines: extra,
        caused: is_caused_by(base, extra:, extra_before:),
      ))
  }
}

fn is_caused_by(
  base: CheckBase,
  extra extra: Int,
  extra_before extra_before: Int,
) -> Bool {
  case base {
    OnBaseBranch -> False
    StrictBase -> True
    BranchBase(..) -> extra > extra_before
  }
}

fn compare_stale(a: StaleLines, b: StaleLines) -> Order {
  compare(
    a.path <> ":" <> a.place <> ":" <> a.rule,
    b.path <> ":" <> b.place <> ":" <> b.rule,
  )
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
