//// `baseline rename <old> <new>`: the lines of a file, a definition or a
//// rule go to its new name. The old name must be gone, and the new name
//// must be there, so a typing error carries nothing.

import dream_quality/internal/baseline/baseline_files.{
  type BaselineLine, ExceptionLine, ProblemLine, load_baseline_lines,
  save_baseline, set_line_place,
}
import dream_quality/internal/baseline/branch.{load_package_file_presence}
import dream_quality/internal/baseline/comparison.{add_line, get_entry_lines}
import dream_quality/internal/baseline/places.{get_items, is_item_of}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/internal/system/failure.{
  type Failure, ReadFailed, format_failure,
}
import dream_quality/result.{type Diagnostic} as _run_result
import gleam/dict.{type Dict, to_list, values}
import gleam/int.{to_string}
import gleam/list.{any, contains, count, flat_map, fold, map}
import gleam/option.{None}
import gleam/result.{map_error, try}
import gleam/string.{split_once}
import simplifile.{type FileError, Enoent, read}

/// Why the baseline cannot follow a name change.
pub type RenameError {
  /// Reading or saving baseline data failed.
  BaselineFailed(diagnostic: Diagnostic)
  /// A source file could not be checked.
  SourceCheckFailed(cause: Failure)
  /// The original definition still exists.
  OriginalPresent(name: String)
  /// The replacement definition is absent.
  ReplacementMissing(name: String)
  /// The baseline contains no lines for the original definition.
  NoMatchingLine(name: String)
}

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

/// Render the reason for the baseline command.
pub fn format_rename_error(error: RenameError) -> String {
  case error {
    BaselineFailed(diagnostic:) -> get_message(diagnostic)
    SourceCheckFailed(cause:) -> format_failure(cause)
    OriginalPresent(name:) ->
      name
      <> " is still there, so its lines stay. Carry the lines of a name only when it is gone"
    ReplacementMissing(name:) ->
      name
      <> " is not there, so nothing moved. Name a file, a definition or a rule that is there"
    NoMatchingLine(name:) ->
      "the baseline has no line for " <> name <> ", so nothing moved"
  }
}

/// Carries the lines of `old` to `new` in the baseline in `folder`, under
/// the root of the package. `rules` has the names of the rules of the
/// standards. Gives the sentence that says what moved, or why nothing
/// moved.
pub fn save_renamed_baseline(
  root root: String,
  folder folder: String,
  rules rules: List(String),
  names names: #(String, String),
) -> Result(String, RenameError) {
  let full = join_root(root, folder)
  use lines <- try(load_baseline_lines(full) |> map_error(BaselineFailed))
  let renamed = get_renamed(names, lines:, rules:)
  use _ <- try(validate_names(renamed, root:, rules:))
  let carried = count_carried(renamed, lines)
  use _ <- try(validate_carried(carried, names.0))
  use _ <- try(
    save_baseline(
      full,
      old: lines,
      lines: carry(renamed, lines),
      rules_text: None,
    )
    |> map_error(BaselineFailed),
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
fn validate_names(
  renamed: Renamed,
  root root: String,
  rules rules: List(String),
) -> Result(Nil, RenameError) {
  case renamed {
    RenamedItem(old_path:, old_place:, new_path:, new_place:) ->
      validate_item_names(
        old: #(old_path, old_place),
        new: #(new_path, new_place),
        root:,
      )
    RenamedRule(old:, new:) ->
      validate_presence(
        old: contains(rules, old),
        new: contains(rules, new),
        names: #(old, new),
      )
    RenamedFile(old:, new:) -> validate_file_names(old:, new:, root:)
  }
}

/// Each definition is a path and a place.
fn validate_item_names(
  old old: #(String, String),
  new new: #(String, String),
  root root: String,
) -> Result(Nil, RenameError) {
  use old_found <- try(load_item_presence(root, path: old.0, place: old.1))
  use new_found <- try(load_item_presence(root, path: new.0, place: new.1))
  validate_presence(old: old_found, new: new_found, names: #(
    old.0 <> ":" <> old.1,
    new.0 <> ":" <> new.1,
  ))
}

fn validate_file_names(
  old old: String,
  new new: String,
  root root: String,
) -> Result(Nil, RenameError) {
  use old_found <- try(load_rename_presence(old, root))
  use new_found <- try(load_rename_presence(new, root))
  validate_presence(old: old_found, new: new_found, names: #(old, new))
}

fn validate_presence(
  old old: Bool,
  new new: Bool,
  names names: #(String, String),
) -> Result(Nil, RenameError) {
  case old, new {
    False, True -> Ok(Nil)
    True, _ -> Error(OriginalPresent(names.0))
    False, False -> Error(ReplacementMissing(names.1))
  }
}

fn load_rename_presence(
  path: String,
  root: String,
) -> Result(Bool, RenameError) {
  load_package_file_presence(path, root) |> map_error(SourceCheckFailed)
}

/// Whether the file at `path` has the definition at `place`. A file that is
/// not there has none.
fn load_item_presence(
  root: String,
  path path: String,
  place place: String,
) -> Result(Bool, RenameError) {
  let full = join_root(root, path)
  read(full) |> create_item_presence(path:, place:, full:)
}

/// A file that is not there has no definition.
fn create_item_presence(
  read: Result(String, FileError),
  path path: String,
  place place: String,
  full full: String,
) -> Result(Bool, RenameError) {
  case read {
    Ok(text) -> Ok(is_item_of(get_items(path, text), place))
    Error(Enoent) -> Ok(False)
    Error(cause) -> Error(SourceCheckFailed(ReadFailed(full, cause)))
  }
}

fn count_carried(
  renamed: Renamed,
  lines: Dict(String, List(BaselineLine)),
) -> Int {
  to_list(lines)
  |> flat_map(get_entry_lines)
  |> count(is_carried(_, renamed))
}

fn validate_carried(carried: Int, old: String) -> Result(Nil, RenameError) {
  case carried {
    0 -> Error(NoMatchingLine(old))
    _ -> Ok(Nil)
  }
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
  |> map(apply_line_rename(_, renamed))
  |> fold(dict.new(), add_line)
}

fn apply_line_rename(
  entry: #(String, BaselineLine),
  renamed: Renamed,
) -> #(String, BaselineLine) {
  case is_carried(entry, renamed) {
    True -> set_new_name(entry, renamed)
    False -> entry
  }
}

fn set_new_name(
  entry: #(String, BaselineLine),
  renamed: Renamed,
) -> #(String, BaselineLine) {
  case renamed {
    RenamedItem(new_path:, new_place:, ..) -> #(
      new_path,
      set_line_place(entry.1, new_place),
    )
    RenamedRule(new:, ..) -> #(entry.0, set_rule(entry.1, new))
    RenamedFile(new:, ..) -> #(new, entry.1)
  }
}

fn set_rule(line: BaselineLine, rule: String) -> BaselineLine {
  case line {
    ProblemLine(..) -> ProblemLine(..line, rule:)
    ExceptionLine(..) -> ExceptionLine(..line, rule:)
  }
}

fn format_lines(carried: Int) -> String {
  case carried {
    1 -> "1 line"
    _ -> to_string(carried) <> " lines"
  }
}
