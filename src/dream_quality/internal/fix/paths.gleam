//// The path dependencies of the copy of a package. The copy is in another
//// folder, so a relative path there names no package, and manifest.toml
//// holds paths relative to the package even when gleam.toml has an
//// absolute one. In the copy only, each path of a dependency becomes the
//// absolute path of its real folder. The requirements of manifest.toml
//// repeat gleam.toml, so both get the same paths, and Gleam sees no change
//// of the dependencies.

import gleam/list.{any, fold, reverse}
import gleam/result.{map, try, unwrap}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, split, split_once,
  starts_with, trim, trim_start,
}

/// Which file the lines come from.
type Config {
  PackageConfig
  Manifest
}

/// The state of a pass over the lines of a file.
type Pass {
  Pass(config: Config, root: String, section: String, lines: List(String))
}

/// gleam.toml with the path of each dependency resolved from the absolute
/// path `root` of the package.
pub fn resolve_config_paths(text: String, root root: String) -> String {
  resolve_lines(
    text,
    Pass(config: PackageConfig, root:, section: "", lines: []),
  )
}

/// manifest.toml with the path of each requirement and of each local
/// package resolved from the absolute path `root` of the package.
pub fn resolve_manifest_paths(text: String, root root: String) -> String {
  resolve_lines(text, Pass(config: Manifest, root:, section: "", lines: []))
}

fn resolve_lines(text: String, pass: Pass) -> String {
  let done = fold(split(text, "\n"), pass, resolve_line)
  join(reverse(done.lines), "\n")
}

fn resolve_line(pass: Pass, line: String) -> Pass {
  let section = get_section(line, pass.section)
  let line = case is_dependency_line(pass.config, section:, line:) {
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

/// A line in a table of dependencies of gleam.toml, or a requirement or a
/// local package of manifest.toml.
fn is_dependency_line(
  config: Config,
  section section: String,
  line line: String,
) -> Bool {
  case config {
    PackageConfig -> is_dependency_section(section)
    Manifest ->
      section == "requirements" || contains(line, "source = \"local\"")
  }
}

fn is_dependency_section(section: String) -> Bool {
  any(
    ["dependencies", "dev-dependencies", "dev_dependencies"],
    is_section_or_table_in(section, _),
  )
}

/// The section, or a table in it, such as `dependencies.money`.
fn is_section_or_table_in(section: String, name: String) -> Bool {
  section == name || starts_with(section, name <> ".")
}

/// The path of an inline table, as `{ path = "../money" }`, or of a line of
/// its own in a table, as `path = "../money"`. The `{` or `,` before it
/// keeps a key such as `filepath = "1.0.0"` out.
fn resolve_path_value(line: String, root: String) -> String {
  case starts_with(trim_start(line), "path = \"") {
    True -> resolve_after(line, marker: "path = \"", root:)
    False ->
      line
      |> resolve_after(marker: "{ path = \"", root:)
      |> resolve_after(marker: ", path = \"", root:)
  }
}

fn resolve_after(
  line: String,
  marker marker: String,
  root root: String,
) -> String {
  {
    use #(before, after) <- try(split_once(line, marker))
    use #(path, rest) <- map(split_once(after, "\""))
    before <> marker <> get_absolute_path(path, root) <> "\"" <> rest
  }
  |> unwrap(line)
}

fn get_absolute_path(path: String, root: String) -> String {
  case starts_with(path, "/") {
    True -> path
    False -> root <> "/" <> path
  }
}
