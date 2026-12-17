//// `baseline rename <old> <new>`: the lines of a file, a definition or a
//// rule go to its new name. The old name must be gone, and the new name
//// must be there, so a typing error carries nothing.

import dream_quality/internal/baseline/baseline_files.{
  type BaselineLine, ExceptionLine, ProblemLine, read_baseline, write_baseline,
}
import dream_quality/internal/baseline/places.{get_items, is_item_of}
import dream_quality/result.{type Diagnostic} as _run_result
import gleam/dict.{type Dict, to_list, upsert, values}
import gleam/int.{to_string}
import gleam/list.{any, contains, count, flat_map, fold, map}
import gleam/option.{type Option, None}
import gleam/result.{map_error, try}
import gleam/string.{split_once}
import simplifile.{is_file, read}

/// What the command carries.
type Renamed {
  /// A definition of a file, such as `src/shop/cart.gleam:fn load_cart`.
  RenamedItem(
    old_path: String,
    old_place: String,
    new_path: String,
    new_place: String,
  )
  /// A rule, such as `Lint.NoNestedCase`.
  RenamedRule(old: String, new: String)
  /// A file, such as `src/shop/cart.gleam`.
  RenamedFile(old: String, new: String)
}

/// Carries the lines of `old` to `new` in the baseline in `folder`, under
/// the root of the package. `rules` has the names of the rules of the
/// standards. Gives the sentence that says what moved, or why nothing
/// moved.
pub fn rename_in_baseline(
  root root: String,
  folder folder: String,
  rules rules: List(String),
  names names: #(String, String),
) -> Result(String, String) {
  let full = root <> "/" <> folder
  use lines <- try(read_baseline(full) |> map_error(get_message))
  let renamed = get_renamed(names, lines:, rules:)
  use _ <- try(check_names(renamed, root:, rules:))
  let carried = count_carried(renamed, lines)
  use _ <- try(check_carried(carried, names.0))
  use _ <- try(
    write_baseline(
      full,
      old: lines,
      lines: carry(renamed, lines),
      rules_text: None,
    )
    |> map_error(get_message),
  )
  Ok(
    "Carried "
    <> format_lines(carried)
    <> " of the baseline from "
    <> names.0
    <> " to "
    <> names.1
    <> ".",
  )
}

fn get_message(diagnostic: Diagnostic) -> String {
  diagnostic.path <> ": " <> diagnostic.message
}

/// A name with a colon is a definition. A rule is an old name that a
/// line of the baseline has as its rule, or a new name that the standards
/// have as a rule. Any other name is a file.
fn get_renamed(
  names: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
  rules rules: List(String),
) -> Renamed {
  case split_once(names.0, ":"), split_once(names.1, ":") {
    Ok(#(old_path, old_place)), Ok(#(new_path, new_place)) ->
      RenamedItem(old_path:, old_place:, new_path:, new_place:)
    _, _ -> get_rule_or_file(names, is_rule_name(names, lines:, rules:))
  }
}

fn is_rule_name(
  names: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
  rules rules: List(String),
) -> Bool {
  any(values(lines), has_rule_line(_, names.0)) || contains(rules, names.1)
}

fn get_rule_or_file(names: #(String, String), is_rule: Bool) -> Renamed {
  case is_rule {
    True -> RenamedRule(old: names.0, new: names.1)
    False -> RenamedFile(old: names.0, new: names.1)
  }
}

fn has_rule_line(lines: List(BaselineLine), rule: String) -> Bool {
  any(lines, is_rule_line(_, rule))
}

fn is_rule_line(line: BaselineLine, rule: String) -> Bool {
  line.rule == rule
}

/// The old name must be gone, and the new name must be there.
fn check_names(
  renamed: Renamed,
  root root: String,
  rules rules: List(String),
) -> Result(Nil, String) {
  case renamed {
    RenamedItem(old_path:, old_place:, new_path:, new_place:) ->
      check_both(
        old: is_item_there(root, path: old_path, place: old_place),
        new: is_item_there(root, path: new_path, place: new_place),
        names: #(old_path <> ":" <> old_place, new_path <> ":" <> new_place),
      )
    RenamedRule(old:, new:) ->
      check_both(old: contains(rules, old), new: contains(rules, new), names: #(
        old,
        new,
      ))
    RenamedFile(old:, new:) ->
      check_both(
        old: is_file_there(root, old),
        new: is_file_there(root, new),
        names: #(old, new),
      )
  }
}

fn check_both(
  old old: Bool,
  new new: Bool,
  names names: #(String, String),
) -> Result(Nil, String) {
  case old, new {
    False, True -> Ok(Nil)
    True, _ ->
      Error(
        names.0
        <> " is still there, so its lines stay. Carry the lines of a name only when it is gone",
      )
    False, False ->
      Error(
        names.1
        <> " is not there, so nothing moved. Name a file, a definition or a rule that is there",
      )
  }
}

fn is_file_there(root: String, path: String) -> Bool {
  is_file(root <> "/" <> path) == Ok(True)
}

fn is_item_there(root: String, path path: String, place place: String) -> Bool {
  read(root <> "/" <> path)
  |> result.map(get_items(path, _))
  |> result.unwrap([])
  |> is_item_of(place)
}

fn count_carried(
  renamed: Renamed,
  lines: Dict(String, List(BaselineLine)),
) -> Int {
  to_list(lines)
  |> flat_map(get_entry_lines)
  |> count(is_carried(_, renamed))
}

fn check_carried(carried: Int, old: String) -> Result(Nil, String) {
  case carried {
    0 -> Error("the baseline has no line for " <> old <> ", so nothing moved")
    _ -> Ok(Nil)
  }
}

fn get_entry_lines(
  entry: #(String, List(BaselineLine)),
) -> List(#(String, BaselineLine)) {
  map(entry.1, pair_with(entry.0, _))
}

fn pair_with(path: String, line: BaselineLine) -> #(String, BaselineLine) {
  #(path, line)
}

fn is_carried(entry: #(String, BaselineLine), renamed: Renamed) -> Bool {
  case renamed {
    RenamedItem(old_path:, old_place:, ..) ->
      entry.0 == old_path && { entry.1 }.place == old_place
    RenamedRule(old:, ..) -> { entry.1 }.rule == old
    RenamedFile(old:, ..) -> entry.0 == old
  }
}

/// The lines with each carried line at its new name.
fn carry(
  renamed: Renamed,
  lines: Dict(String, List(BaselineLine)),
) -> Dict(String, List(BaselineLine)) {
  to_list(lines)
  |> flat_map(get_entry_lines)
  |> map(carry_line(_, renamed))
  |> fold(dict.new(), add_line)
}

fn carry_line(
  entry: #(String, BaselineLine),
  renamed: Renamed,
) -> #(String, BaselineLine) {
  case is_carried(entry, renamed) {
    True -> move_line(entry, renamed)
    False -> entry
  }
}

fn move_line(
  entry: #(String, BaselineLine),
  renamed: Renamed,
) -> #(String, BaselineLine) {
  case renamed {
    RenamedItem(new_path:, new_place:, ..) -> #(
      new_path,
      set_place(entry.1, new_place),
    )
    RenamedRule(new:, ..) -> #(entry.0, set_rule(entry.1, new))
    RenamedFile(new:, ..) -> #(new, entry.1)
  }
}

fn set_place(line: BaselineLine, place: String) -> BaselineLine {
  case line {
    ProblemLine(..) -> ProblemLine(..line, place:)
    ExceptionLine(..) -> ExceptionLine(..line, place:)
  }
}

fn set_rule(line: BaselineLine, rule: String) -> BaselineLine {
  case line {
    ProblemLine(..) -> ProblemLine(..line, rule:)
    ExceptionLine(..) -> ExceptionLine(..line, rule:)
  }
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

fn format_lines(carried: Int) -> String {
  case carried {
    1 -> "1 line"
    _ -> to_string(carried) <> " lines"
  }
}
