//// The path dependencies of the copy of a package. The copy is in another
//// folder, so a relative path there names no package, and manifest.toml
//// holds paths relative to the package even when gleam.toml has an
//// absolute one. In the copy only, each path of a local dependency becomes
//// the absolute path of its real folder. The requirements of manifest.toml
//// repeat gleam.toml, so both get the same paths, and Gleam sees no change
//// of the dependencies.
////
//// TOML has many spellings of one value, so `tom` decides which lines hold
//// a local dependency: a dependency with a `path` and no `git`. A `path` of
//// a Git dependency is a folder inside the repository, and it stays as it
//// is. Only the text of the path value changes, so the rest of each line
//// keeps its spelling.

import dream_quality/internal/files/root_paths.{join_root}
import gleam/dict.{type Dict, keys}
import gleam/list.{append, fold, reverse}
import gleam/result.{is_ok, map, try, unwrap}
import gleam/string.{
  drop_end, drop_start, ends_with, join, last, split, split_once, starts_with,
  trim,
}
import tom.{type Toml, get, get_string, parse}

/// Which file the lines come from.
type Config {
  PackageConfig
  Manifest
}

/// The state of a pass over the lines of a file: the parsed file, the
/// table of the line, and the lines so far, last first.
type Pass {
  Pass(
    config: Config,
    root: String,
    document: Dict(String, Toml),
    section: String,
    lines: List(String),
  )
}

/// A line cut around the value of its key `path`: the text before the
/// value, the quote, the value, and the text after the closing quote.
type PathValue {
  PathValue(before: String, quote: String, value: String, after: String)
}

/// gleam.toml with the path of each local dependency resolved from the
/// absolute path `root` of the package.
pub fn resolve_config_paths(text: String, root root: String) -> String {
  resolve_lines(text, config: PackageConfig, root:)
}

/// manifest.toml with the path of each local requirement and of each local
/// package resolved from the absolute path `root` of the package.
pub fn resolve_manifest_paths(text: String, root root: String) -> String {
  resolve_lines(text, config: Manifest, root:)
}

/// A file that does not parse stays as it is: Gleam cannot build it
/// either, and the run says so.
fn resolve_lines(
  text: String,
  config config: Config,
  root root: String,
) -> String {
  parse(text)
  |> map(resolve_parsed_lines(text, config:, root:, document: _))
  |> unwrap(text)
}

fn resolve_parsed_lines(
  text: String,
  config config: Config,
  root root: String,
  document document: Dict(String, Toml),
) -> String {
  let start = Pass(config:, root:, document:, section: "", lines: [])
  let done = fold(split(text, "\n"), start, resolve_line)
  join(reverse(done.lines), "\n")
}

fn resolve_line(pass: Pass, line: String) -> Pass {
  let section = get_section(line, pass.section)
  let line = case is_local_line(Pass(..pass, section:), line) {
    True -> resolve_path_value(line, pass.root)
    False -> line
  }
  Pass(..pass, section:, lines: [line, ..pass.lines])
}

/// The name of the table that a header line opens, such as `dependencies`
/// for `[dependencies]`. Other lines keep the table of the lines before.
fn get_section(line: String, section: String) -> String {
  let text = trim(line)
  case is_header(text) {
    True -> text |> drop_start(1) |> drop_end(1) |> trim
    False -> section
  }
}

fn is_header(text: String) -> Bool {
  starts_with(text, "[") && ends_with(text, "]")
}

/// A line that names the path of a local dependency.
fn is_local_line(pass: Pass, line: String) -> Bool {
  case pass.config {
    PackageConfig -> is_local_config_line(pass, line)
    Manifest -> is_local_manifest_line(pass.section, line)
  }
}

/// In gleam.toml, a line of a table of dependencies with an inline table,
/// as `money = { path = "../money" }`, or the `path` line of a table of
/// its own, as `[dependencies.money]`.
fn is_local_config_line(pass: Pass, line: String) -> Bool {
  case get_dependency_table(pass.section) {
    Ok(#(_section, "")) -> is_local_inline(line)
    Ok(#(section, name)) -> is_local_table(pass.document, section:, name:)
    Error(Nil) -> False
  }
}

/// The table of dependencies of the section, and the name of the
/// dependency when the section is the table of one, as
/// `dependencies.money`.
fn get_dependency_table(section: String) -> Result(#(String, String), Nil) {
  case split_once(section, ".") {
    Ok(#(table, name)) -> get_named_table(table, name)
    Error(Nil) -> get_named_table(section, "")
  }
}

fn get_named_table(
  table: String,
  name: String,
) -> Result(#(String, String), Nil) {
  case table {
    "dependencies" | "dev-dependencies" | "dev_dependencies" ->
      Ok(#(table, name))
    _ -> Error(Nil)
  }
}

/// The line, parsed alone, is a dependency with a path and no Git
/// repository.
fn is_local_inline(line: String) -> Bool {
  parse(line)
  |> map(has_local_entry)
  |> unwrap(False)
}

/// One entry, as a line of a table holds.
fn has_local_entry(document: Dict(String, Toml)) -> Bool {
  case keys(document) {
    [name] -> is_local_dependency(document, [name])
    _ -> False
  }
}

fn is_local_table(
  document: Dict(String, Toml),
  section section: String,
  name name: String,
) -> Bool {
  is_local_dependency(document, [section, name])
}

/// The table at the key path has a `path` and no `git`.
fn is_local_dependency(
  document: Dict(String, Toml),
  key: List(String),
) -> Bool {
  is_ok(get_string(document, append_key(key, "path")))
  && !is_ok(get(document, append_key(key, "git")))
}

fn append_key(key: List(String), last: String) -> List(String) {
  append(key, [last])
}

/// In manifest.toml, a line of `[requirements]` with a local path, or a
/// line of `packages` with the source `local`. Gleam writes each one on a
/// line of its own.
fn is_local_manifest_line(section: String, line: String) -> Bool {
  case section {
    "requirements" -> is_local_inline(line)
    _ -> is_local_package(line)
  }
}

/// A package of the list, parsed as the value of a key of its own.
fn is_local_package(line: String) -> Bool {
  let text = trim(line)
  let value = case ends_with(text, ",") {
    True -> drop_end(text, 1)
    False -> text
  }
  parse("package = " <> value)
  |> map(is_local_source)
  |> unwrap(False)
}

fn is_local_source(document: Dict(String, Toml)) -> Bool {
  get_string(document, ["package", "source"]) == Ok("local")
}

/// The line with the value of its key `path` made absolute. The key can
/// have spaces around its `=`, and its value can be in `"` or `'`.
fn resolve_path_value(line: String, root: String) -> String {
  case find_path_value(line, before: "") {
    Ok(PathValue(before:, quote:, value:, after:)) ->
      before <> quote <> get_absolute_path(value, root) <> quote <> after
    Error(Nil) -> line
  }
}

/// The first `path` that is a whole key, with `=` and a quoted value after
/// it. A word such as `filepath` is not the key.
fn find_path_value(
  rest: String,
  before before: String,
) -> Result(PathValue, Nil) {
  use #(head, tail) <- try(split_once(rest, "path"))
  let start = before <> head <> "path"
  case is_key_start(head), get_quoted_value(tail, start) {
    True, Ok(found) -> Ok(found)
    _, _ -> find_path_value(tail, before: start)
  }
}

/// The text before a key ends where a key can start.
fn is_key_start(head: String) -> Bool {
  case last(head) {
    Ok(" ") | Ok("\t") | Ok("{") | Ok(",") | Error(Nil) -> True
    _ -> False
  }
}

fn get_quoted_value(tail: String, start: String) -> Result(PathValue, Nil) {
  case get_quoted(tail, start:, quote: "\"") {
    Ok(found) -> Ok(found)
    Error(Nil) -> get_quoted(tail, start:, quote: "'")
  }
}

/// The value in this quote, when only `=` and spaces are before it.
fn get_quoted(
  tail: String,
  start start: String,
  quote quote: String,
) -> Result(PathValue, Nil) {
  use #(prefix, rest) <- try(split_once(tail, quote))
  use #(value, after) <- try(split_once(rest, quote))
  case trim(prefix) == "=" {
    True -> Ok(PathValue(before: start <> prefix, quote:, value:, after:))
    False -> Error(Nil)
  }
}

fn get_absolute_path(path: String, root: String) -> String {
  case starts_with(path, "/") {
    True -> path
    False -> join_root(root, path)
  }
}
