//// The modules that `gleam.toml` hides with the line `internal_modules`.
//// Without the line, Gleam hides `<package>/internal` and each module
//// under it.
////
//// The answer is certain in both directions, or it is `Unknown`. Gleam
//// matches a `*` with any text, `/` included: its own default
//// `$PACKAGE/internal/*` hides `shop/internal/codec/array`. So a pattern
//// with no `**` matches here exactly as in Gleam. A pattern with `**`
//// hides a module only when the strict match of `**` as whole folders
//// finds it, and it can hide a module unless a match that lets each `*`
//// and `**` stand for any text fails. A pattern with `?`, `[`, `{`, `\` or
//// `!` is not read, so it makes each module that no other pattern hides
//// `Unknown`.

import dream_quality.{
  type TextFile, type Texts, get_text, get_text_files, get_text_path,
}
import dream_quality/internal/files/glob.{is_match}
import gleam/dict.{type Dict}
import gleam/list.{
  all, any, append, drop, filter_map, find, map, reverse, take_while, unique,
}
import gleam/result.{is_ok, replace_error, try, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, length, replace, split,
  split_once, starts_with,
}
import tom.{type Toml, NotFound, String, WrongType, get_array, get_string, parse}

/// Whether Gleam hides a module.
pub type Visibility {
  /// Gleam hides the module.
  Hidden
  /// Gleam does not hide the module. `hidden_place` says where a hidden
  /// module goes, for a message: `under shop/internal/` when `gleam.toml`
  /// has no line, and `that internal_modules hides` when it
  /// has one.
  Visible(hidden_place: String)
  /// The patterns cannot say: `gleam.toml` is missing or unreadable, or a
  /// pattern that could hide the module is not read.
  Unknown
}

/// The patterns of a package, or nothing when `gleam.toml` cannot say.
pub opaque type HiddenModules {
  HiddenModules(patterns: List(String), place: String)
  UnknownModules
}

/// The signs of a pattern that are not read.
const unread_signs = ["?", "[", "{", "\\", "!"]

pub fn read_hidden_modules(texts: Texts) -> HiddenModules {
  read_config_hidden_modules(texts, "gleam.toml")
}

pub fn read_package_hidden_modules(
  texts: Texts,
  path path: String,
) -> HiddenModules {
  read_config_hidden_modules(texts, get_package_config(path))
}

pub fn get_visibility(hidden: HiddenModules, module: String) -> Visibility {
  case hidden {
    UnknownModules -> Unknown
    HiddenModules(patterns:, place:) ->
      get_pattern_visibility(patterns, module:, place:)
  }
}

pub fn is_visible(hidden: HiddenModules, module: String) -> Bool {
  case get_visibility(hidden, module) {
    Visible(..) -> True
    Hidden | Unknown -> False
  }
}

pub fn get_hidden_folders(hidden: HiddenModules) -> List(String) {
  case hidden {
    UnknownModules -> []
    HiddenModules(patterns:, place: _) ->
      patterns |> filter_map(parse_pattern_folder) |> unique
  }
}

pub fn get_text_value(value: Toml) -> Result(String, Nil) {
  case value {
    String(text) -> Ok(text)
    _ -> Error(Nil)
  }
}

pub fn get_strict_pattern(pattern: String) -> String {
  case ends_with(pattern, "/**") {
    True -> pattern <> "/*"
    False -> pattern
  }
}

/// Reads the patterns from the text `gleam.toml`, with `$PACKAGE` replaced
/// by the name of the package.
///
/// Returns `UnknownModules` when there is no `gleam.toml`, it does not
/// parse, it names no package, or the line is not a list of texts.
/// Reads the patterns of the package of the file at `path`: the
/// `gleam.toml` beside its first folder `src`, `test` or `dev`, so that a
/// module of a package inside the package follows its own `gleam.toml`.
///
/// Returns `UnknownModules` as `read_hidden_modules` does.
fn read_config_hidden_modules(texts: Texts, config: String) -> HiddenModules {
  get_text_files(texts)
  |> find(has_text_path(_, config))
  |> try(parse_config)
  |> unwrap(UnknownModules)
}

/// The path of the `gleam.toml` of the package that holds the file. A
/// file in no folder `src`, `test` or `dev` is of the root package.
fn get_package_config(path: String) -> String {
  let folders = split(path, "/") |> reverse |> drop(1) |> reverse
  let package = take_while(folders, is_outside_code_folder)
  case package == folders {
    True -> "gleam.toml"
    False -> package |> append(["gleam.toml"]) |> join("/")
  }
}

fn is_outside_code_folder(name: String) -> Bool {
  !list.contains(["src", "test", "dev"], name)
}

/// Whether Gleam hides the module, named as an import names it.
/// Tells whether Gleam surely leaves the module public. A module that the
/// patterns cannot place is not.
/// The folders of hidden modules that the patterns name: the folder `F`
/// of each pattern `F`, `F/*` or `F/**` with no other sign. A pattern such
/// as `shop/*_internal` names no folder.
fn parse_pattern_folder(pattern: String) -> Result(String, Nil) {
  let folder = pattern |> remove_suffix("/**") |> remove_suffix("/*")
  case is_plain_folder(folder) {
    True -> Ok(folder)
    False -> Error(Nil)
  }
}

fn remove_suffix(text: String, suffix: String) -> String {
  case ends_with(text, suffix) {
    True -> drop_end(text, length(suffix))
    False -> text
  }
}

fn is_plain_folder(folder: String) -> Bool {
  folder != "" && !any(["*", ..unread_signs], contains(folder, _))
}

/// A pattern that ends in `/**` needs one more name here, because Gleam
/// may not match the folder itself.
fn has_text_path(file: TextFile, path: String) -> Bool {
  get_text_path(file) == path
}

fn parse_config(file: TextFile) -> Result(HiddenModules, Nil) {
  use toml <- try(parse(get_text(file)) |> replace_error(Nil))
  use package <- try(get_string(toml, ["name"]) |> replace_error(Nil))
  get_internal_modules(toml, package)
}

/// The hidden modules of the list `internal_modules`, or the default of
/// Gleam when the package has no list.
fn get_internal_modules(
  toml: Dict(String, Toml),
  package: String,
) -> Result(HiddenModules, Nil) {
  case get_array(toml, ["internal_modules"]) {
    Ok(values) -> create_listed_modules(values, package)
    Error(WrongType(..)) -> Error(Nil)
    Error(NotFound(..)) ->
      Ok(HiddenModules(
        patterns: [package <> "/internal", package <> "/internal/*"],
        place: "under " <> package <> "/internal/",
      ))
  }
}

fn create_listed_modules(
  values: List(Toml),
  package: String,
) -> Result(HiddenModules, Nil) {
  case all(values, is_text_value) {
    True ->
      Ok(HiddenModules(
        patterns: values
          |> filter_map(get_text_value)
          |> map(replace(_, "$PACKAGE", package)),
        place: "that internal_modules hides",
      ))
    False -> Error(Nil)
  }
}

fn is_text_value(value: Toml) -> Bool {
  is_ok(get_text_value(value))
}

fn get_pattern_visibility(
  patterns: List(String),
  module module: String,
  place place: String,
) -> Visibility {
  case any(patterns, is_surely_hidden(_, module)) {
    True -> Hidden
    False -> get_unhidden_visibility(patterns, module:, place:)
  }
}

/// Whether a pattern does not read, or matches the module only loosely.
fn is_unsure_match(patterns: List(String), module module: String) -> Bool {
  any(patterns, is_unread) || any(patterns, is_loose_match(_, module))
}

fn get_unhidden_visibility(
  patterns: List(String),
  module module: String,
  place place: String,
) -> Visibility {
  case is_unsure_match(patterns, module:) {
    True -> Unknown
    False -> Visible(hidden_place: place)
  }
}

fn is_unread(pattern: String) -> Bool {
  any(unread_signs, contains(pattern, _))
}

/// A pattern that Gleam surely matches with the module.
fn is_surely_hidden(pattern: String, module: String) -> Bool {
  case is_unread(pattern), contains(pattern, "**") {
    True, _ -> False
    False, False -> is_star_match(split(pattern, "*"), module)
    False, True -> is_match(get_strict_pattern(pattern), module)
  }
}

/// A match where each `*` and `**` stands for any text, and `/**` or `**/`
/// can stand for nothing. Gleam can match no more than this.
fn is_loose_match(pattern: String, module: String) -> Bool {
  pattern
  |> replace("/**", "*")
  |> replace("**/", "*")
  |> replace("**", "*")
  |> split("*")
  |> is_star_match(module)
}

/// Whether the text is the parts with any text between them: the first
/// part at the start, the last part at the end, the others in order. A
/// part in the middle takes its first place in the text, because a later
/// place leaves less text for the parts after it.
fn is_star_match(parts: List(String), text: String) -> Bool {
  case parts {
    [first, next, ..more] ->
      starts_with(text, first)
      && is_rest_match(next, more:, in: drop_start(text, length(first)))
    _ -> text == join(parts, "")
  }
}

fn is_rest_match(
  part: String,
  more more: List(String),
  in text: String,
) -> Bool {
  case more {
    [] -> ends_with(text, part)
    [next, ..rest] -> is_middle_match(part, next:, more: rest, in: text)
  }
}

fn is_middle_match(
  part: String,
  next next: String,
  more more: List(String),
  in text: String,
) -> Bool {
  case split_once(text, part) {
    Ok(#(_, after)) -> is_rest_match(next, more:, in: after)
    Error(Nil) -> False
  }
}
