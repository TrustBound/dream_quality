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

/// The parsed command line: the JSON switch and the paths.
type Parsed {
  Parsed(json: Bool, paths: List(String))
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
/// JSON form; `--` ends the flags, everything after it is a path. Without
/// the separator, `--json` is the only flag and every other argument is a
/// path.
pub fn run(args: List(String)) -> CliOutcome {
  case parse_args(args) {
    Error(message) ->
      CliOutcome(
        exit_code: 2,
        output: render_human([Diagnostic(path: "", message: message)], []),
      )
    Ok(parsed) -> run_parsed(parsed)
  }
}

/// Splits the arguments at the first `--`, then parses the flags. A flag
/// that is not `--json` is an error, not a silently ignored argument.
fn parse_args(args: List(String)) -> Result(Parsed, String) {
  let #(before, after) = split_on_separator(args)
  use parsed <- result.try(parse_flags(before))
  Ok(Parsed(json: parsed.0, paths: list.append(parsed.1, after)))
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

/// The flags: `--json` sets the switch, a bare argument is a path, and
/// anything else is an unknown option.
fn parse_flags(args: List(String)) -> Result(#(Bool, List(String)), String) {
  case args {
    [] -> Ok(#(False, []))
    ["--json", ..rest] ->
      result.map(parse_flags(rest), fn(pair) { #(True, pair.1) })
    [first, ..rest] -> parse_plain_arg(first, rest)
  }
}

/// One argument that is not a flag: an option is an error, anything else is a
/// path the recursive parse keeps.
fn parse_plain_arg(
  first: String,
  rest: List(String),
) -> Result(#(Bool, List(String)), String) {
  case string.starts_with(first, "--") {
    True -> Error("unknown option: " <> first)
    False ->
      result.map(parse_flags(rest), fn(pair) { #(pair.0, [first, ..pair.1]) })
  }
}

/// Discovers the package, then lints every file it resolves to.
fn run_parsed(parsed: Parsed) -> CliOutcome {
  case config.discover(parsed.paths) {
    Error(config_error) -> {
      let diagnostic = config_diagnostic(config_error)
      finish(parsed.json, [diagnostic], [])
    }
    Ok(discovery) -> lint_package(discovery, parsed)
  }
}

/// Resolves the target paths and lints each file they expand to. Command
/// line paths replace configured paths; with neither, the repo root is the
/// target.
fn lint_package(discovery: config.Discovery, parsed: Parsed) -> CliOutcome {
  let targets =
    config.resolve_paths(discovery.config, parsed.paths, discovery.root)
  let #(files, diagnostics) =
    list.fold(targets, #([], []), fn(acc, target) {
      let #(expanded, target_diagnostics) = expand(target)
      #(list.append(acc.0, expanded), list.append(acc.1, target_diagnostics))
    })
  let #(located, lint_diagnostics) = lint_all(discovery.config, files)
  finish(parsed.json, list.append(diagnostics, lint_diagnostics), located)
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
    Ok(True) -> walk(target)
    Ok(False) -> #([target], [])
    Error(cause) -> #([], [read_diagnostic(target, cause)])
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

/// Walks a directory for Gleam source, skipping the build artifacts, the
/// version control, hidden entries, and anything that is not `.gleam`. The
/// files and the diagnostics are sorted, so runs are deterministic. A
/// directory that cannot be read is a diagnostic carrying the path, and the
/// walk moves on to the next target.
fn walk(directory: String) -> #(List(String), List(Diagnostic)) {
  case simplifile.read_directory(at: directory) {
    Error(cause) -> #([], [read_diagnostic(directory, cause)])
    Ok(entries) -> walk_entries(entries, directory)
  }
}

/// The entries of one directory, each a file or a directory to walk: the
/// files sorted by path, the diagnostics sorted by the path they name.
fn walk_entries(
  entries: List(String),
  directory: String,
) -> #(List(String), List(Diagnostic)) {
  let collected =
    list.map(entries, fn(entry) {
      collect_entry(entry_path(directory, entry), entry)
    })
  let files =
    list.sort(
      list.flatten(list.map(collected, fn(result) { result.0 })),
      string.compare,
    )
  let diagnostics =
    list.sort(
      list.flatten(list.map(collected, fn(result) { result.1 })),
      compare_diagnostic,
    )
  #(files, diagnostics)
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
  path: String,
  entry: String,
) -> #(List(String), List(Diagnostic)) {
  case entry_skipped(entry) {
    True -> #([], [])
    False -> kept_entry(path, entry)
  }
}

/// Hidden entries and the build artifacts are skipped.
fn entry_skipped(entry: String) -> Bool {
  string.starts_with(entry, ".") || list.contains(skipped_directories, entry)
}

/// A kept entry is a directory to walk or a Gleam file to keep; a stat that
/// fails is a diagnostic carrying the entry's path, and the walk continues
/// over the entries beside it, the locked-entry test pins it.
fn kept_entry(
  path: String,
  entry: String,
) -> #(List(String), List(Diagnostic)) {
  case simplifile.is_directory(path) {
    Ok(True) -> walk(path)
    Ok(False) -> #(gleam_file(path, entry), [])
    Error(cause) -> #([], [read_diagnostic(path, cause)])
  }
}

fn gleam_file(path: String, entry: String) -> List(String) {
  case string.ends_with(entry, ".gleam") {
    True -> [path]
    False -> []
  }
}

/// Lints every file that the config does not exclude, keeping the offenses
/// and the diagnostics apart.
fn lint_all(
  config: config.Config,
  paths: List(String),
) -> #(List(Located), List(Diagnostic)) {
  list.fold(paths, #([], []), fn(acc, path) {
    case list.any(config.exclude, fn(pattern) { glob.matches(pattern, path) }) {
      True -> acc
      False -> lint_one(config, path, acc)
    }
  })
}

/// Lints one file with the rules the config leaves on, dropping the rules
/// whose exclude globs cover the path. A file the tool cannot read or parse
/// becomes a diagnostic, and the run continues.
fn lint_one(
  config: config.Config,
  path: String,
  acc: #(List(Located), List(Diagnostic)),
) -> #(List(Located), List(Diagnostic)) {
  let rules =
    list.filter(configured_rules(config), fn(rule) {
      !list.any(config.setting_exclude(config, rule.name), fn(pattern) {
        glob.matches(pattern, path)
      })
    })
  case dream_standards.lint_file_with(path, rules) {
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
/// code: diagnostics mean 2, otherwise offenses mean 1, and neither means 0.
fn finish(
  json_output: Bool,
  diagnostics: List(Diagnostic),
  located: List(Located),
) -> CliOutcome {
  let sorted = sort_located(located)
  let exit_code = case diagnostics {
    [] -> entry_exit_code(sorted)
    _ -> 2
  }
  let output = case json_output {
    True -> render_json(diagnostics, sorted)
    False -> render_human(diagnostics, sorted)
  }
  CliOutcome(exit_code: exit_code, output: output)
}

/// With no diagnostics, offenses mean 1 and a clean run means 0.
fn entry_exit_code(sorted: List(Located)) -> Int {
  case sorted {
    [] -> 0
    _ -> 1
  }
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
/// path:line:column: [Rule] message, then the summary.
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
