//// The modules that `gleam.toml` hides with the line `internal_modules`.
//// Without the line, Gleam hides `<package>/internal` and each module
//// under it. Each module follows the `gleam.toml` of its own package.
////
//// The answer is certain in both directions, or it is `Unknown`. Gleam
//// matches a `*` with any text, `/` included: its own default
//// `$PACKAGE/internal/*` hides `shop/internal/codec/array`. So a pattern
//// with no `**` matches here exactly as in Gleam. A pattern with `**`
//// hides a module only when the strict match of `**` as whole folders
//// finds it, and it can hide a module unless a match that lets each `*`
//// and `**` stand for any text fails. A pattern with `?`, `[`, `{`, `\` or
//// `!` is not read, so it makes each module that no other pattern hides
//// `Unknown`. A rule that meets an `Unknown` module says so with
//// `find_unplaced_findings`, and reports nothing for the module itself.

import dream_quality.{
  type File, type Finding, type TextFile, type Texts, create_line_finding,
  create_text_finding, get_module_name, get_path, get_text, get_text_files,
  get_text_path,
}
import dream_quality/internal/files/glob.{is_match}
import gleam/dict.{type Dict}
import gleam/list.{
  all, any, append, drop, filter, filter_map, find, first, index_map, map,
  partition, reverse, take_while, unique,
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

/// The patterns of a package, or why its `gleam.toml` cannot give them.
pub opaque type HiddenModules {
  HiddenModules(config: TextFile, patterns: List(HiddenPattern), place: String)
  MissingConfig(config: String)
  UnreadableConfig(config: TextFile)
}

/// A pattern as `gleam.toml` writes it, and with `$PACKAGE` replaced by the
/// name of the package.
type HiddenPattern {
  HiddenPattern(written: String, expanded: String)
}

/// The signs of a pattern that are not read.
const unread_signs = ["?", "[", "{", "\\", "!"]

/// Parses the patterns of the root package from the text `gleam.toml`.
///
/// Returns `MissingConfig` when there is no `gleam.toml`, and
/// `UnreadableConfig` when it does not parse, names no package, or its line
/// is not a list of texts.
pub fn parse_hidden_modules(texts: Texts) -> HiddenModules {
  parse_config_hidden_modules(texts, "gleam.toml")
}

/// Parses the patterns of the package of the file at `path`: the
/// `gleam.toml` beside its first folder `src`, `test` or `dev`, so that a
/// module of a package inside the package follows its own `gleam.toml`. A
/// file in no such folder is of the root package.
///
/// Returns `MissingConfig` or `UnreadableConfig` as `parse_hidden_modules`
/// does.
pub fn parse_package_hidden_modules(
  texts: Texts,
  path path: String,
) -> HiddenModules {
  parse_config_hidden_modules(texts, get_package_config(path))
}

/// Whether Gleam hides the module, named as an import names it.
pub fn get_visibility(hidden: HiddenModules, module: String) -> Visibility {
  case hidden {
    MissingConfig(..) | UnreadableConfig(..) -> Unknown
    HiddenModules(patterns:, place:, ..) ->
      get_pattern_visibility(map(patterns, get_expanded), module:, place:)
  }
}

/// Tells whether Gleam surely leaves the module of the file public, by the
/// `gleam.toml` of its package. A module that the patterns cannot place is
/// not.
pub fn is_visible(file: File, texts texts: Texts) -> Bool {
  case get_file_visibility(file, texts) {
    Visible(..) -> True
    Hidden | Unknown -> False
  }
}

/// The folders of hidden modules that the patterns name: the folder `F`
/// of each pattern `F`, `F/*` or `F/**` with no other sign. A pattern such
/// as `shop/*_internal` names no folder.
pub fn get_hidden_folders(hidden: HiddenModules) -> List(String) {
  case hidden {
    MissingConfig(..) | UnreadableConfig(..) -> []
    HiddenModules(patterns:, ..) ->
      patterns
      |> map(get_expanded)
      |> filter_map(parse_pattern_folder)
      |> unique
  }
}

/// Says, for each package, which of the files have a module that its
/// `gleam.toml` cannot place, and why: one finding for each `gleam.toml`,
/// on the line of the first pattern that the tool does not read, or on
/// line 1 when the file does not parse. A missing `gleam.toml` gets its
/// finding on the first such module.
pub fn find_unplaced_findings(
  files: List(File),
  texts texts: Texts,
) -> List(Finding) {
  find_package_findings(filter(files, is_unplaced(_, texts)), texts:)
}

/// The text of a value of `gleam.toml`, when it is a text.
pub fn get_text_value(value: Toml) -> Result(String, Nil) {
  case value {
    String(text) -> Ok(text)
    _ -> Error(Nil)
  }
}

/// A pattern that ends in `/**` needs one more name here, because Gleam
/// may not match the folder itself.
pub fn get_strict_pattern(pattern: String) -> String {
  case ends_with(pattern, "/**") {
    True -> pattern <> "/*"
    False -> pattern
  }
}

/// The first line of the file that holds the text in quotes, or line 1.
pub fn get_pattern_line(file: TextFile, text: String) -> Int {
  get_text(file)
  |> split("\n")
  |> index_map(create_numbered_line)
  |> find(has_quoted_text(_, text))
  |> result.map(get_line_number)
  |> unwrap(1)
}

fn create_numbered_line(text: String, index: Int) -> #(Int, String) {
  #(index + 1, text)
}

/// Whether the line holds the text as a TOML string: in double quotes,
/// where a backslash and a quote are escaped, or in single quotes, where
/// the text stands as it is.
fn has_quoted_text(line: #(Int, String), text: String) -> Bool {
  contains(line.1, "\"" <> format_toml_string(text) <> "\"")
  || contains(line.1, "'" <> text <> "'")
}

fn format_toml_string(text: String) -> String {
  text |> replace("\\", "\\\\") |> replace("\"", "\\\"")
}

fn get_line_number(line: #(Int, String)) -> Int {
  line.0
}

fn get_file_visibility(file: File, texts: Texts) -> Visibility {
  parse_package_hidden_modules(texts, path: get_path(file))
  |> get_visibility(get_module_name(file))
}

fn is_unplaced(file: File, texts: Texts) -> Bool {
  get_file_visibility(file, texts) == Unknown
}

fn get_file_config(file: File) -> String {
  get_package_config(get_path(file))
}

fn has_config(file: File, config: String) -> Bool {
  get_file_config(file) == config
}

/// One finding for the package of the first file, with the other files of
/// that package, then the findings of the files of the other packages.
fn find_package_findings(
  files: List(File),
  texts texts: Texts,
) -> List(Finding) {
  case files {
    [] -> []
    [first, ..rest] -> {
      let config = get_file_config(first)
      let #(package, others) = partition(rest, has_config(_, config))
      parse_config_hidden_modules(texts, config)
      |> create_unplaced_finding(
        first:,
        modules: map([first, ..package], get_module_name),
      )
      |> append(find_package_findings(others, texts:))
    }
  }
}

fn create_unplaced_finding(
  hidden: HiddenModules,
  first first: File,
  modules modules: List(String),
) -> List(Finding) {
  case hidden {
    MissingConfig(config:) -> [
      create_line_finding(
        first,
        line: 1,
        message: "the rule cannot tell whether "
          <> format_modules(modules)
          <> " hidden, because "
          <> config
          <> " is missing: add the gleam.toml of the package",
      ),
    ]
    UnreadableConfig(config:) -> [
      create_text_finding(
        config,
        line: 1,
        message: "the rule cannot read gleam.toml, so it cannot tell whether "
          <> format_modules(modules)
          <> " hidden: give the package a name, and write internal_modules as a list of texts",
      ),
    ]
    HiddenModules(config:, patterns:, place: _) -> [
      patterns
      |> filter(is_unsure_pattern(_, modules))
      |> create_pattern_finding(config, modules:),
    ]
  }
}

/// A pattern that the tool does not read, or that matches one of the
/// modules only loosely.
fn is_unsure_pattern(pattern: HiddenPattern, modules: List(String)) -> Bool {
  is_unread(pattern.expanded)
  || any(modules, is_loose_only(_, pattern.expanded))
}

fn is_loose_only(module: String, pattern: String) -> Bool {
  is_loose_match(pattern, module) && !is_surely_hidden(pattern, module)
}

fn create_pattern_finding(
  patterns: List(HiddenPattern),
  config: TextFile,
  modules modules: List(String),
) -> Finding {
  create_text_finding(
    config,
    line: patterns
      |> first
      |> result.map(get_written_line(_, config))
      |> unwrap(1),
    message: "the rule cannot tell whether "
      <> format_modules(modules)
      <> " hidden, because it does not read "
      <> format_patterns(patterns)
      <> " of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
  )
}

fn get_written_line(pattern: HiddenPattern, config: TextFile) -> Int {
  get_pattern_line(config, pattern.written)
}

/// The modules and the verb that agrees with them, as `shop/cart is` or
/// `shop/cart, shop/order are`.
fn format_modules(modules: List(String)) -> String {
  case modules {
    [one] -> one <> " is"
    _ -> join(modules, ", ") <> " are"
  }
}

fn format_patterns(patterns: List(HiddenPattern)) -> String {
  let quoted = map(patterns, format_written_pattern)
  case quoted {
    [one] -> "the pattern " <> one
    _ -> "the patterns " <> join(quoted, ", ")
  }
}

fn format_written_pattern(pattern: HiddenPattern) -> String {
  "\"" <> pattern.written <> "\""
}

fn get_expanded(pattern: HiddenPattern) -> String {
  pattern.expanded
}

fn parse_config_hidden_modules(texts: Texts, config: String) -> HiddenModules {
  case find(get_text_files(texts), has_text_path(_, config)) {
    Ok(file) -> file |> parse_config_patterns |> unwrap(UnreadableConfig(file))
    Error(Nil) -> MissingConfig(config)
  }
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

fn has_text_path(file: TextFile, path: String) -> Bool {
  get_text_path(file) == path
}

fn parse_config_patterns(file: TextFile) -> Result(HiddenModules, Nil) {
  use toml <- try(parse(get_text(file)) |> replace_error(Nil))
  use package <- try(get_string(toml, ["name"]) |> replace_error(Nil))
  get_internal_modules(toml, package:, config: file)
}

/// The hidden modules of the list `internal_modules`, or the default of
/// Gleam when the package has no list.
fn get_internal_modules(
  toml: Dict(String, Toml),
  package package: String,
  config config: TextFile,
) -> Result(HiddenModules, Nil) {
  case get_array(toml, ["internal_modules"]) {
    Ok(values) -> create_listed_modules(values, package:, config:)
    Error(WrongType(..)) -> Error(Nil)
    Error(NotFound(..)) ->
      Ok(HiddenModules(
        config:,
        patterns: map(
          ["$PACKAGE/internal", "$PACKAGE/internal/*"],
          create_hidden_pattern(_, package),
        ),
        place: "under " <> package <> "/internal/",
      ))
  }
}

fn create_listed_modules(
  values: List(Toml),
  package package: String,
  config config: TextFile,
) -> Result(HiddenModules, Nil) {
  case all(values, is_text_value) {
    True ->
      Ok(HiddenModules(
        config:,
        patterns: values
          |> filter_map(get_text_value)
          |> map(create_hidden_pattern(_, package)),
        place: "that internal_modules hides",
      ))
    False -> Error(Nil)
  }
}

fn create_hidden_pattern(written: String, package: String) -> HiddenPattern {
  HiddenPattern(written:, expanded: replace(written, "$PACKAGE", package))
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
