//// Optional rules about the packages that a package depends on, read from
//// its `gleam.toml`. The levels and the lists come from the team, so the
//// rules hold no package names of their own. No rule is on until a team
//// adds it to its standards.

import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts,
  type TextsSetting, OnTexts, create_rule, create_text_finding,
  create_texts_setting, get_text, get_text_files, get_text_path, get_texts,
  set_ordered, set_release_check, set_texts,
}
import dream_quality/internal/syntax/toml_strings.{
  format_parse_error, get_string_lines,
}
import dream_quality/internal/system/failure.{
  type Failure, format_failure, get_toml_table, require_toml_text,
}
import gleam/dict.{type Dict, keys}
import gleam/int.{to_string}
import gleam/list.{
  all, any, append, contains, filter, filter_map, find, flat_map, flatten,
  index_map, length, map_fold, sort, try_map,
}
import gleam/option.{type Option, None, Some}
import gleam/pair.{new, second}
import gleam/result.{is_ok, map_error, or, try, unwrap}
import gleam/string.{
  compare, drop_end, drop_start, ends_with, join, split, split_once, starts_with,
  to_graphemes, trim,
}
import tom.{type Toml, get, get_string, parse}

/// What the rules read in `gleam.toml`: the name of the package, the
/// names of its dependencies, and the names of its development
/// dependencies.
/// The tables of `gleam.toml` that hold dependencies.
const dependency_tables = [
  "dependencies",
  "dev-dependencies",
  "dev_dependencies",
]

type Config {
  Config(name: String, dependencies: List(String), development: List(String))
}

/// One line of `gleam.toml`, trimmed, with the table that it is in and its
/// number.
/// One dependency: the table that holds it, and its name.
type Dependency {
  Dependency(table: String, name: String)
}

type ConfigLine {
  ConfigLine(table: String, text: String, number: Int)
}

/// Makes the rule `Imports.DependencyLevels`: a package depends only on
/// packages at a lower level. These are the packages under `[dependencies]`
/// in `gleam.toml`. The development dependencies have no level, because they
/// never reach a user.
///
/// Returns the rule with the setting `levels`: the levels from the lowest,
/// each a list of package names. The rule reports a dependency at the same
/// level as the package or above it. A package that is on no level, such as
/// an app, gets no report, and neither does a dependency that is on no
/// level. A name on two levels is at the lower one.
///
/// ### Levels and lists of a team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/levels.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_command_line}
/// import dream_quality/rules/imports.{
///   dependency_levels, forbidden_development_dependencies,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// pub fn main() -> Nil {
///   run_command_line(get_shop_standards())
/// }
///
/// /// The packages of a shop, from the lowest level. A package depends
/// /// only on packages at a lower level. The money package must not use the
/// /// checks of the shop for its own tests.
/// pub fn get_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     dependency_levels(from_lowest: [
///       ["shop_money"],
///       ["shop_cart", "shop_tax"],
///       ["shop_web"],
///     ]),
///   )
///   |> add_rule(
///     forbidden_development_dependencies(for_packages: [
///       #("shop_money", ["shop_checks"]),
///     ]),
///   )
/// }
/// ```
pub fn dependency_levels(from_lowest levels: List(List(String))) -> Rule {
  create_rule(
    name: "Imports.DependencyLevels",
    description: "Each package under `[dependencies]` is at a lower level than the package.",
    check: OnTexts(paths: ["gleam.toml"], find: find_level_problems),
  )
  |> set_texts(levels_setting(), list.map(levels, join(_, ", ")))
}

/// Makes the rule `Imports.ForbiddenDevelopmentDependencies`: no development
/// dependency of a package is one that `forbidden` forbids for it. These are the
/// packages under `[dev-dependencies]` or `[dev_dependencies]` in
/// `gleam.toml`.
///
/// Returns the rule with the setting `forbidden`: for each package, the
/// names that it must not have as a development dependency. A package that
/// is not on the list gets no report.
///
/// ### Levels and lists of a team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/levels.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_command_line}
/// import dream_quality/rules/imports.{
///   dependency_levels, forbidden_development_dependencies,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// pub fn main() -> Nil {
///   run_command_line(get_shop_standards())
/// }
///
/// /// The packages of a shop, from the lowest level. A package depends
/// /// only on packages at a lower level. The money package must not use the
/// /// checks of the shop for its own tests.
/// pub fn get_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     dependency_levels(from_lowest: [
///       ["shop_money"],
///       ["shop_cart", "shop_tax"],
///       ["shop_web"],
///     ]),
///   )
///   |> add_rule(
///     forbidden_development_dependencies(for_packages: [
///       #("shop_money", ["shop_checks"]),
///     ]),
///   )
/// }
/// ```
pub fn forbidden_development_dependencies(
  for_packages packages: List(#(String, List(String))),
) -> Rule {
  create_rule(
    name: "Imports.ForbiddenDevelopmentDependencies",
    description: "No development dependency of a package is one that `forbidden` forbids for it.",
    check: OnTexts(paths: ["gleam.toml"], find: find_forbidden_problems),
  )
  |> set_texts(forbidden_setting(), list.map(packages, format_forbidden_entry))
}

/// Makes the rule `Imports.NoPathDependency`: a dependency in `gleam.toml`
/// has a `path`. A package on Hex depends only on Hex packages, also for
/// its tests. The rule reads `[dependencies]`, `[dev-dependencies]` and
/// `[dev_dependencies]`.
///
/// Returns the rule. It has no setting. Turn it on only for a package that
/// you publish: an application can use a path dependency.
///
/// ### Rules for a package on Hex <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/dependencies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/imports.{
///   allowed_dependencies, no_git_dependencies, no_path_dependencies,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a package that a shop publishes on Hex, with the
/// /// packages that it can use.
/// pub fn get_hex_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_path_dependencies())
///   |> add_rule(no_git_dependencies())
///   |> add_rule(
///     allowed_dependencies(["gleam_stdlib", "shop_money", "dream_test"]),
///   )
/// }
/// ```
pub fn no_path_dependencies() -> Rule {
  create_rule(
    name: "Imports.NoPathDependency",
    description: "A package on Hex has no dependency with a path.",
    check: OnTexts(paths: ["gleam.toml"], find: find_path_problems),
  )
}

/// Makes the rule `Imports.NoGitDependency`: a dependency in `gleam.toml`
/// has a `git` address. It reads the same tables as
/// `Imports.NoPathDependency`. On a `release/` branch, or a pull request
/// into one, a Git dependency may name a complete commit ID in `ref`.
/// Pass the target branch to `--base` together with `--pull-request`.
/// A tag, abbreviated ID or branch name does not pin a commit.
///
/// Returns the rule. It has no setting.
///
/// ### Rules for a package on Hex <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/dependencies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/imports.{
///   allowed_dependencies, no_git_dependencies, no_path_dependencies,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a package that a shop publishes on Hex, with the
/// /// packages that it can use.
/// pub fn get_hex_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_path_dependencies())
///   |> add_rule(no_git_dependencies())
///   |> add_rule(
///     allowed_dependencies(["gleam_stdlib", "shop_money", "dream_test"]),
///   )
/// }
/// ```
pub fn no_git_dependencies() -> Rule {
  create_rule(
    name: "Imports.NoGitDependency",
    description: "Only a release branch can use a Git dependency, pinned to a full commit ID.",
    check: OnTexts(paths: ["gleam.toml"], find: find_git_problems),
  )
  |> set_release_check(OnTexts(paths: ["gleam.toml"], find: find_pin_problems))
}

/// Makes the rule `Imports.AllowedDependencies`: a dependency in
/// `gleam.toml`, also for development, that is not on the list of the
/// team.
///
/// Returns the rule with the setting `allowed`: the names of the packages
/// that the package can use.
///
/// ### Rules for a package on Hex <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/dependencies.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/imports.{
///   allowed_dependencies, no_git_dependencies, no_path_dependencies,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a package that a shop publishes on Hex, with the
/// /// packages that it can use.
/// pub fn get_hex_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_path_dependencies())
///   |> add_rule(no_git_dependencies())
///   |> add_rule(
///     allowed_dependencies(["gleam_stdlib", "shop_money", "dream_test"]),
///   )
/// }
/// ```
pub fn allowed_dependencies(allowed: List(String)) -> Rule {
  create_rule(
    name: "Imports.AllowedDependencies",
    description: "A package uses only the packages on the list of the team.",
    check: OnTexts(paths: ["gleam.toml"], find: find_unallowed_problems),
  )
  |> set_texts(allowed_setting(), allowed)
}

fn levels_setting() -> TextsSetting {
  create_texts_setting(
    name: "levels",
    description: "The package names of each level, from the lowest.",
    default: [],
  )
  |> set_ordered
}

fn allowed_setting() -> TextsSetting {
  create_texts_setting(
    name: "allowed",
    description: "The names of the packages that the package can use.",
    default: [],
  )
}

fn find_path_problems(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_source_problems(_, key: "path"))
}

fn find_git_problems(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_source_problems(_, key: "git"))
}

fn find_pin_problems(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_unpinned_dependencies)
}

fn find_unpinned_dependencies(file: TextFile) -> List(Finding) {
  case get_file_dependencies(file) {
    Error(finding) -> [finding]
    Ok(#(toml, dependencies)) ->
      dependencies
      |> filter(has_source_key(_, toml:, key: "git"))
      |> filter(is_unpinned(_, toml))
      |> list.map(create_pin_finding(file, _))
  }
}

fn is_unpinned(dependency: Dependency, toml: Dict(String, Toml)) -> Bool {
  let path = [dependency.table, dependency.name]
  let address = get_string(toml, append(path, ["git"])) |> unwrap("")
  let ref = get_string(toml, append(path, ["ref"])) |> unwrap("")
  trim(address) == "" || !is_commit_id(ref)
}

/// Git writes SHA-1 and SHA-256 object IDs in hexadecimal. The all-zero
/// value denotes a missing object, never a commit.
fn is_commit_id(ref: String) -> Bool {
  let digits = to_graphemes(ref)
  contains([40, 64], length(digits)) && is_object_name(digits)
}

fn is_object_name(digits: List(String)) -> Bool {
  all(digits, is_hex_digit) && any(digits, is_nonzero_digit)
}

fn is_hex_digit(digit: String) -> Bool {
  string.contains("0123456789abcdefABCDEF", digit)
}

fn is_nonzero_digit(digit: String) -> Bool {
  digit != "0"
}

fn create_pin_finding(file: TextFile, dependency: Dependency) -> Finding {
  create_text_finding(
    file,
    line: get_dependency_line(file, dependency),
    message: dependency.name
      <> " in ["
      <> dependency.table
      <> "] needs a Git address and a full commit ID in ref on a release branch, or a version from Hex",
  )
}

/// The dependencies of the file whose value has the key, such as `path`.
fn find_source_problems(file: TextFile, key key: String) -> List(Finding) {
  case get_file_dependencies(file) {
    Error(finding) -> [finding]
    Ok(#(toml, dependencies)) ->
      dependencies
      |> filter(has_source_key(_, toml:, key:))
      |> list.map(create_source_finding(file:, key:, dependency: _))
  }
}

fn has_source_key(
  dependency: Dependency,
  toml toml: Dict(String, Toml),
  key key: String,
) -> Bool {
  get(toml, [dependency.table, dependency.name, key])
  |> is_ok
}

fn create_source_finding(
  file file: TextFile,
  key key: String,
  dependency dependency: Dependency,
) -> Finding {
  create_text_finding(
    file,
    line: get_dependency_line(file, dependency),
    message: dependency.name
      <> " in ["
      <> dependency.table
      <> "] has "
      <> get_source_words(key)
      <> ": a package on Hex depends only on Hex packages, so depend on a version from Hex",
  )
}

fn get_source_words(key: String) -> String {
  case key {
    "git" -> "a Git address"
    _ -> "a path"
  }
}

fn find_unallowed_problems(texts: Texts, settings: Settings) -> List(Finding) {
  let allowed = get_texts(settings, allowed_setting())
  flat_map(get_text_files(texts), find_unallowed_in_file(_, allowed))
}

fn find_unallowed_in_file(
  file: TextFile,
  allowed: List(String),
) -> List(Finding) {
  case get_file_dependencies(file) {
    Error(finding) -> [finding]
    Ok(#(_toml, dependencies)) ->
      dependencies
      |> filter(is_unallowed(_, allowed))
      |> list.map(create_unallowed_finding(file:, dependency: _))
  }
}

fn is_unallowed(dependency: Dependency, allowed: List(String)) -> Bool {
  !contains(allowed, dependency.name)
}

fn create_unallowed_finding(
  file file: TextFile,
  dependency dependency: Dependency,
) -> Finding {
  create_text_finding(
    file,
    line: get_dependency_line(file, dependency),
    message: dependency.name
      <> " in ["
      <> dependency.table
      <> "] is not on the list of allowed dependencies: remove it, or add it to the list of the rule",
  )
}

/// The parsed file and each of its dependencies, or a finding at line 1
/// that says why the rule cannot read them.
fn get_file_dependencies(
  file: TextFile,
) -> Result(#(Dict(String, Toml), List(Dependency)), Finding) {
  use toml <- try(parse_toml(file))
  get_all_dependencies(toml, path: get_text_path(file))
  |> result.map(create_file_dependencies(toml, _))
  |> map_error(create_failure_finding(file, _))
}

fn create_file_dependencies(
  toml: Dict(String, Toml),
  dependencies: List(Dependency),
) -> #(Dict(String, Toml), List(Dependency)) {
  #(toml, dependencies)
}

/// Each dependency of the file, from `[dependencies]`, then from the two
/// tables of development dependencies.
fn get_all_dependencies(
  toml: Dict(String, Toml),
  path path: String,
) -> Result(List(Dependency), Failure) {
  try_map(dependency_tables, get_table_dependencies(toml, table: _, path:))
  |> result.map(flatten)
}

fn get_table_dependencies(
  toml: Dict(String, Toml),
  table table: String,
  path path: String,
) -> Result(List(Dependency), Failure) {
  get_table_keys(toml, table:, path:)
  |> result.map(create_dependencies(_, table))
}

fn create_dependencies(names: List(String), table: String) -> List(Dependency) {
  list.map(names, Dependency(table:, name: _))
}

fn get_dependency_line(file: TextFile, dependency: Dependency) -> Int {
  find_key_line(
    get_text(file),
    tables: [dependency.table],
    key: dependency.name,
  )
}

fn find_level_problems(texts: Texts, settings: Settings) -> List(Finding) {
  let levels =
    get_texts(settings, levels_setting())
    |> list.map(split_names)
  flat_map(get_text_files(texts), find_level_problems_in_file(_, levels))
}

fn find_level_problems_in_file(
  file: TextFile,
  levels: List(List(String)),
) -> List(Finding) {
  case parse_config(file) {
    Error(finding) -> [finding]
    Ok(config) ->
      get_level(levels, config.name)
      |> result.map(find_high_dependencies(file:, config:, levels:, level: _))
      |> unwrap([])
  }
}

fn find_high_dependencies(
  file file: TextFile,
  config config: Config,
  levels levels: List(List(String)),
  level level: Int,
) -> List(Finding) {
  config.dependencies
  |> filter_map(get_dependency_level(_, levels))
  |> filter(is_at_or_above(_, level))
  |> list.map(create_level_finding(file:, config:, level:, high: _))
}

fn get_dependency_level(
  name: String,
  levels: List(List(String)),
) -> Result(#(String, Int), Nil) {
  get_level(levels, name)
  |> result.map(new(name, _))
}

fn is_at_or_above(dependency: #(String, Int), level: Int) -> Bool {
  dependency.1 >= level
}

fn create_level_finding(
  file file: TextFile,
  config config: Config,
  level level: Int,
  high high: #(String, Int),
) -> Finding {
  let #(name, high_level) = high
  create_text_finding(
    file,
    line: find_key_line(get_text(file), tables: ["dependencies"], key: name),
    message: config.name
      <> " is at level "
      <> to_string(level)
      <> " and depends on "
      <> name
      <> " at level "
      <> to_string(high_level)
      <> ": a package depends only on packages at a lower level",
  )
}

/// The lowest level that holds the name, counted from 0.
fn get_level(levels: List(List(String)), name: String) -> Result(Int, Nil) {
  levels
  |> index_map(new)
  |> find(has_level_name(_, name))
  |> result.map(get_pair_level)
}

fn has_level_name(level: #(List(String), Int), name: String) -> Bool {
  contains(level.0, name)
}

fn get_pair_level(level: #(List(String), Int)) -> Int {
  level.1
}

fn forbidden_setting() -> TextsSetting {
  create_texts_setting(
    name: "forbidden",
    description: "For each package, the development dependencies that it must not have.",
    default: [],
  )
}

fn format_forbidden_entry(entry: #(String, List(String))) -> String {
  entry.0 <> ": " <> join(entry.1, ", ")
}

fn find_forbidden_problems(texts: Texts, settings: Settings) -> List(Finding) {
  let entries =
    get_texts(settings, forbidden_setting())
    |> list.map(parse_forbidden_entry)
  flat_map(get_text_files(texts), find_forbidden_problems_in_file(_, entries))
}

fn parse_forbidden_entry(entry: String) -> #(String, List(String)) {
  case split_once(entry, ":") {
    Ok(#(package, names)) -> #(trim(package), split_names(names))
    Error(Nil) -> #(trim(entry), [])
  }
}

fn find_forbidden_problems_in_file(
  file: TextFile,
  entries: List(#(String, List(String))),
) -> List(Finding) {
  case parse_config(file) {
    Error(finding) -> [finding]
    Ok(config) -> {
      let forbidden =
        entries
        |> filter(is_entry_of(_, config.name))
        |> flat_map(get_entry_names)
      config.development
      |> filter(contains(forbidden, _))
      |> list.map(create_forbidden_finding(file:, config:, name: _))
    }
  }
}

fn is_entry_of(entry: #(String, List(String)), name: String) -> Bool {
  entry.0 == name
}

fn get_entry_names(entry: #(String, List(String))) -> List(String) {
  entry.1
}

fn create_forbidden_finding(
  file file: TextFile,
  config config: Config,
  name name: String,
) -> Finding {
  create_text_finding(
    file,
    line: find_key_line(
      get_text(file),
      tables: ["dev-dependencies", "dev_dependencies"],
      key: name,
    ),
    message: name
      <> " must not be a development dependency of "
      <> config.name
      <> ": remove it, and check "
      <> config.name
      <> " with it from a project of its own",
  )
}

/// The config of the file, or a finding at line 1 that says why the rule
/// cannot read it.
fn parse_config(file: TextFile) -> Result(Config, Finding) {
  use toml <- try(parse_toml(file))
  get_config(toml, path: get_text_path(file))
  |> map_error(create_failure_finding(file, _))
}

fn create_failure_finding(file: TextFile, failure: Failure) -> Finding {
  create_text_finding(
    file,
    line: 1,
    message: "the rule cannot read gleam.toml, so it cannot check it: "
      <> format_failure(failure),
  )
}

/// The parsed file, or a finding at line 1 that says why the rule cannot
/// read it.
fn parse_toml(file: TextFile) -> Result(Dict(String, Toml), Finding) {
  case parse(get_text(file)) {
    Error(error) ->
      Error(create_text_finding(
        file,
        line: 1,
        message: "the rule cannot read gleam.toml, so it cannot check it: "
          <> format_parse_error(error),
      ))
    Ok(toml) -> Ok(toml)
  }
}

/// The name and the dependencies of gleam.toml. A file with no table of
/// dependencies has none. A missing name, or a value of another type, is
/// a failure that names the key.
fn get_config(
  toml: Dict(String, Toml),
  path path: String,
) -> Result(Config, Failure) {
  use name <- try(require_toml_text(toml, key: ["name"], path:))
  use dependencies <- try(get_table_keys(toml, table: "dependencies", path:))
  use dashed <- try(get_table_keys(toml, table: "dev-dependencies", path:))
  use joined <- try(get_table_keys(toml, table: "dev_dependencies", path:))
  Ok(Config(name:, dependencies:, development: append(dashed, joined)))
}

fn get_table_keys(
  toml: Dict(String, Toml),
  table table: String,
  path path: String,
) -> Result(List(String), Failure) {
  get_toml_table(toml, key: [table], path:)
  |> result.map(get_sorted_keys)
}

fn get_sorted_keys(table: Option(Dict(String, Toml))) -> List(String) {
  case table {
    Some(table) -> sort(keys(table), compare)
    None -> []
  }
}

fn split_names(text: String) -> List(String) {
  text
  |> split(",")
  |> list.map(trim)
  |> filter(is_not_empty)
}

fn is_not_empty(text: String) -> Bool {
  text != ""
}

/// The line of a key in one of the tables, counted from 1: the line
/// `key = ...` under the header of the table, or the header
/// `[table.key]`. When the file writes the key in another way, such as in
/// an inline table, the line of the first header of the tables, and else
/// line 1. A line that starts inside a multi-line string is text of the
/// string, so it is never a key or a header.
fn find_key_line(
  text: String,
  tables tables: List(String),
  key key: String,
) -> Int {
  let strings = get_string_lines(text)
  let lines =
    split(text, "\n")
    |> index_map(create_numbered_line)
    |> filter(is_outside_strings(_, strings))
    |> map_fold("", get_line_table)
    |> second
  lines
  |> find(is_key_line(_, tables:, key:))
  |> or(find(lines, is_table_header(_, tables)))
  |> result.map(get_line_number)
  |> unwrap(1)
}

/// A line with its number, counted from 1.
fn create_numbered_line(text: String, index: Int) -> #(String, Int) {
  #(text, index + 1)
}

fn is_outside_strings(line: #(String, Int), strings: List(Int)) -> Bool {
  !contains(strings, line.1)
}

/// The table after the line, and the line with its table. A header line
/// is in the table that it opens.
fn get_line_table(
  current: String,
  line: #(String, Int),
) -> #(String, ConfigLine) {
  let text = trim(line.0)
  case get_header(text) {
    Ok(table) -> #(table, ConfigLine(table:, text:, number: line.1))
    Error(Nil) -> #(current, ConfigLine(table: current, text:, number: line.1))
  }
}

fn get_header(text: String) -> Result(String, Nil) {
  case starts_with(text, "["), ends_with(text, "]") {
    True, True -> Ok(text |> drop_start(1) |> drop_end(1) |> trim)
    _, _ -> Error(Nil)
  }
}

fn is_key_line(
  line: ConfigLine,
  tables tables: List(String),
  key key: String,
) -> Bool {
  let names = [key, "\"" <> key <> "\""]
  is_key_line_of(line, header: get_header(line.text), tables:, names:)
}

fn is_key_line_of(
  line: ConfigLine,
  header header: Result(String, Nil),
  tables tables: List(String),
  names names: List(String),
) -> Bool {
  case header {
    Ok(header) -> any(tables, is_key_header(_, header:, names:))
    Error(Nil) -> is_table_key(line, tables:, names:)
  }
}

/// A key line of one of the tables, with one of the names.
fn is_table_key(
  line: ConfigLine,
  tables tables: List(String),
  names names: List(String),
) -> Bool {
  contains(tables, line.table) && contains(names, get_key_name(line.text))
}

fn is_key_header(
  table: String,
  header header: String,
  names names: List(String),
) -> Bool {
  case split_once(header, ".") {
    Ok(#(first, rest)) -> trim(first) == table && contains(names, trim(rest))
    Error(Nil) -> False
  }
}

fn get_key_name(text: String) -> String {
  case split_once(text, "=") {
    Ok(#(name, _value)) -> trim(name)
    Error(Nil) -> ""
  }
}

fn is_table_header(line: ConfigLine, tables: List(String)) -> Bool {
  case get_header(line.text) {
    Ok(header) -> contains(tables, header)
    Error(Nil) -> False
  }
}

fn get_line_number(line: ConfigLine) -> Int {
  line.number
}
