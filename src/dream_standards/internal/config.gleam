//// The dream_standards.toml config: plain TOML, parsed with tom, validated
//// strictly. A typo must never silently disable a rule: unknown keys,
//// unknown rule names, and invalid severities are errors. Severity `off` is
//// the only way to turn a rule off; there is no `enabled` key and no
//// `cache` key in version 1.

import dream_standards/severity.{type Severity}
import gleam/dict.{type Dict}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import simplifile
import tom

/// The config file's name, at the repo root.
pub const config_filename = "dream_standards.toml"

/// One rule or department entry: the severity override and the exclude globs.
pub type RuleSetting {
  RuleSetting(severity: Option(Severity), exclude: List(String))
}

/// The parsed config. Departments are the first segment of a rule name, like
/// Lint or Naming; rules are the full name, like Lint.NoNestedCase.
pub type Config {
  Config(
    paths: List(String),
    exclude: List(String),
    /// Whether a warning counts toward the run's exit code. The default is
    /// off: a run with only warnings exits 0.
    warn_fails: Bool,
    departments: Dict(String, RuleSetting),
    rules: Dict(String, RuleSetting),
  )
}

/// The repo root and the config parsed from it.
pub type Discovery {
  Discovery(root: String, config: Config)
}

/// The config's own errors. Each maps to the tool error at the boundary.
pub type ConfigError {
  /// The file could not be read.
  Unreadable(path: String, detail: String)
  /// The TOML did not parse, including duplicate keys.
  Unparseable(path: String, detail: String)
  /// A key the strict validator does not know.
  UnknownKey(key: String)
  /// A rule name that is not in the rule set.
  UnknownRule(name: String)
  /// A department with no rules in the rule set.
  UnknownDepartment(name: String)
  /// A severity that is not error, warn, or off.
  InvalidSeverity(value: String)
  /// A value of the wrong TOML type.
  WrongType(key: String, expected: String)
  /// No gleam.toml was found at or above the path.
  NoPackage(path: String)
  /// Command-line paths that belong to different packages.
  DifferentPackages(path: String)
}

/// The departments and rules the validator knows, in the rule set's order.
pub fn known_departments() -> List(String) {
  ["Lint", "Naming"]
}

pub fn known_rules() -> List(String) {
  [
    "Lint.NoNestedCase",
    "Lint.NoErrorDiscard",
    "Lint.NoErrorReasonDiscard",
    "Naming.NoModulePrefix",
  ]
}

/// The config with nothing set: no paths, no excludes, no overrides.
pub fn default() -> Config {
  Config(
    paths: [],
    exclude: [],
    warn_fails: False,
    departments: dict.new(),
    rules: dict.new(),
  )
}

/// Parses the config source strictly. The file must have a [standards] table
/// and nothing else at the top level.
pub fn parse(source: String) -> Result(Config, ConfigError) {
  case tom.parse(source) {
    Error(cause) ->
      Error(Unparseable(
        path: config_filename,
        detail: describe_parse_error(cause),
      ))
    Ok(parsed) -> parse_top_level(parsed)
  }
}

fn parse_top_level(
  parsed: Dict(String, tom.Toml),
) -> Result(Config, ConfigError) {
  case list.filter(dict.to_list(parsed), fn(entry) { entry.0 != "standards" }) {
    [] -> parse_standards_table(parsed)
    [#(key, _), ..] -> Error(UnknownKey(key: key))
  }
}

fn parse_standards_table(
  parsed: Dict(String, tom.Toml),
) -> Result(Config, ConfigError) {
  case dict.get(parsed, "standards") {
    Ok(tom.Table(standards)) -> parse_standards(standards)
    Ok(tom.InlineTable(standards)) -> parse_standards(standards)
    Ok(_) -> Error(WrongType(key: "standards", expected: "table"))
    Error(Nil) -> Error(UnknownKey(key: "standards"))
  }
}

fn parse_standards(
  standards: Dict(String, tom.Toml),
) -> Result(Config, ConfigError) {
  use _ <- result.try(reject_inherit_from(standards))
  use paths <- result.try(optional_string_list(standards, "paths"))
  use exclude <- result.try(optional_string_list(standards, "exclude"))
  use warn_fails <- result.try(optional_bool(standards, "warn_fails"))
  use settings <- result.try(parse_settings(standards))
  Ok(Config(
    paths: paths,
    exclude: exclude,
    warn_fails: warn_fails,
    departments: settings.0,
    rules: settings.1,
  ))
}

/// v1 rejects inherit_from: it was validated then ignored, and a validated
/// no-op is worse than a missing feature. The key stays unknown until the
/// bundled presets ship.
fn reject_inherit_from(
  standards: Dict(String, tom.Toml),
) -> Result(Nil, ConfigError) {
  case dict.get(standards, "inherit_from") {
    Ok(_) -> Error(UnknownKey(key: "inherit_from"))
    Error(Nil) -> Ok(Nil)
  }
}

fn parse_settings(
  standards: Dict(String, tom.Toml),
) -> Result(
  #(Dict(String, RuleSetting), Dict(String, RuleSetting)),
  ConfigError,
) {
  let entries =
    list.filter(dict.to_list(standards), fn(entry) {
      !list.contains(["paths", "exclude", "warn_fails"], entry.0)
    })
  use parsed <- result.try(
    list.try_fold(entries, [], fn(acc, entry) {
      case entry.1 {
        tom.Table(table) -> {
          use setting <- result.try(parse_setting(entry.0, table))
          use rules <- result.try(parse_sub_settings(entry.0, table))
          Ok(list.append(rules, list.append([#(entry.0, setting)], acc)))
        }
        tom.InlineTable(table) -> {
          use setting <- result.try(parse_setting(entry.0, table))
          use rules <- result.try(parse_sub_settings(entry.0, table))
          Ok(list.append(rules, list.append([#(entry.0, setting)], acc)))
        }
        _ -> Error(WrongType(key: entry.0, expected: "table"))
      }
    }),
  )
  Ok(split_settings(list.reverse(parsed)))
}

/// The subtables of a department are its rules: [standards.Lint] holds
/// [standards.Lint.NoNestedCase], and tom nests them one under the other.
fn parse_sub_settings(
  prefix: String,
  table: Dict(String, tom.Toml),
) -> Result(List(#(String, RuleSetting)), ConfigError) {
  list.try_fold(dict.to_list(table), [], fn(acc, entry) {
    case entry.1 {
      tom.Table(sub_table) -> {
        use setting <- result.try(parse_setting(
          prefix <> "." <> entry.0,
          sub_table,
        ))
        Ok([#(prefix <> "." <> entry.0, setting), ..acc])
      }
      tom.InlineTable(sub_table) -> {
        use setting <- result.try(parse_setting(
          prefix <> "." <> entry.0,
          sub_table,
        ))
        Ok([#(prefix <> "." <> entry.0, setting), ..acc])
      }
      // Scalars are the setting's own keys, checked by parse_setting.
      _ -> Ok(acc)
    }
  })
}

fn split_settings(
  paired: List(#(String, RuleSetting)),
) -> #(Dict(String, RuleSetting), Dict(String, RuleSetting)) {
  list.fold(paired, #(dict.new(), dict.new()), fn(acc, entry) {
    let #(departments, rules) = acc
    case string.contains(entry.0, ".") {
      True -> #(departments, dict.insert(rules, entry.0, entry.1))
      False -> #(dict.insert(departments, entry.0, entry.1), rules)
    }
  })
}

fn parse_setting(
  key: String,
  table: Dict(String, tom.Toml),
) -> Result(RuleSetting, ConfigError) {
  use _ <- result.try(validate_setting_name(key))
  use _ <- result.try(check_setting_keys(table))
  use severity <- result.try(optional_severity(table))
  use exclude <- result.try(optional_string_list(table, "exclude"))
  Ok(RuleSetting(severity: severity, exclude: exclude))
}

fn validate_setting_name(key: String) -> Result(Nil, ConfigError) {
  case string.contains(key, ".") {
    True -> validate_rule_name(key)
    False -> validate_department_name(key)
  }
}

fn validate_rule_name(key: String) -> Result(Nil, ConfigError) {
  case list.contains(known_rules(), key) {
    True -> Ok(Nil)
    False -> Error(UnknownRule(name: key))
  }
}

fn validate_department_name(key: String) -> Result(Nil, ConfigError) {
  case list.contains(known_departments(), key) {
    True -> Ok(Nil)
    False -> Error(UnknownDepartment(name: key))
  }
}

fn check_setting_keys(
  table: Dict(String, tom.Toml),
) -> Result(Nil, ConfigError) {
  list.try_fold(dict.to_list(table), Nil, fn(acc, entry) {
    case entry.0 {
      "severity" | "exclude" -> Ok(acc)
      key -> check_setting_value(key, entry.1, acc)
    }
  })
}

fn check_setting_value(
  key: String,
  value: tom.Toml,
  acc: Nil,
) -> Result(Nil, ConfigError) {
  case value {
    // A subtable is a rule, parsed by parse_sub_settings.
    tom.Table(_) | tom.InlineTable(_) -> Ok(acc)
    _ -> Error(UnknownKey(key: key))
  }
}

fn optional_severity(
  table: Dict(String, tom.Toml),
) -> Result(Option(Severity), ConfigError) {
  case dict.get(table, "severity") {
    Error(Nil) -> Ok(None)
    Ok(tom.String(value)) -> parse_severity(value)
    Ok(_) -> Error(WrongType(key: "severity", expected: "string"))
  }
}

fn parse_severity(value: String) -> Result(Option(Severity), ConfigError) {
  case value {
    "error" -> Ok(Some(severity.Error))
    "warn" -> Ok(Some(severity.Warn))
    "off" -> Ok(Some(severity.Off))
    _ -> Error(InvalidSeverity(value: value))
  }
}

fn optional_string_list(
  table: Dict(String, tom.Toml),
  key: String,
) -> Result(List(String), ConfigError) {
  case dict.get(table, key) {
    Error(Nil) -> Ok([])
    Ok(tom.Array(items)) -> string_items(key, items)
    Ok(_) -> Error(WrongType(key: key, expected: "array"))
  }
}

fn optional_bool(
  table: Dict(String, tom.Toml),
  key: String,
) -> Result(Bool, ConfigError) {
  case dict.get(table, key) {
    Error(Nil) -> Ok(False)
    Ok(tom.Bool(value)) -> Ok(value)
    Ok(_) -> Error(WrongType(key: key, expected: "boolean"))
  }
}

fn string_items(
  key: String,
  items: List(tom.Toml),
) -> Result(List(String), ConfigError) {
  use parsed <- result.try(
    list.try_fold(items, [], fn(acc, item) {
      case item {
        tom.String(value) -> Ok([value, ..acc])
        _ -> Error(WrongType(key: key, expected: "array of strings"))
      }
    }),
  )
  Ok(list.reverse(parsed))
}

/// A config error as a path and a developer-facing message. The path is
/// empty when the error does not name one, like an unknown key.
pub fn describe(error: ConfigError) -> #(String, String) {
  case error {
    Unreadable(path, detail) -> #(
      path,
      "could not read " <> path <> ": " <> detail,
    )
    Unparseable(path, detail) -> #(
      path,
      "could not parse " <> path <> ": " <> detail,
    )
    UnknownKey(key) -> #("", "unknown config key: " <> key)
    UnknownRule(name) -> #("", "unknown rule in config: " <> name)
    UnknownDepartment(name) -> #("", "unknown department in config: " <> name)
    InvalidSeverity(value) -> #("", "invalid severity: " <> value)
    WrongType(key, expected) -> #(
      "",
      "config key " <> key <> " must be " <> expected,
    )
    NoPackage(path) -> #(path, "no gleam.toml found at or above " <> path)
    DifferentPackages(path) -> #(
      path,
      path <> " belongs to a different package",
    )
  }
}

/// The severity for a rule: the rule's own setting beats the department's
/// setting beats the rule's default.
pub fn severity_for(
  config: Config,
  rule_name: String,
  default_severity: Severity,
) -> Severity {
  case dict.get(config.rules, rule_name) {
    Ok(RuleSetting(severity: Some(severity), ..)) -> severity
    _ -> department_severity(config, rule_name, default_severity)
  }
}

fn department_severity(
  config: Config,
  rule_name: String,
  default_severity: Severity,
) -> Severity {
  case dict.get(config.departments, department_of(rule_name)) {
    Ok(RuleSetting(severity: Some(severity), ..)) -> severity
    _ -> default_severity
  }
}

fn department_of(rule_name: String) -> String {
  case string.split_once(rule_name, ".") {
    Ok(#(department, _)) -> department
    Error(Nil) -> rule_name
  }
}

/// Finds the repo root: the path itself when it is a directory, then its
/// ancestors, the nearest with a gleam.toml wins. A directory target that is
/// itself a package finds its own manifest; a file target starts at its
/// directory.
pub fn find_repo_root(path: String) -> Result(String, ConfigError) {
  scan_for_root(root_candidates(path), path)
}

/// The candidate directories, nearest first. A stat that fails on the path
/// itself leaves the candidates to the ancestors.
fn root_candidates(path: String) -> List(String) {
  case simplifile.is_directory(path) {
    Ok(True) -> [path, ..ancestor_directories(path)]
    Ok(False) -> ancestor_directories(path)
    Error(_) -> ancestor_directories(path)
  }
}

/// The ancestor walk: the nearest directory with a gleam.toml is the root. A
/// stat that fails is not "no gleam.toml": it is an unreadable package
/// manifest, and the walk stops with that error instead of stepping over.
fn scan_for_root(
  directories: List(String),
  original: String,
) -> Result(String, ConfigError) {
  case directories {
    [] -> Error(NoPackage(path: original))
    [directory, ..rest] -> scan_step(directory, rest, original)
  }
}

fn scan_step(
  directory: String,
  rest: List(String),
  original: String,
) -> Result(String, ConfigError) {
  case directory_has_gleam_toml(directory) {
    Ok(True) -> Ok(directory)
    Ok(False) -> scan_for_root(rest, original)
    Error(cause) ->
      Error(Unreadable(
        path: directory <> "/gleam.toml",
        detail: string.inspect(cause),
      ))
  }
}

fn directory_has_gleam_toml(
  directory: String,
) -> Result(Bool, simplifile.FileError) {
  simplifile.exists(filepath: directory <> "/gleam.toml", follow_links: False)
}

fn ancestor_directories(path: String) -> List(String) {
  case string.starts_with(path, "/") {
    True -> absolute_ancestors(path)
    False -> relative_ancestors(path)
  }
}

fn relative_ancestors(path: String) -> List(String) {
  let segments = string.split(path, "/")
  case segments {
    [_only] -> ["."]
    _ -> {
      let directory_segments = list.take(segments, list.length(segments) - 1)
      list.append(
        [string.join(directory_segments, "/")],
        relative_parent_ancestors(directory_segments),
      )
    }
  }
}

fn relative_parent_ancestors(segments: List(String)) -> List(String) {
  case list.length(segments) {
    1 -> ["."]
    _ -> {
      let parent = list.take(segments, list.length(segments) - 1)
      [string.join(parent, "/"), ..relative_parent_ancestors(parent)]
    }
  }
}

fn absolute_ancestors(path: String) -> List(String) {
  let segments = list.drop(string.split(path, "/"), 1)
  // A leading slash splits into an empty first segment; the directory part
  // is everything but the last segment, which is empty at the root.
  let directory_segments = list.take(segments, list.length(segments) - 1)
  case directory_segments {
    [] -> ["/"]
    _ ->
      list.append(
        ["/" <> string.join(directory_segments, "/")],
        absolute_parent_ancestors(directory_segments),
      )
  }
}

fn absolute_parent_ancestors(segments: List(String)) -> List(String) {
  case list.length(segments) {
    1 -> ["/"]
    _ -> {
      let parent = list.take(segments, list.length(segments) - 1)
      ["/" <> string.join(parent, "/"), ..absolute_parent_ancestors(parent)]
    }
  }
}

/// Loads the config at the repo root. A missing file is the default config;
/// a present file is parsed strictly. A stat that fails is not "missing":
/// the run reports the unreadable config location instead of defaulting.
pub fn load(root: String) -> Result(Config, ConfigError) {
  let path = root <> "/" <> config_filename
  case directory_has_config_file(path) {
    Ok(False) -> Ok(default())
    Ok(True) -> read_config(path)
    Error(cause) -> Error(Unreadable(path: path, detail: string.inspect(cause)))
  }
}

fn read_config(path: String) -> Result(Config, ConfigError) {
  case simplifile.read(path) {
    Error(cause) -> Error(Unreadable(path: path, detail: string.inspect(cause)))
    Ok(source) -> parse(source)
  }
}

/// Discovers the package for the command-line paths. One run, one package:
/// paths that belong to different packages are an error, not a merge. With
/// no paths, the package is discovered from the current directory, and its
/// config decides the targets.
pub fn discover(paths: List(String)) -> Result(Discovery, ConfigError) {
  case paths {
    [] -> {
      use root <- result.try(find_repo_root("."))
      use config <- result.try(load(root))
      Ok(Discovery(root: root, config: config))
    }
    [first, ..rest] -> {
      use root <- result.try(find_repo_root(first))
      use _ <- result.try(check_same_package(root, rest))
      use config <- result.try(load(root))
      Ok(Discovery(root: root, config: config))
    }
  }
}

fn check_same_package(
  root: String,
  paths: List(String),
) -> Result(Nil, ConfigError) {
  case paths {
    [] -> Ok(Nil)
    [first, ..rest] -> {
      use other <- result.try(find_repo_root(first))
      check_same_root(root, first, other, rest)
    }
  }
}

fn check_same_root(
  root: String,
  first: String,
  other: String,
  rest: List(String),
) -> Result(Nil, ConfigError) {
  case other == root {
    True -> check_same_package(root, rest)
    False -> Error(DifferentPackages(path: first))
  }
}

/// Command-line paths replace configured paths; with neither, the repo root
/// is the target.
pub fn resolve_paths(
  config: Config,
  cli_paths: List(String),
  root: String,
) -> List(String) {
  case cli_paths {
    [] -> configured_or_root(config, root)
    _ -> cli_paths
  }
}

fn configured_or_root(config: Config, root: String) -> List(String) {
  case config.paths {
    [] -> [root]
    _ -> config.paths
  }
}

fn describe_parse_error(error: tom.ParseError) -> String {
  case error {
    tom.Unexpected(got:, expected:) ->
      "unexpected " <> got <> ", expected " <> expected
    tom.KeyAlreadyInUse(key:) -> "duplicate key: " <> string.join(key, ".")
  }
}

fn directory_has_config_file(
  path: String,
) -> Result(Bool, simplifile.FileError) {
  simplifile.exists(filepath: path, follow_links: False)
}

/// The exclude globs that apply to a rule: the rule's own exclude, or the
/// department's when the rule has none.
pub fn setting_exclude(config: Config, rule_name: String) -> List(String) {
  case dict.get(config.rules, rule_name) {
    Ok(RuleSetting(exclude: exclude, ..)) -> exclude
    Error(Nil) -> department_exclude(config, rule_name)
  }
}

fn department_exclude(config: Config, rule_name: String) -> List(String) {
  case dict.get(config.departments, department_of(rule_name)) {
    Ok(RuleSetting(exclude: exclude, ..)) -> exclude
    Error(Nil) -> []
  }
}
