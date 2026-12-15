//// The command edge: arguments in, output and exit code out. The CLI is
//// pure logic over the engine and the config. The effectful parts live at
//// the main entrypoint: reading the argument list and halting the process
//// with the code decided here.
////
//// The exit code is the tool's policy, not the error taxonomy's: 0 means
//// clean, 1 means offenses, 2 means config, I/O or parse failure. A parse
//// failure is a diagnostic carrying the path, and the run continues over
//// the other files.

import dream_errors.{type Error as DreamError, cause, message}
import dream_standards.{
  type Offense, type Rule, Rule, convert_byte_to_position, default_rules,
}
import dream_standards/internal/config
import dream_standards/internal/glob
import dream_standards/severity.{type Severity}
import gleam/int
import gleam/json
import gleam/list
import gleam/option
import gleam/order
import gleam/result
import gleam/string
import simplifile

/// The JSON output's schema version. Bump it when the shape changes; the
/// version travels with the output so a consumer can tell.
pub const json_schema_version = 1

/// One run's result: the process exit code and the output to print.
pub type CliOutcome {
  CliOutcome(exit_code: Int, output: String)
}

/// A diagnostic: something went wrong outside the rules, with the path it
/// happened at when there is one.
type Diagnostic {
  Diagnostic(path: String, message: String)
}

/// The parsed command line: the JSON switch, the help switch, and the
/// paths.
type Parsed {
  Parsed(json: Bool, help: Bool, paths: List(String))
}

/// One offense placed on its line and grapheme column, ready for both
/// outputs.
type Located {
  Located(
    path: String,
    line: Int,
    column: Int,
    rule: String,
    severity: String,
    message: String,
  )
}

/// The directories a walk never enters: build artifacts and version
/// control, not source.
const skipped_directories = ["build", "ebin", "gen", "_build", ".git", "deps"]

/// Runs the tool over the arguments. `--json` switches the output to the
/// JSON form and `--help` (or `-h`) prints the usage; `--` ends the flags,
/// everything after it is a path. Without the separator, the flags are the
/// tool's own and every other argument is a path.
pub fn run(args: List(String)) -> CliOutcome {
  case parse_args(args) {
    Error(message) ->
      CliOutcome(exit_code: 2, output: render_args_error(args, message))
    Ok(parsed) -> run_parsed(parsed)
  }
}

/// The usage text: what the tool takes and what its exit codes mean.
fn help_text() -> String {
  "dream_standards — the standards linter for the Dream ecosystem.\n"
  <> "\n"
  <> "Usage: dream_standards [options] [paths...] [-- paths...]\n"
  <> "\n"
  <> "Options:\n"
  <> "  --json    Emit the JSON form: schema version, diagnostics, and offenses.\n"
  <> "  --help    Show this help. -h is a synonym.\n"
  <> "  --        End the options; every argument after it is a path.\n"
  <> "\n"
  <> "Paths are files or directories to lint. Command line paths replace the\n"
  <> "configured paths in dream_standards.toml; with neither, the repo root is\n"
  <> "the target.\n"
  <> "\n"
  <> "Exit codes:\n"
  <> "  0  clean, or only warnings with warn_fails off\n"
  <> "  1  offenses, or warnings with warn_fails on\n"
  <> "  2  config, I/O, or parse failure\n"
}

/// The argument error in the form the command line asked for: JSON when
/// `--json` stands before the separator, the human form otherwise.
fn render_args_error(args: List(String), message: String) -> String {
  let diagnostic = Diagnostic(path: "", message: message)
  let #(before, _) = split_on_separator(args)
  case list.contains(before, "--json") {
    True -> render_json([diagnostic], [])
    False -> render_human([diagnostic], [])
  }
}

/// Splits the arguments at the first `--`, then parses the flags. A flag
/// that is not the tool's is an error, not a silently ignored argument.
fn parse_args(args: List(String)) -> Result(Parsed, String) {
  let #(before, after) = split_on_separator(args)
  use parsed <- result.try(parse_flags(before))
  Ok(Parsed(
    json: parsed.json,
    help: parsed.help,
    paths: list.append(parsed.paths, after),
  ))
}

/// The arguments before the first `--`, and after it.
fn split_on_separator(args: List(String)) -> #(List(String), List(String)) {
  case args {
    [] -> #([], [])
    ["--", ..rest] -> #([], rest)
    [first, ..rest] -> {
      let #(before, after) = split_on_separator(rest)
      #([first, ..before], after)
    }
  }
}

/// The flags: `--json` and `--help` (or `-h`) set their switches, a bare
/// argument is a path, and anything else starting with a dash is an unknown
/// option: an option is never a path.
fn parse_flags(args: List(String)) -> Result(Parsed, String) {
  case args {
    [] -> Ok(Parsed(json: False, help: False, paths: []))
    ["--json", ..rest] ->
      result.map(parse_flags(rest), fn(parsed) { Parsed(..parsed, json: True) })
    ["--help", ..rest] ->
      result.map(parse_flags(rest), fn(parsed) { Parsed(..parsed, help: True) })
    ["-h", ..rest] ->
      result.map(parse_flags(rest), fn(parsed) { Parsed(..parsed, help: True) })
    [first, ..rest] -> parse_plain_arg(first, rest)
  }
}

/// One argument that is not a flag: an option is an error, anything else is a
/// path the recursive parse keeps.
fn parse_plain_arg(
  first: String,
  rest: List(String),
) -> Result(Parsed, String) {
  case string.starts_with(first, "-") {
    True -> Error("unknown option: " <> first)
    False ->
      result.map(parse_flags(rest), fn(parsed) {
        Parsed(..parsed, paths: [first, ..parsed.paths])
      })
  }
}

/// The help switch answers with the usage text; the rest discovers the
/// package and lints every file it resolves to.
fn run_parsed(parsed: Parsed) -> CliOutcome {
  case parsed.help {
    True -> CliOutcome(exit_code: 0, output: help_text())
    False -> run_configured(parsed)
  }
}

/// Canonicalizes the targets, discovers the package, then lints every file
/// they resolve to.
fn run_configured(parsed: Parsed) -> CliOutcome {
  let paths = list.map(parsed.paths, normalize_path)
  case config.discover(paths) {
    Error(config_error) -> {
      let diagnostic = config_diagnostic(config_error)
      finish(parsed.json, False, [diagnostic], [])
    }
    Ok(discovery) -> lint_package(discovery, parsed, paths)
  }
}

/// Resolves the target paths and lints each file they expand to. Command
/// line paths replace configured paths; with neither, the repo root is the
/// target.
fn lint_package(
  discovery: config.Discovery,
  parsed: Parsed,
  targets: List(String),
) -> CliOutcome {
  let resolved =
    config.resolve_paths(discovery.config, targets, discovery.root)
    |> list.map(normalize_path)
    |> list.unique
  let #(files, diagnostics) =
    list.fold(resolved, #([], []), fn(acc, target) {
      let #(expanded, target_diagnostics) = expand(target)
      #(list.append(acc.0, expanded), list.append(acc.1, target_diagnostics))
    })
  let #(located, lint_diagnostics) =
    lint_all(discovery.config, discovery.root, list.unique(files))
  finish(
    parsed.json,
    discovery.config.warn_fails,
    list.append(diagnostics, lint_diagnostics),
    located,
  )
}

/// The canonical form of a target path: its segments without the empty ones
/// and the single dots, joined with slashes. "." stays ".", ".." stays, and
/// an absolute path keeps its leading slash.
fn normalize_path(path: String) -> String {
  let absolute = string.starts_with(path, "/")
  let segments =
    path
    |> string.split("/")
    |> list.filter(fn(segment) { !string.is_empty(segment) && segment != "." })
  case segments {
    [] -> empty_target(absolute)
    _ -> join_segments(absolute, segments)
  }
}

fn empty_target(absolute: Bool) -> String {
  case absolute {
    True -> "/"
    False -> "."
  }
}

fn join_segments(absolute: Bool, segments: List(String)) -> String {
  case absolute {
    True -> "/" <> string.join(segments, "/")
    False -> string.join(segments, "/")
  }
}

/// Expands one target path into the files it stands for. A file is itself,
/// a directory is walked, and a path that is neither is a diagnostic.
fn expand(target: String) -> #(List(String), List(Diagnostic)) {
  case simplifile.exists(filepath: target, follow_links: False) {
    Error(cause) -> #([], [read_diagnostic(target, cause)])
    Ok(False) -> #([], [
      Diagnostic(path: target, message: "no such path: " <> target),
    ])
    Ok(True) -> expand_existing(target)
  }
}

/// A path that exists is a directory to walk or a file to lint; a stat that
/// fails is a diagnostic carrying the path.
fn expand_existing(target: String) -> #(List(String), List(Diagnostic)) {
  case simplifile.is_directory(target) {
    Ok(True) -> {
      let #(files, diagnostics, _) = walk(target, [])
      #(files, diagnostics)
    }
    Ok(False) -> gleam_target(target)
    Error(cause) -> #([], [read_diagnostic(target, cause)])
  }
}

/// An explicit file target is a Gleam file to lint or a diagnostic: the tool
/// lints Gleam source, and a file named otherwise is not linted.
fn gleam_target(target: String) -> #(List(String), List(Diagnostic)) {
  case string.ends_with(target, ".gleam") {
    True -> #([target], [])
    False -> #([], [
      Diagnostic(path: target, message: "not a Gleam file: " <> target),
    ])
  }
}

fn read_diagnostic(target: String, cause: simplifile.FileError) -> Diagnostic {
  Diagnostic(
    path: target,
    message: "could not read "
      <> target
      <> ": "
      <> simplifile.describe_error(cause),
  )
}

/// A walked directory's fingerprint: the device and inode its stat reports.
/// Two paths with the same fingerprint are the same directory; walking it
/// twice would follow a symlink cycle forever.
type Stamp {
  Stamp(dev: Int, inode: Int)
}

fn stamp_of(info: simplifile.FileInfo) -> Stamp {
  Stamp(dev: info.dev, inode: info.inode)
}

/// Walks a directory for Gleam source, skipping the build artifacts, the
/// version control, hidden entries, and anything that is not `.gleam`. The
/// files and the diagnostics are sorted, so runs are deterministic. A
/// directory that cannot be read is a diagnostic carrying the path, and the
/// walk moves on to the next target. The stamps are the directories already
/// walked in this run: a directory whose stamp appears again is a symlink
/// cycle, and the walk skips it.
fn walk(
  directory: String,
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  case simplifile.read_directory(at: directory) {
    Error(cause) -> #([], [read_diagnostic(directory, cause)], stamps)
    Ok(entries) -> walk_entries(directory, entries, stamps)
  }
}

/// The entries of one directory, each a file or a directory to walk: the
/// files sorted by path, the diagnostics sorted by the path they name.
fn walk_entries(
  directory: String,
  entries: List(String),
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  let collected =
    list.fold(entries, #([], [], stamps), fn(acc, entry) {
      let #(files, diagnostics, stamps_after) =
        collect_entry(directory, entry, acc.2)
      #(
        list.append(acc.0, files),
        list.append(acc.1, diagnostics),
        stamps_after,
      )
    })
  #(
    list.sort(collected.0, string.compare),
    list.sort(collected.1, compare_diagnostic),
    collected.2,
  )
}

/// The diagnostic order is the path it names.
fn compare_diagnostic(a: Diagnostic, b: Diagnostic) -> order.Order {
  string.compare(a.path, b.path)
}

/// An entry's path: the directory joined with the entry, except that the
/// repo root "." contributes no prefix, so the config's excludes, which are
/// relative to the repo root, match walked paths too.
fn entry_path(directory: String, entry: String) -> String {
  case directory {
    "." -> entry
    _ -> directory <> "/" <> entry
  }
}

/// One entry of a directory: a subdirectory to walk, a Gleam file to keep,
/// and everything else dropped.
fn collect_entry(
  directory: String,
  entry: String,
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  let path = entry_path(directory, entry)
  case entry_skipped(directory, entry) {
    True -> #([], [], stamps)
    False -> kept_entry(path, entry, stamps)
  }
}

/// Hidden entries are skipped anywhere. The build artifacts are skipped only
/// at a package root, where build, ebin, gen, _build, and deps are the
/// package's own artifacts; a directory with an artifact name elsewhere is
/// source like any other, the artifact-skip test pins it.
fn entry_skipped(directory: String, entry: String) -> Bool {
  string.starts_with(entry, ".") || artifact_entry(directory, entry)
}

fn artifact_entry(directory: String, entry: String) -> Bool {
  case list.contains(skipped_directories, entry) {
    True -> directory_is_package_root(directory)
    False -> False
  }
}

fn directory_is_package_root(directory: String) -> Bool {
  case
    simplifile.exists(filepath: directory <> "/gleam.toml", follow_links: False)
  {
    Ok(exists) -> exists
    Error(_) -> False
  }
}

/// A kept entry is a directory to walk or a Gleam file to keep; a stat that
/// fails is a diagnostic carrying the entry's path, and the walk continues
/// over the entries beside it, the locked-entry test pins it. A subdirectory
/// whose fingerprint is already walked is a symlink cycle, and the walk
/// skips it, the symlink-cycle test pins it.
fn kept_entry(
  path: String,
  entry: String,
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  case simplifile.file_info(path) {
    Error(cause) -> #([], [read_diagnostic(path, cause)], stamps)
    Ok(info) -> kept_entry_info(path, entry, info, stamps)
  }
}

fn kept_entry_info(
  path: String,
  entry: String,
  info: simplifile.FileInfo,
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  case simplifile.file_info_type(info) {
    simplifile.Directory -> enter_directory(path, stamp_of(info), stamps)
    _ -> #(gleam_file(path, entry), [], stamps)
  }
}

/// The subdirectory joins the walk unless its fingerprint says it was
/// already walked through another path: that is a symlink cycle, and the
/// walk skips it instead of following it forever.
fn enter_directory(
  path: String,
  stamp: Stamp,
  stamps: List(Stamp),
) -> #(List(String), List(Diagnostic), List(Stamp)) {
  case list.contains(stamps, stamp) {
    True -> #([], [], stamps)
    False -> {
      let #(files, diagnostics, stamps_after) = walk(path, [stamp, ..stamps])
      #(files, diagnostics, stamps_after)
    }
  }
}

fn gleam_file(path: String, entry: String) -> List(String) {
  case string.ends_with(entry, ".gleam") {
    True -> [path]
    False -> []
  }
}

/// Lints every file that the config does not exclude, keeping the offenses
/// and the diagnostics apart. The excludes match the path relative to the
/// repo root, where the config lives, not the path the target spelled.
fn lint_all(
  config: config.Config,
  root: String,
  paths: List(String),
) -> #(List(Located), List(Diagnostic)) {
  list.fold(paths, #([], []), fn(acc, path) {
    let relative = repo_relative(root, path)
    case
      list.any(config.exclude, fn(pattern) { glob.matches(pattern, relative) })
    {
      True -> acc
      False -> lint_one(config, path, relative, acc)
    }
  })
}

/// The path relative to the repo root: the root and its slash dropped from
/// the front. The root "." leaves the path as it is. Every linted path
/// starts with the root: discovery finds the root at the target or among its
/// ancestors, and every file is the target joined with walked entries, so
/// the strip always lands on the root's boundary.
fn repo_relative(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> string.drop_start(path, string.length(root) + 1)
  }
}

/// Lints one file with the rules the config leaves on, dropping the rules
/// whose exclude globs cover the path. The file is read where the target
/// named it; the snapshot carries the repo-relative path, so the module kind
/// and the offense paths follow the package. A file the tool cannot read or
/// parse becomes a diagnostic, and the run continues.
fn lint_one(
  config: config.Config,
  path: String,
  relative: String,
  acc: #(List(Located), List(Diagnostic)),
) -> #(List(Located), List(Diagnostic)) {
  let rules =
    list.filter(configured_rules(config), fn(rule) {
      !list.any(config.setting_exclude(config, rule.name), fn(pattern) {
        glob.matches(pattern, relative)
      })
    })
  case dream_standards.lint_file_at(path, relative, rules) {
    Ok(report) -> #(
      list.append(
        acc.0,
        list.map(report.offenses, fn(offense) {
          locate(path, report.source, offense)
        }),
      ),
      acc.1,
    )
    Error(error) -> #(acc.0, list.append(acc.1, [diagnostic_of(error)]))
  }
}

/// The rule set with the configured severities applied. A rule set to `off`
/// does not run.
fn configured_rules(config: config.Config) -> List(Rule) {
  list.filter_map(default_rules(), fn(rule) {
    case config.severity_for(config, rule.name, rule.default_severity) {
      severity.Off -> Error(Nil)
      chosen -> Ok(with_severity(rule, chosen))
    }
  })
}

/// The rule with its severity replaced, the record rebuilt so the config's
/// choice is the only severity the rule knows.
fn with_severity(rule: Rule, chosen: Severity) -> Rule {
  Rule(
    name: rule.name,
    department: rule.department,
    description: rule.description,
    standards_url: rule.standards_url,
    default_severity: chosen,
    check: rule.check,
  )
}

/// Places one offense on its line and grapheme column.
fn locate(path: String, source: String, offense: Offense) -> Located {
  let #(line, column) = convert_byte_to_position(source, offense.span.start)
  Located(
    path: path,
    line: line,
    column: column,
    rule: offense.rule,
    severity: severity_name(offense.severity),
    message: offense.message,
  )
}

fn severity_name(severity: Severity) -> String {
  list.fold(
    [
      #(severity.Error, "error"),
      #(severity.Warn, "warn"),
      #(severity.Off, "off"),
    ],
    "off",
    fn(name, pair) {
      case pair.0 == severity {
        True -> pair.1
        False -> name
      }
    },
  )
}

/// A diagnostic from the engine's error, carrying the path when the tool
/// error knows one.
fn diagnostic_of(
  error: DreamError(dream_standards.StandardsError),
) -> Diagnostic {
  let text = message(error)
  // The tool error carries the path when it has one; every error the
  // engine produces has a cause, and the unwrap default keeps the lookup
  // total for the ones that do not.
  let path =
    option.unwrap(
      option.map(cause(error), fn(tool_error) {
        dream_standards.error_path(tool_error)
      }),
      "",
    )
  Diagnostic(path: path, message: text)
}

/// A diagnostic from a config error, with the path when the error names
/// one.
fn config_diagnostic(error: config.ConfigError) -> Diagnostic {
  let #(path, message) = config.describe(error)
  Diagnostic(path: path, message: message)
}

/// The sorted offenses and the diagnostics become the output and the exit
/// code: diagnostics mean 2, otherwise offenses mean 1 — and a warning-only
/// run means 1 only when the config's warn_fails is on.
fn finish(
  json_output: Bool,
  warn_fails: Bool,
  diagnostics: List(Diagnostic),
  located: List(Located),
) -> CliOutcome {
  let sorted = sort_located(located)
  let sorted_diagnostics = sort_diagnostics(diagnostics)
  let exit_code = case sorted_diagnostics {
    [] -> entry_exit_code(sorted, warn_fails)
    _ -> 2
  }
  let output = case json_output {
    True -> render_json(sorted_diagnostics, sorted)
    False -> render_human(sorted_diagnostics, sorted)
  }
  CliOutcome(exit_code: exit_code, output: output)
}

/// With no diagnostics, an error offense means 1, a warning offense means 1
/// only with warn_fails on, and a clean run means 0.
fn entry_exit_code(sorted: List(Located), warn_fails: Bool) -> Int {
  case sorted {
    [] -> 0
    _ -> offense_exit_code(sorted, warn_fails)
  }
}

fn offense_exit_code(sorted: List(Located), warn_fails: Bool) -> Int {
  case warn_fails || list.any(sorted, fn(item) { item.severity == "error" }) {
    True -> 1
    False -> 0
  }
}

/// The diagnostics sort by the path they name, then by message: the same
/// discipline as the offenses, so a run is deterministic.
fn sort_diagnostics(items: List(Diagnostic)) -> List(Diagnostic) {
  list.sort(items, fn(a, b) {
    case string.compare(a.path, b.path) {
      order.Eq -> string.compare(a.message, b.message)
      other -> other
    }
  })
}

/// The sort order is path, then line, then column, then rule.
fn sort_located(items: List(Located)) -> List(Located) {
  list.sort(items, compare_located)
}

fn compare_located(a: Located, b: Located) -> order.Order {
  case string.compare(a.path, b.path) {
    order.Eq -> compare_line(a, b)
    other -> other
  }
}

fn compare_line(a: Located, b: Located) -> order.Order {
  case int.compare(a.line, b.line) {
    order.Eq -> compare_column(a, b)
    other -> other
  }
}

fn compare_column(a: Located, b: Located) -> order.Order {
  case int.compare(a.column, b.column) {
    order.Eq -> string.compare(a.rule, b.rule)
    other -> other
  }
}

/// The human form: one diagnostic per line, then one offense per line as
/// path:line:column: [Rule: severity] message, then the summary.
fn render_human(
  diagnostics: List(Diagnostic),
  located: List(Located),
) -> String {
  let diagnostic_lines =
    list.map(diagnostics, fn(diagnostic) {
      case diagnostic.path {
        "" -> diagnostic.message
        _ -> diagnostic.path <> ": " <> diagnostic.message
      }
    })
  let offense_lines =
    list.map(located, fn(item) {
      item.path
      <> ":"
      <> int.to_string(item.line)
      <> ":"
      <> int.to_string(item.column)
      <> ": ["
      <> item.rule
      <> ": "
      <> item.severity
      <> "] "
      <> item.message
    })
  let summary = int.to_string(list.length(located)) <> " offense(s)"
  let diagnostic_summary = case diagnostics {
    [] -> []
    _ -> [int.to_string(list.length(diagnostics)) <> " diagnostic(s)"]
  }
  string.join(
    list.append(
      list.append(diagnostic_lines, offense_lines),
      list.append([summary], diagnostic_summary),
    ),
    "\n",
  )
}

/// The JSON form: the schema version, the diagnostics, and the offenses,
/// in the same order as the human form.
fn render_json(
  diagnostics: List(Diagnostic),
  located: List(Located),
) -> String {
  json.object([
    #("schema_version", json.int(json_schema_version)),
    #("diagnostics", json.array(from: diagnostics, of: diagnostic_json)),
    #("offenses", json.array(from: located, of: located_json)),
  ])
  |> json.to_string
}

fn diagnostic_json(diagnostic: Diagnostic) -> json.Json {
  json.object([
    #("path", json.string(diagnostic.path)),
    #("message", json.string(diagnostic.message)),
  ])
}

fn located_json(item: Located) -> json.Json {
  json.object([
    #("path", json.string(item.path)),
    #("line", json.int(item.line)),
    #("column", json.int(item.column)),
    #("rule", json.string(item.rule)),
    #("severity", json.string(item.severity)),
    #("message", json.string(item.message)),
  ])
}
