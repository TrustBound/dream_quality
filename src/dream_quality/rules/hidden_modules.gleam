//// An optional rule about the modules that `gleam.toml` hides. No rule is
//// on until a team adds it to its standards.

import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_finding, get_paths, get_text, get_text_files,
}
import dream_quality/internal/files/glob.{is_match}
import gleam/dict.{type Dict}
import gleam/list.{any, filter, filter_map, find, flat_map, index_map, map}
import gleam/result.{map as map_result, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, replace, split, starts_with,
}
import tom.{
  type ParseError, type Toml, KeyAlreadyInUse, String, Unexpected, get_array,
  get_string, parse,
}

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
  let package = get_string(toml, ["name"]) |> unwrap("")
  get_patterns(file, toml, package:)
  |> filter(is_readable)
  |> flat_map(create_pattern_findings(file, _, package:, modules:))
}

/// The patterns of the line, with `$PACKAGE` replaced by the name of the
/// package, and the line of each one.
fn get_patterns(
  file: TextFile,
  toml: Dict(String, Toml),
  package package: String,
) -> List(HiddenPattern) {
  get_array(toml, ["internal_modules"])
  |> unwrap([])
  |> filter_map(get_pattern_text)
  |> map(create_hidden_pattern(file, _, package:))
}

fn get_pattern_text(value: Toml) -> Result(String, Nil) {
  case value {
    String(text) -> Ok(text)
    _ -> Error(Nil)
  }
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

/// A pattern that ends in `/**` needs one more name here. Gleam may not
/// match the folder itself, so the rule does not count it.
fn get_strict_pattern(pattern: String) -> String {
  case ends_with(pattern, "/**") {
    True -> pattern <> "/*"
    False -> pattern
  }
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

fn create_unreadable_finding(file: TextFile, error: ParseError) -> Finding {
  create_text_finding(
    file,
    line: 1,
    message: "the rule cannot read gleam.toml, so it cannot check it: "
      <> format_parse_error(error),
  )
}

fn format_parse_error(error: ParseError) -> String {
  case error {
    Unexpected(got:, expected:) ->
      "found " <> got <> " where " <> expected <> " must be"
    KeyAlreadyInUse(key:) ->
      "the key " <> join(key, ".") <> " is there two times"
  }
}
