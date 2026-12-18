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
import dream_quality/internal/system/failure.{
  type Failure, get_toml_array, parse_toml,
}
import gleam/dict.{type Dict}
import gleam/list.{any, append, fold, reverse}
import gleam/option.{unwrap}
import gleam/result.{is_ok, map, try}
import gleam/string.{
  drop_end, drop_start, ends_with, join, last, replace, split, split_once,
  starts_with, trim,
}
import tom.{type Toml, as_table, get, get_string}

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
    packages: List(Toml),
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
/// absolute path `root` of the package. A text that does not parse gives
/// the failure, with the gleam.toml of the package.
pub fn resolve_config_paths(
  text: String,
  root root: String,
) -> Result(String, Failure) {
  resolve_lines(text, config: PackageConfig, root:)
}

/// manifest.toml with the path of each local requirement and of each local
/// package resolved from the absolute path `root` of the package. A text
/// that does not parse, or whose `packages` is not a list, gives the
/// failure, with the manifest.toml of the package.
pub fn resolve_manifest_paths(
  text: String,
  root root: String,
) -> Result(String, Failure) {
  resolve_lines(text, config: Manifest, root:)
}

fn resolve_lines(
  text: String,
  config config: Config,
  root root: String,
) -> Result(String, Failure) {
  let path = join_root(root, get_file_name(config))
  use document <- try(parse_toml(text, path:))
  use packages <- try(load_packages(document, config:, path:))
  Ok(resolve_parsed_lines(text, config:, root:, document:, packages:))
}

fn get_file_name(config: Config) -> String {
  case config {
    PackageConfig -> "gleam.toml"
    Manifest -> "manifest.toml"
  }
}

/// The packages of manifest.toml. gleam.toml has none. A manifest with no
/// `packages` has no package.
fn load_packages(
  document: Dict(String, Toml),
  config config: Config,
  path path: String,
) -> Result(List(Toml), Failure) {
  case config {
    PackageConfig -> Ok([])
    Manifest ->
      get_toml_array(document, key: ["packages"], path:)
      |> map(unwrap(_, []))
  }
}

fn resolve_parsed_lines(
  text: String,
  config config: Config,
  root root: String,
  document document: Dict(String, Toml),
  packages packages: List(Toml),
) -> String {
  let start = Pass(config:, root:, document:, packages:, section: "", lines: [])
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
    Manifest -> is_local_manifest_line(pass, line)
  }
}

/// In gleam.toml, a line of a table of dependencies with an inline table,
/// as `money = { path = "../money" }`, or the `path` line of a table of
/// its own, as `[dependencies.money]`.
fn is_local_config_line(pass: Pass, line: String) -> Bool {
  case get_dependency_table(pass.section) {
    Ok(#(section, "")) -> is_local_key(pass.document, section:, line:)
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

/// The key of the line names a dependency of the table, in the parsed
/// file, with a path and no Git repository. A line with no `=` holds no
/// key. A dotted key, as `money.path`, names the dependency with its
/// first part.
fn is_local_key(
  document: Dict(String, Toml),
  section section: String,
  line line: String,
) -> Bool {
  case split_once(line, "=") {
    Ok(#(key, _value)) ->
      is_local_dependency(document, [section, get_key_name(key)])
    Error(Nil) -> False
  }
}

/// The first part of a key, with no space and no quote around it.
fn get_key_name(key: String) -> String {
  let text = trim(key)
  case split_once(text, ".") {
    Ok(#(first, _rest)) -> drop_quotes(trim(first))
    Error(Nil) -> drop_quotes(text)
  }
}

fn drop_quotes(name: String) -> String {
  name |> replace("\"", "") |> replace("'", "")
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
/// line of `packages` that names a package with the source `local`. Gleam
/// writes each one on a line of its own, with the name first.
fn is_local_manifest_line(pass: Pass, line: String) -> Bool {
  case pass.section {
    "requirements" ->
      is_local_key(pass.document, section: "requirements", line:)
    _ -> is_local_package_line(pass.packages, line)
  }
}

fn is_local_package_line(packages: List(Toml), line: String) -> Bool {
  case get_package_name(line) {
    Ok(name) -> any(packages, is_local_package(_, name))
    Error(Nil) -> False
  }
}

/// The name in a line such as `{ name = "coin", ... }`.
fn get_package_name(line: String) -> Result(String, Nil) {
  use #(_before, rest) <- try(split_once(line, "name = \""))
  use #(name, _after) <- try(split_once(rest, "\""))
  Ok(name)
}

/// The package of the list has the name and the source `local`.
fn is_local_package(package: Toml, name: String) -> Bool {
  as_table(package) |> map(is_local_named(_, name)) == Ok(True)
}

fn is_local_named(table: Dict(String, Toml), name: String) -> Bool {
  get_string(table, ["name"]) == Ok(name)
  && get_string(table, ["source"]) == Ok("local")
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

/// The text before a key ends where a key can start. A dot starts the
/// last part of a dotted key, as `money.path`.
fn is_key_start(head: String) -> Bool {
  case last(head) {
    Ok(" ") | Ok("\t") | Ok("{") | Ok(",") | Ok(".") | Error(Nil) -> True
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
