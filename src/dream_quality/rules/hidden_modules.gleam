//// An optional rule about the modules that `gleam.toml` hides. No rule is
//// on until a team adds it to its standards.

import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_finding, get_paths, get_text, get_text_files,
  get_text_path,
}
import dream_quality/internal/files/glob.{is_match}
import dream_quality/internal/hidden/visibility.{get_strict_pattern}
import dream_quality/internal/syntax/toml_strings.{format_parse_error}
import dream_quality/internal/system/failure.{
  type Failure, format_failure, get_toml_array, require_toml_text,
}
import gleam/dict.{type Dict, from_list}
import gleam/list.{
  any, filter, filter_map, find, flat_map, index_map, map, try_map,
}
import gleam/option
import gleam/result.{map as map_result, try, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, replace, split, starts_with,
}
import tom.{type ParseError, type Toml, parse}

/// One pattern of the line `internal_modules`, with the line of the file
/// that holds it.
type HiddenPattern {
  HiddenPattern(pattern: String, line: Int)
}

/// The signs of a pattern that the rule does not read. A pattern with one
/// of them gets no report.
const unread_signs = ["?", "[", "{", "\\", "!"]

/// Makes the rule `Modules.HiddenOutsideInternal`: a pattern of the line
/// `internal_modules` in `gleam.toml` hides a module in `src` that is not
/// under `<package>/internal/`.
///
/// Returns the rule. It has no setting. It reads `gleam.toml` and the paths
/// of the package. Without the line, Gleam hides `<package>/internal` and
/// the modules under it, so a package with no line gets no report. A `*`
/// matches only inside one name, and `**` any number of folders. Gleam can
/// match more with a `*`, so a module that the rule names is always hidden.
/// A pattern with `?`, `[`, `{`, `\` or `!` gets no report.
///
/// The folder `internal` in its name and its message is the fact that this
/// rule states, not a reading of `gleam.toml`. A team that keeps its hidden
/// modules in another folder does not add this rule: the other rules that
/// care whether a module is hidden read `internal_modules`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/hidden_outside_internal.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/hidden_modules.{no_hidden_outside_internal}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team that keeps hidden code under internal/.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_hidden_outside_internal())
/// }
/// ```
pub fn no_hidden_outside_internal() -> Rule {
  create_rule(
    name: "Modules.HiddenOutsideInternal",
    description: "Only the modules under <package>/internal/ are hidden.",
    check: OnTexts(paths: ["gleam.toml"], find: find_hidden_modules),
  )
}

fn find_hidden_modules(texts: Texts, _settings: Settings) -> List(Finding) {
  let modules = filter_map(get_paths(texts), get_source_module)
  flat_map(get_text_files(texts), find_file_problems(_, modules))
}

/// The module name of a path in `src`, as `shop/cart` for
/// `src/shop/cart.gleam`.
/// Whether the path is a Gleam file in `src`.
fn is_source_file(path: String) -> Bool {
  starts_with(path, "src/") && ends_with(path, ".gleam")
}

fn get_source_module(path: String) -> Result(String, Nil) {
  case is_source_file(path) {
    True -> Ok(path |> drop_start(4) |> drop_end(6))
    False -> Error(Nil)
  }
}

fn find_file_problems(file: TextFile, modules: List(String)) -> List(Finding) {
  case parse(get_text(file)) {
    Ok(toml) -> find_config_problems(file, toml, modules:)
    Error(error) -> [create_unreadable_finding(file, error)]
  }
}

fn find_config_problems(
  file: TextFile,
  toml: Dict(String, Toml),
  modules modules: List(String),
) -> List(Finding) {
  case get_hidden_config(toml, path: get_text_path(file)) {
    Ok(#(package, texts)) ->
      map(texts, create_hidden_pattern(file, _, package:))
      |> filter(is_readable)
      |> flat_map(create_pattern_findings(file, _, package:, modules:))
    Error(failure) -> [create_failure_finding(file, failure)]
  }
}

/// The name of the package and the patterns of `internal_modules`. A
/// file with no `internal_modules` hides no module by a line. A missing
/// name, or a value of another type, is a failure that names the key.
fn get_hidden_config(
  toml: Dict(String, Toml),
  path path: String,
) -> Result(#(String, List(String)), Failure) {
  use package <- try(require_toml_text(toml, key: ["name"], path:))
  use items <- try(get_toml_array(toml, key: ["internal_modules"], path:))
  use texts <- try(try_map(option.unwrap(items, []), get_pattern_text(_, path)))
  Ok(#(package, texts))
}

/// One pattern of the list, read as the value of `internal_modules`, so a
/// value of another type names that key.
fn get_pattern_text(item: Toml, path: String) -> Result(String, Failure) {
  from_list([#("internal_modules", item)])
  |> require_toml_text(key: ["internal_modules"], path:)
}

fn create_hidden_pattern(
  file: TextFile,
  text: String,
  package package: String,
) -> HiddenPattern {
  HiddenPattern(
    pattern: replace(text, "$PACKAGE", package),
    line: get_pattern_line(file, text),
  )
}

/// The first line of the file that holds the pattern in quotes, or line 1.
fn get_pattern_line(file: TextFile, text: String) -> Int {
  get_text(file)
  |> split("\n")
  |> index_map(create_numbered_line)
  |> find(has_quoted_text(_, text))
  |> map_result(get_line_number)
  |> unwrap(1)
}

fn create_numbered_line(text: String, index: Int) -> #(Int, String) {
  #(index + 1, text)
}

fn has_quoted_text(line: #(Int, String), text: String) -> Bool {
  contains(line.1, "\"" <> text <> "\"") || contains(line.1, "'" <> text <> "'")
}

fn get_line_number(line: #(Int, String)) -> Int {
  line.0
}

fn is_readable(pattern: HiddenPattern) -> Bool {
  !any(unread_signs, contains(pattern.pattern, _))
}

fn create_pattern_findings(
  file: TextFile,
  pattern: HiddenPattern,
  package package: String,
  modules modules: List(String),
) -> List(Finding) {
  let strict = get_strict_pattern(pattern.pattern)
  modules
  |> filter(is_match(strict, _))
  |> filter(is_outside_internal(_, package))
  |> map(create_finding(file, pattern, module: _, package:))
}

fn is_outside_internal(module: String, package: String) -> Bool {
  module != package <> "/internal"
  && !starts_with(module, package <> "/internal/")
}

fn create_finding(
  file: TextFile,
  pattern: HiddenPattern,
  module module: String,
  package package: String,
) -> Finding {
  create_text_finding(
    file,
    line: pattern.line,
    message: "the pattern \""
      <> pattern.pattern
      <> "\" of internal_modules hides "
      <> module
      <> ", which is not under "
      <> package
      <> "/internal/: move the module under "
      <> package
      <> "/internal/, and remove the pattern",
  )
}

fn create_failure_finding(file: TextFile, failure: Failure) -> Finding {
  create_text_finding(
    file,
    line: 1,
    message: "the rule cannot read gleam.toml, so it cannot check it: "
      <> format_failure(failure),
  )
}

fn create_unreadable_finding(file: TextFile, error: ParseError) -> Finding {
  create_text_finding(
    file,
    line: 1,
    message: "the rule cannot read gleam.toml, so it cannot check it: "
      <> format_parse_error(error),
  )
}
