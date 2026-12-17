//// The command line: arguments in, output and an exit code out. The
//// functions here are pure, except `run_command`, which reads the
//// arguments, prints the output and halts with the exit code of the run.
////
//// The exit code is 0 for no offense, 1 for an offense that fails the run,
//// and 2 for a diagnostic: a problem of the rules, a file that cannot be
//// read, or a file that does not parse. A file that does not parse is a
//// diagnostic with its path, and the run goes on over the other files. The
//// console is the edge of the system, so this module turns typed errors
//// into text.

import dream_errors.{type Error as DreamError, cause, message}
import dream_quality.{
  type FileOutcome, type Offense, type PackageFile, type Rule, type RuleProblem,
  type Scope, type SettingValue, type StandardsError, AllFiles, CheckedFile,
  ContextFile, DuplicateRule, EachFile, FileUnreadable, IntValue,
  InvalidRuleName, NoRuleToSet, ScopeNotAllowed, SettingBelowMinimum,
  SourceUnparseable, byte_to_position, default_rules,
}
import dream_quality/internal/discovery
import dream_quality/internal/glob
import dream_quality/severity.{type Severity}
import dream_quality/standards.{type Standards}
import glance
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import glexer/token
import simplifile

/// The JSON output's schema version. Bump it when the shape changes; the
/// version travels with the output so a consumer can tell. Version 2 gives
/// each diagnostic a line and a column, null when it has no place, and each
/// offense the link to its standard, null for a nolint offense. Version 3
/// adds the rules of the run, each with its severity, scope, files and
/// settings.
pub const json_schema_version = 3

/// One run's result: the process exit code and the output to print.
pub type CliOutcome {
  /// The outcome of one run.
  CliOutcome(
    /// 0 for no offense, 1 for an offense that fails the run, and 2 for a
    /// diagnostic.
    exit_code: Int,
    /// The text that the command prints.
    output: String,
  )
}

/// A diagnostic: something went wrong outside the rules, with the path it
/// happened at when there is one, and the line and column when the fault
/// has a place in the file.
type Diagnostic {
  Diagnostic(path: String, place: Option(Place), message: String)
}

/// A line and a grapheme column, both counted from 1.
type Place {
  Place(line: Int, column: Int)
}

/// The parsed command line: the JSON switch, the help switch, the rule to
/// explain, and the paths.
type Parsed {
  Parsed(json: Bool, help: Bool, explain: Option(String), paths: List(String))
}

/// One offense placed on its line and grapheme column, ready for both
/// outputs.
type Located {
  Located(
    path: String,
    line: Int,
    column: Int,
    rule: String,
    severity: Severity,
    message: String,
    standards_url: Option(String),
  )
}

/// The files a set of targets expands to, and what went wrong on the way.
type Expansion {
  Expansion(files: List(String), diagnostics: List(Diagnostic))
}

/// A directory walk so far: the files, the diagnostics, and the directories
/// already walked.
type Walk {
  Walk(files: List(String), diagnostics: List(Diagnostic), stamps: List(Stamp))
}

/// The lint so far: the located offenses and the diagnostics.
type LintRun {
  LintRun(located: List(Located), diagnostics: List(Diagnostic))
}

/// The directories a walk never enters: build artifacts and version
/// control, not source.
const skipped_directories = ["build", "ebin", "gen", "_build", ".git", "deps"]

/// Runs the command line with the default rules over the arguments.
///
/// Returns a `CliOutcome` with the exit code and the output, and prints
/// nothing. `--json` gives the JSON form, and `--help` or `-h` gives the
/// usage. `--` ends the flags, and each argument after it is a path. Without
/// `--`, the flags are the tool's own and every other argument is a path.
///
/// ### Read the rule of each offense <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/read_json.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/cli
/// import gleam/dynamic/decode
/// import gleam/json
///
/// /// Runs the command line with `--json` and reads the rule of each offense
/// /// from the JSON form.
/// pub fn get_offense_rules(
///   path: String,
/// ) -> Result(List(String), json.DecodeError) {
///   let outcome = cli.run(["--json", path])
///   let rule = decode.at(["rule"], decode.string)
///   json.parse(outcome.output, decode.at(["offenses"], decode.list(rule)))
/// }
/// ```
pub fn run(arguments: List(String)) -> CliOutcome {
  run_with(arguments, standards.create_standards(default_rules()))
}

/// Runs the command line over the arguments with the rules and the settings
/// of `standards`.
///
/// Returns a `CliOutcome` with the exit code and the output, and prints
/// nothing. `run` is this function with the default rules. A package's own
/// rules run the same way, with the same output, checks and exit codes.
///
/// Before it reads a file, the run checks the rules. Two rules with the same
/// name, a setting out of range, or a scope that the rule does not allow is
/// a diagnostic with exit code 2. A path pattern that matches no file of the
/// package is a diagnostic too. When a rule with the scope `AllFiles` is on,
/// the run reads every Gleam file of the package that the `exclude` of the
/// run does not cover, so the rule sees the whole package. The paths of the
/// run choose only which files report offenses. A file of the package that
/// cannot be read or parsed is a diagnostic, and the `AllFiles` rules do not
/// run.
///
/// ### Run your own standards in a test <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/run_src.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{default_rules, few_parameters}
/// import dream_quality/cli.{type CliOutcome}
/// import dream_quality/standards.{add_rule, create_standards}
///
/// /// Runs the default rules and the parameter rule over `src`, as a test of
/// /// a package's own command can.
/// pub fn run_src() -> CliOutcome {
///   let standards =
///     create_standards(default_rules())
///     |> add_rule(few_parameters(max_unlabelled: 2))
///   cli.run_with(["src"], standards)
/// }
/// ```
pub fn run_with(arguments: List(String), standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  case parse_arguments(arguments) {
    Error(problem) ->
      CliOutcome(
        exit_code: 2,
        output: format_arguments_error(arguments, problem, rules),
      )
    Ok(parsed) -> run_parsed(parsed, standards)
  }
}

/// Runs the whole command with the rules and the settings of `standards`.
///
/// Returns nothing. It reads the plain arguments, runs `run_with`, prints
/// the output, and halts with the exit code. A package with rules of its own
/// calls it from its own `main`. `gleam run -m dream_quality` is this
/// function with the default rules.
///
/// ### Your own command <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/team_command.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   default_rules, few_parameters, no_module_prefix, set_severity,
/// }
/// import dream_quality/cli.{type CliOutcome}
/// import dream_quality/severity.{Warn}
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_rule,
/// }
/// import snippets/all_files_rule.{tested_module}
///
/// /// The package's own command: `gleam run -m team_standards`. It runs the
/// /// team's standards, prints the report, and exits with the code of the run.
/// pub fn main() -> Nil {
///   cli.run_command(get_team_standards())
/// }
///
/// /// The same run as a function, for a test: the outcome holds the exit code
/// /// and the output.
/// pub fn run_team_rules(arguments: List(String)) -> CliOutcome {
///   cli.run_with(arguments, get_team_standards())
/// }
///
/// /// The default rules with one of them made a warning, the parameter rule
/// /// and the team's own rule added, and the fixtures left out of the package.
/// /// `set_rule` changes a rule that is there; `add_rule` adds a new one.
/// fn get_team_standards() -> Standards {
///   create_standards(default_rules())
///   |> set_rule(no_module_prefix() |> set_severity(Warn))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> add_rule(tested_module())
///   |> set_exclude(["test/fixtures/**"])
/// }
/// ```
@external(erlang, "dream_quality_main", "run_command")
pub fn run_command(standards: Standards) -> Nil

/// The usage text: what the tool takes and what its exit codes mean.
fn format_help() -> String {
  "dream_quality — a linter for any team's coding standards in Gleam.\n"
  <> "\n"
  <> "Usage: dream_quality [options] [paths...] [-- paths...]\n"
  <> "\n"
  <> "Options:\n"
  <> "  --json          Emit the JSON form: schema version, diagnostics, and offenses.\n"
  <> "  --explain RULE  Show what a rule checks and the standard it enforces.\n"
  <> "  --help          Show this help. -h is a synonym.\n"
  <> "  --              End the options; every argument after it is a path.\n"
  <> "\n"
  <> "Paths are files or directories to lint. Command line paths replace the\n"
  <> "paths that the run's standards set; with neither, the package root is\n"
  <> "the target.\n"
  <> "\n"
  <> "Exit codes:\n"
  <> "  0  clean, or only warnings with warn_fails off\n"
  <> "  1  offenses, or warnings with warn_fails on\n"
  <> "  2  a rule or path problem, or an I/O or parse failure\n"
}

/// The argument error in the form the command line asked for: JSON when
/// `--json` stands before the separator, the human form otherwise.
fn format_arguments_error(
  arguments arguments: List(String),
  problem problem: String,
  rules rules: List(Rule),
) -> String {
  let diagnostic = Diagnostic(path: "", place: None, message: problem)
  let #(before, _) = parse_separator(arguments)
  case list.contains(before, "--json") {
    True -> serialize_report(rules, [diagnostic], [])
    False -> format_report([diagnostic], [])
  }
}

/// Splits the arguments at the first `--`, then parses the flags. A flag
/// that is not the tool's is an error, not a silently ignored argument.
fn parse_arguments(arguments: List(String)) -> Result(Parsed, String) {
  let #(before, after) = parse_separator(arguments)
  use parsed <- result.try(parse_flags(
    before,
    Parsed(json: False, help: False, explain: None, paths: []),
  ))
  Ok(Parsed(..parsed, paths: list.append(parsed.paths, after)))
}

/// The arguments before the first `--`, and after it.
fn parse_separator(arguments: List(String)) -> #(List(String), List(String)) {
  case arguments {
    [] -> #([], [])
    ["--", ..rest] -> #([], rest)
    [first, ..rest] -> {
      let #(before, after) = parse_separator(rest)
      #([first, ..before], after)
    }
  }
}

/// The flags: `--json` and `--help` (or `-h`) set their switches, a bare
/// argument is a path, and anything else starting with a dash is an unknown
/// option: an option is never a path. The paths gather in reverse and turn
/// around at the end.
fn parse_flags(
  arguments: List(String),
  parsed: Parsed,
) -> Result(Parsed, String) {
  case arguments {
    [] -> Ok(Parsed(..parsed, paths: list.reverse(parsed.paths)))
    ["--json", ..rest] -> parse_flags(rest, Parsed(..parsed, json: True))
    ["--help", ..rest] | ["-h", ..rest] ->
      parse_flags(rest, Parsed(..parsed, help: True))
    ["--explain"] -> Error("--explain needs a rule name")
    ["--explain", name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, explain: Some(name)))
    [first, ..rest] -> parse_plain_argument(first, rest, parsed)
  }
}

/// One argument that is not a flag: an option is an error, anything else is
/// a path.
fn parse_plain_argument(
  first first: String,
  rest rest: List(String),
  parsed parsed: Parsed,
) -> Result(Parsed, String) {
  case string.starts_with(first, "-") {
    True -> Error("unknown option: " <> first)
    False -> parse_flags(rest, Parsed(..parsed, paths: [first, ..parsed.paths]))
  }
}

/// The help switch answers with the usage text; `--explain` describes one
/// rule; the rest checks the rules, finds the package and lints every file
/// it resolves to.
fn run_parsed(parsed: Parsed, standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  case parsed.help, parsed.explain {
    True, _ -> CliOutcome(exit_code: 0, output: format_help())
    False, Some(name) -> run_explain(parsed, name, rules)
    False, None -> run_checked(parsed, standards, rules)
  }
}

/// The rule as the run has it: its severity, scope, files and settings, its
/// description, and the link to the standard it enforces. An unknown name
/// is an error, like an unknown option.
fn run_explain(
  parsed parsed: Parsed,
  name name: String,
  rules rules: List(Rule),
) -> CliOutcome {
  case list.find(rules, has_name(_, name)) {
    Ok(rule) -> CliOutcome(exit_code: 0, output: format_rule(rule))
    Error(Nil) ->
      create_outcome(
        parsed.json,
        False,
        rules,
        [Diagnostic(path: "", place: None, message: "unknown rule: " <> name)],
        [],
      )
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  dream_quality.get_name(rule) == name
}

fn format_rule(rule: Rule) -> String {
  [
    [
      dream_quality.get_name(rule)
        <> ": "
        <> format_severity(dream_quality.get_severity(rule))
        <> ", "
        <> format_scope(dream_quality.get_scope(rule)),
      dream_quality.get_description(rule),
    ],
    list.map(dream_quality.get_setting_values(rule), format_setting),
    format_patterns("include", dream_quality.get_include(rule)),
    format_patterns("exclude", dream_quality.get_exclude(rule)),
    [dream_quality.get_standards_url(rule)],
  ]
  |> list.flatten
  |> string.join("\n")
}

fn format_scope(scope: Scope) -> String {
  case scope {
    EachFile -> "each file"
    AllFiles -> "all files"
  }
}

fn format_setting(value: SettingValue) -> String {
  dream_quality.get_setting_name(value)
  <> " = "
  <> dream_quality.format_setting_value(value)
  <> ": "
  <> dream_quality.get_setting_description(value)
}

fn format_patterns(label: String, patterns: List(String)) -> List(String) {
  case patterns {
    [] -> []
    _ -> [label <> ": " <> string.join(patterns, ", ")]
  }
}

/// The rules must be valid before any file is read.
fn run_checked(
  parsed parsed: Parsed,
  standards standards: Standards,
  rules rules: List(Rule),
) -> CliOutcome {
  case standards.validate_standards(standards) {
    Ok(Nil) -> run_discovered(parsed, standards, rules)
    Error(problems) ->
      create_outcome(
        parsed.json,
        False,
        rules,
        list.map(problems, format_rule_problem),
        [],
      )
  }
}

fn format_rule_problem(problem: RuleProblem) -> Diagnostic {
  let message = case problem {
    DuplicateRule(name:) ->
      "two rules are named "
      <> name
      <> ": give one of them its own name with set_name"
    InvalidRuleName(name: "") ->
      "a rule has an empty name: give it a name with set_name"
    InvalidRuleName(name:) ->
      "the rule name \""
      <> name
      <> "\" can hold only letters, digits, dots and underscores"
    SettingBelowMinimum(rule:, setting:, value:, minimum:) ->
      rule
      <> ": "
      <> setting
      <> " is "
      <> int.to_string(value)
      <> ", the least it can be is "
      <> int.to_string(minimum)
    NoRuleToSet(name:) ->
      "set_rule found no rule named "
      <> name
      <> " to replace: add a new rule or a copy with add_rule"
    ScopeNotAllowed(rule:, scope:) ->
      rule <> " does not allow the scope " <> format_scope(scope)
  }
  Diagnostic(path: "", place: None, message: message)
}

/// Canonicalizes the targets, finds the package, then lints every file they
/// resolve to.
fn run_discovered(
  parsed parsed: Parsed,
  standards standards: Standards,
  rules rules: List(Rule),
) -> CliOutcome {
  let paths = list.map(parsed.paths, get_canonical_path)
  case discovery.get_package_root(paths) {
    Error(error) ->
      create_outcome(
        parsed.json,
        False,
        rules,
        [format_discovery_error(error)],
        [],
      )
    Ok(root) ->
      run_package(PackageRun(root:, standards:, rules:), parsed, paths)
  }
}

/// What every step of a run over one package shares.
type PackageRun {
  PackageRun(root: String, standards: Standards, rules: List(Rule))
}

/// Resolves the target paths, reads every file of the run, then runs the
/// rules. Command line paths replace the paths of the standards; with
/// neither, the package root is the target. The files that the targets
/// expand to report offenses. When a rule with the scope `AllFiles` is on,
/// the rest of the package is read too, so that the rule sees every module;
/// those files report nothing. Every path pattern must match a file of the
/// package.
fn run_package(
  run run: PackageRun,
  parsed parsed: Parsed,
  targets targets: List(String),
) -> CliOutcome {
  let resolved =
    get_target_paths(run, targets)
    |> list.map(get_canonical_path)
    |> list.unique
  let expansion = get_target_files(resolved)
  let walked = get_walked_files(run)
  let package_files =
    walked.files
    |> list.unique
    |> list.map(get_repo_relative_path(run.root, _))
  let checked =
    list.unique(expansion.files)
    |> list.filter(is_in_package(_, run))
  let context = get_context_files(run, walked, checked)
  let files =
    list.append(
      list.map(checked, create_checked_file(_, run)),
      list.map(context, create_context_file(_, run.root)),
    )
    |> list.sort(get_package_file_order)
  let lint =
    files
    |> dream_quality.run_rules_on_package(run.rules)
    |> add_outcomes(run.rules, LintRun(located: [], diagnostics: []))
  create_outcome(
    parsed.json,
    standards.get_warn_fails(run.standards),
    run.rules,
    list.flatten([
      expansion.diagnostics,
      walked.diagnostics,
      get_pattern_diagnostics(run, package_files),
      lint.diagnostics,
    ]),
    lint.located,
  )
}

/// Command line paths replace the paths of the standards, which are
/// relative to the package root. No paths there means the whole package.
fn get_target_paths(run: PackageRun, cli_paths: List(String)) -> List(String) {
  case cli_paths, standards.get_paths(run.standards) {
    [], [] -> [run.root]
    [], paths -> list.map(paths, join_to_root(run.root, _))
    _, _ -> cli_paths
  }
}

fn join_to_root(root: String, path: String) -> String {
  root <> "/" <> path
}

/// Every Gleam file under the package root, when a path pattern must be
/// matched against the package or a rule with the scope `AllFiles` is on.
/// Otherwise the run reads only the files that it reports on.
fn get_walked_files(run: PackageRun) -> Expansion {
  case has_patterns(run) || list.any(run.rules, is_all_files_rule_on) {
    True -> get_files(run.root)
    False -> Expansion(files: [], diagnostics: [])
  }
}

fn has_patterns(run: PackageRun) -> Bool {
  standards.get_exclude(run.standards) != []
  || list.any(run.rules, has_rule_patterns)
}

fn has_rule_patterns(rule: Rule) -> Bool {
  dream_quality.get_include(rule) != [] || dream_quality.get_exclude(rule) != []
}

fn is_all_files_rule_on(rule: Rule) -> Bool {
  dream_quality.get_scope(rule) == AllFiles
  && dream_quality.get_severity(rule) != severity.Off
}

/// A pattern that matches no file of the package is most likely a typo, so
/// the run reports it: the run's own `exclude`, then each rule's `include`
/// and `exclude`.
fn get_pattern_diagnostics(
  run: PackageRun,
  package_files: List(String),
) -> List(Diagnostic) {
  list.flatten([
    get_unmatched_diagnostics(
      "exclude",
      standards.get_exclude(run.standards),
      package_files,
    ),
    list.flat_map(run.rules, get_rule_pattern_diagnostics(_, package_files)),
  ])
}

fn get_rule_pattern_diagnostics(
  rule: Rule,
  package_files: List(String),
) -> List(Diagnostic) {
  let name = dream_quality.get_name(rule)
  list.append(
    get_unmatched_diagnostics(
      name <> " include",
      dream_quality.get_include(rule),
      package_files,
    ),
    get_unmatched_diagnostics(
      name <> " exclude",
      dream_quality.get_exclude(rule),
      package_files,
    ),
  )
}

fn get_unmatched_diagnostics(
  label label: String,
  patterns patterns: List(String),
  package_files package_files: List(String),
) -> List(Diagnostic) {
  patterns
  |> list.filter(is_unmatched(_, package_files))
  |> list.map(create_unmatched_diagnostic(_, label))
}

fn is_unmatched(pattern: String, package_files: List(String)) -> Bool {
  !list.any(package_files, glob.is_match(pattern, _))
}

fn create_unmatched_diagnostic(pattern: String, label: String) -> Diagnostic {
  Diagnostic(
    path: "",
    place: None,
    message: label
      <> " pattern \""
      <> pattern
      <> "\" matches no file of the package",
  )
}

/// A file belongs to the package unless the run's `exclude` covers it.
fn is_in_package(path: String, run: PackageRun) -> Bool {
  let relative = get_repo_relative_path(run.root, path)
  !list.any(standards.get_exclude(run.standards), glob.is_match(_, relative))
}

/// The files of the package that the targets left out, when a rule with
/// the scope `AllFiles` is on: the walked package, without the excluded
/// files and the files that the targets already name.
fn get_context_files(
  run run: PackageRun,
  walked walked: Expansion,
  checked checked: List(String),
) -> List(String) {
  case list.any(run.rules, is_all_files_rule_on) {
    False -> []
    True -> {
      let checked_relative =
        list.map(checked, get_repo_relative_path(run.root, _))
      walked.files
      |> list.unique
      |> list.filter(is_in_package(_, run))
      |> list.filter(is_unlisted(_, run.root, checked_relative))
    }
  }
}

fn is_unlisted(
  path path: String,
  root root: String,
  listed listed: List(String),
) -> Bool {
  !list.contains(listed, get_repo_relative_path(root, path))
}

/// The package files in the order of their paths in the package, so a
/// rule with the scope `AllFiles` sees the modules in the same order on
/// every run.
fn get_package_file_order(a: PackageFile, b: PackageFile) -> order.Order {
  string.compare(a.report_path, b.report_path)
}

/// A file the targets name, skipping the rules that do not cover it.
fn create_checked_file(path: String, run: PackageRun) -> PackageFile {
  let relative = get_repo_relative_path(run.root, path)
  CheckedFile(
    read_path: path,
    report_path: relative,
    skipped_rules: list.filter(run.rules, is_rule_out_of_scope(_, relative)),
  )
}

/// A rule skips a file that its `exclude` covers, or that its `include`
/// leaves out.
fn is_rule_out_of_scope(rule: Rule, relative: String) -> Bool {
  let include = dream_quality.get_include(rule)
  list.any(dream_quality.get_exclude(rule), glob.is_match(_, relative))
  || { include != [] && !list.any(include, glob.is_match(_, relative)) }
}

fn create_context_file(path: String, root: String) -> PackageFile {
  ContextFile(read_path: path, report_path: get_repo_relative_path(root, path))
}

/// Each file's offenses, placed on their lines, or its diagnostic when the
/// file could not be read or parsed.
fn add_outcomes(
  outcomes outcomes: List(FileOutcome),
  rules rules: List(Rule),
  run run: LintRun,
) -> LintRun {
  case outcomes {
    [] -> run
    [outcome, ..rest] ->
      add_outcomes(rest, rules, add_outcome(outcome, rules, run))
  }
}

fn add_outcome(
  outcome outcome: FileOutcome,
  rules rules: List(Rule),
  run run: LintRun,
) -> LintRun {
  case outcome.report {
    Ok(report) ->
      LintRun(
        ..run,
        located: list.append(
          run.located,
          list.map(report.offenses, offense_to_located(
            _,
            outcome.read_path,
            report.source,
            rules,
          )),
        ),
      )
    Error(error) ->
      LintRun(
        ..run,
        diagnostics: list.append(run.diagnostics, [
          format_lint_error(error, outcome.read_path),
        ]),
      )
  }
}

fn get_target_files(targets: List(String)) -> Expansion {
  case targets {
    [] -> Expansion(files: [], diagnostics: [])
    [first, ..rest] -> {
      let here = get_files(first)
      let others = get_target_files(rest)
      Expansion(
        files: list.append(here.files, others.files),
        diagnostics: list.append(here.diagnostics, others.diagnostics),
      )
    }
  }
}

/// The canonical form of a target path: its segments without the empty ones
/// and the single dots, joined with slashes. "." stays ".", ".." stays, and
/// an absolute path keeps its leading slash.
fn get_canonical_path(path: String) -> String {
  let absolute = string.starts_with(path, "/")
  let segments =
    path
    |> string.split("/")
    |> list.filter(is_path_segment)
  case segments {
    [] -> get_empty_target(absolute)
    _ -> segments_to_path(absolute, segments)
  }
}

fn is_path_segment(segment: String) -> Bool {
  segment != "" && segment != "."
}

fn get_empty_target(absolute: Bool) -> String {
  case absolute {
    True -> "/"
    False -> "."
  }
}

fn segments_to_path(absolute: Bool, segments: List(String)) -> String {
  case absolute {
    True -> "/" <> string.join(segments, "/")
    False -> string.join(segments, "/")
  }
}

/// Expands one target path into the files it stands for. A file is itself,
/// a directory is walked, and a path that is neither is a diagnostic.
fn get_files(target: String) -> Expansion {
  case simplifile.exists(filepath: target, follow_links: False) {
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
    Ok(False) ->
      Expansion([], [
        Diagnostic(path: target, place: None, message: "no such file or folder"),
      ])
    Ok(True) -> get_existing_files(target)
  }
}

/// A path that exists is a directory to walk or a file to lint; a stat that
/// fails is a diagnostic carrying the path.
fn get_existing_files(target: String) -> Expansion {
  case simplifile.is_directory(target) {
    Ok(True) -> {
      let walk = walk_directory(target, [])
      Expansion(files: walk.files, diagnostics: walk.diagnostics)
    }
    Ok(False) -> get_file(target)
    Error(cause) -> Expansion([], [create_read_diagnostic(target, cause)])
  }
}

/// An explicit file target is a Gleam file to lint or a diagnostic: the tool
/// lints Gleam source, and a file named otherwise is not linted.
fn get_file(target: String) -> Expansion {
  case string.ends_with(target, ".gleam") {
    True -> Expansion([target], [])
    False ->
      Expansion([], [
        Diagnostic(path: target, place: None, message: "not a Gleam file"),
      ])
  }
}

fn create_read_diagnostic(
  target: String,
  cause: simplifile.FileError,
) -> Diagnostic {
  Diagnostic(
    path: target,
    place: None,
    message: "could not read: " <> simplifile.describe_error(cause),
  )
}

/// A walked directory's fingerprint: the device and inode its stat reports.
/// Two paths with the same fingerprint are the same directory; walking it
/// twice would follow a symlink cycle forever.
type Stamp {
  Stamp(device: Int, inode: Int)
}

fn get_stamp(info: simplifile.FileInfo) -> Stamp {
  Stamp(device: info.dev, inode: info.inode)
}

/// Walks a directory for Gleam source, skipping the build artifacts, the
/// version control, hidden entries, and anything that is not `.gleam`. The
/// files are sorted, so runs are deterministic. A directory that cannot be
/// read is a diagnostic carrying the path, and the walk moves on to the next
/// target. The stamps are the directories already walked in this run: a
/// directory whose stamp appears again is a symlink cycle, and the walk
/// skips it.
fn walk_directory(directory: String, stamps: List(Stamp)) -> Walk {
  case simplifile.read_directory(at: directory) {
    Error(cause) -> Walk([], [create_read_diagnostic(directory, cause)], stamps)
    Ok(entries) -> walk_entries(directory, entries, stamps)
  }
}

/// The entries of one directory, each a file or a directory to walk. The
/// build artifacts are skipped only at a package root, so the root check
/// runs once, and only when an entry has an artifact name. A root check that
/// fails is a diagnostic, and the walk treats the directory as not a root.
fn walk_entries(
  directory directory: String,
  entries entries: List(String),
  stamps stamps: List(Stamp),
) -> Walk {
  case list.any(entries, list.contains(skipped_directories, _)) {
    False -> walk_sorted(directory, entries, False, Walk([], [], stamps))
    True -> walk_with_root_check(directory, entries, stamps)
  }
}

fn walk_with_root_check(
  directory directory: String,
  entries entries: List(String),
  stamps stamps: List(Stamp),
) -> Walk {
  case is_package_root(directory) {
    Ok(is_root) ->
      walk_sorted(directory, entries, is_root, Walk([], [], stamps))
    Error(cause) -> {
      let diagnostic =
        create_read_diagnostic(get_entry_path(directory, "gleam.toml"), cause)
      walk_sorted(directory, entries, False, Walk([], [diagnostic], stamps))
    }
  }
}

fn walk_sorted(
  directory directory: String,
  entries entries: List(String),
  is_root is_root: Bool,
  walk walk: Walk,
) -> Walk {
  let walked = add_entries(directory, entries, is_root, walk)
  Walk(..walked, files: list.sort(walked.files, string.compare))
}

fn add_entries(
  directory directory: String,
  entries entries: List(String),
  is_root is_root: Bool,
  walk walk: Walk,
) -> Walk {
  case entries {
    [] -> walk
    [entry, ..rest] -> {
      let found = add_entry(directory, entry, is_root, walk.stamps)
      add_entries(
        directory,
        rest,
        is_root,
        Walk(
          files: list.append(walk.files, found.files),
          diagnostics: list.append(walk.diagnostics, found.diagnostics),
          stamps: found.stamps,
        ),
      )
    }
  }
}

/// An entry's path: the directory joined with the entry, except that the
/// repo root "." contributes no prefix, so the config's excludes, which are
/// relative to the repo root, match walked paths too.
fn get_entry_path(directory: String, entry: String) -> String {
  case directory {
    "." -> entry
    _ -> directory <> "/" <> entry
  }
}

/// One entry of a directory: a subdirectory to walk, a Gleam file to keep,
/// and everything else dropped. Hidden entries are skipped anywhere. The
/// build artifacts are skipped only at a package root, where build, ebin,
/// gen, _build, and deps are the package's own artifacts; a directory with
/// an artifact name elsewhere is source like any other.
fn add_entry(
  directory directory: String,
  entry entry: String,
  is_root is_root: Bool,
  stamps stamps: List(Stamp),
) -> Walk {
  case
    string.starts_with(entry, ".")
    || { is_root && list.contains(skipped_directories, entry) }
  {
    True -> Walk([], [], stamps)
    False -> walk_entry(get_entry_path(directory, entry), entry, stamps)
  }
}

/// Whether the directory holds a gleam.toml. A check that fails is passed
/// up, so the walk reports it instead of guessing.
fn is_package_root(directory: String) -> Result(Bool, simplifile.FileError) {
  simplifile.exists(filepath: directory <> "/gleam.toml", follow_links: False)
}

/// A kept entry is a directory to walk or a Gleam file to keep; a stat that
/// fails is a diagnostic carrying the entry's path, and the walk continues
/// over the entries beside it.
fn walk_entry(
  path path: String,
  entry entry: String,
  stamps stamps: List(Stamp),
) -> Walk {
  case simplifile.file_info(path) {
    Error(cause) -> Walk([], [create_read_diagnostic(path, cause)], stamps)
    Ok(info) -> walk_entry_info(path, entry, info, stamps)
  }
}

fn walk_entry_info(
  path path: String,
  entry entry: String,
  info info: simplifile.FileInfo,
  stamps stamps: List(Stamp),
) -> Walk {
  case simplifile.file_info_type(info) {
    simplifile.Directory -> walk_subdirectory(path, get_stamp(info), stamps)
    _ -> Walk(get_gleam_file(path, entry), [], stamps)
  }
}

/// The subdirectory joins the walk unless its fingerprint says it was
/// already walked through another path: that is a symlink cycle, and the
/// walk skips it instead of following it forever.
fn walk_subdirectory(
  path path: String,
  stamp stamp: Stamp,
  stamps stamps: List(Stamp),
) -> Walk {
  case list.contains(stamps, stamp) {
    True -> Walk([], [], stamps)
    False -> walk_directory(path, [stamp, ..stamps])
  }
}

fn get_gleam_file(path: String, entry: String) -> List(String) {
  case string.ends_with(entry, ".gleam") {
    True -> [path]
    False -> []
  }
}

/// Lints every file that the config does not exclude, keeping the offenses
/// and the diagnostics apart. The excludes match the path relative to the
/// repo root, where the config lives, not the path the target spelled.
/// The path relative to the repo root: the root and its slash dropped from
/// the front. The root "." leaves the path as it is. Every linted path
/// starts with the root: discovery finds the root at the target or among its
/// ancestors, and every file is the target joined with walked entries, so
/// the strip always lands on the root's boundary.
fn get_repo_relative_path(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> string.drop_start(path, string.length(root) + 1)
  }
}

/// Places one offense on its line and grapheme column, with the link of the
/// rule that found it. A nolint offense has no rule, so it has no link.
fn offense_to_located(
  offense offense: Offense,
  path path: String,
  source source: String,
  rules rules: List(Rule),
) -> Located {
  let #(line, column) = byte_to_position(source, offense.span.start)
  Located(
    path: path,
    line: line,
    column: column,
    rule: offense.rule,
    severity: offense.severity,
    message: offense.message,
    standards_url: get_standards_url(rules, offense.rule),
  )
}

fn get_standards_url(rules: List(Rule), name: String) -> Option(String) {
  list.find(rules, has_name(_, name))
  |> option.from_result
  |> option.map(dream_quality.get_standards_url)
}

fn format_severity(chosen: Severity) -> String {
  case chosen {
    severity.Error -> "error"
    severity.Warn -> "warn"
    severity.Off -> "off"
  }
}

/// A diagnostic from the engine's error. The typed cause says what went
/// wrong; the path is the one the target named, so the diagnostic matches
/// the offenses of the same file. Every error the engine returns carries
/// its cause, and the shared error's own message is the fallback.
fn format_lint_error(
  error: DreamError(StandardsError),
  path: String,
) -> Diagnostic {
  cause(error)
  |> option.map(format_standards_error(_, path))
  |> option.unwrap(Diagnostic(path: path, place: None, message: message(error)))
}

fn format_standards_error(error: StandardsError, path: String) -> Diagnostic {
  case error {
    FileUnreadable(cause:, ..) -> create_read_diagnostic(path, cause)
    SourceUnparseable(line:, column:, cause:, ..) ->
      Diagnostic(
        path: path,
        place: Some(Place(line:, column:)),
        message: "could not parse: " <> format_parse_error(cause),
      )
  }
}

fn format_parse_error(error: glance.Error) -> String {
  case error {
    glance.UnexpectedToken(token:, ..) ->
      "unexpected token \"" <> token.to_source(token) <> "\""
    glance.UnexpectedEndOfInput -> "unexpected end of file"
  }
}

/// A diagnostic from an error in finding the package, with the path that
/// the error names.
fn format_discovery_error(error: discovery.DiscoveryError) -> Diagnostic {
  let #(path, text) = discovery.format_error(error)
  Diagnostic(path: path, place: None, message: text)
}

/// The sorted offenses and the diagnostics become the output and the exit
/// code: diagnostics mean 2, otherwise offenses mean 1 — and a warning-only
/// run means 1 only when the config's warn_fails is on.
fn create_outcome(
  json_output json_output: Bool,
  warn_fails warn_fails: Bool,
  rules rules: List(Rule),
  diagnostics diagnostics: List(Diagnostic),
  located located: List(Located),
) -> CliOutcome {
  let sorted = list.sort(located, get_located_order)
  let sorted_diagnostics = list.sort(diagnostics, get_diagnostic_order)
  let exit_code = case sorted_diagnostics {
    [] -> get_offense_exit_code(sorted, warn_fails)
    _ -> 2
  }
  let output = case json_output {
    True -> serialize_report(rules, sorted_diagnostics, sorted)
    False -> format_report(sorted_diagnostics, sorted)
  }
  CliOutcome(exit_code: exit_code, output: output)
}

/// With no diagnostics, an error offense means 1, a warning offense means 1
/// only with warn_fails on, and a clean run means 0.
fn get_offense_exit_code(sorted: List(Located), warn_fails: Bool) -> Int {
  case sorted, warn_fails || list.any(sorted, is_error_offense) {
    [], _ -> 0
    _, True -> 1
    _, False -> 0
  }
}

fn is_error_offense(item: Located) -> Bool {
  item.severity == severity.Error
}

/// The diagnostics sort by the path they name, then by message: the same
/// discipline as the offenses, so a run is deterministic.
fn get_diagnostic_order(a: Diagnostic, b: Diagnostic) -> order.Order {
  string.compare(a.path, b.path)
  |> order.break_tie(string.compare(a.message, b.message))
}

/// The sort order is path, then line, then column, then message. Two
/// offenses of different rules never start at one place, so the message is
/// what tells apart the nolint offenses of one comment.
fn get_located_order(a: Located, b: Located) -> order.Order {
  string.compare(a.path, b.path)
  |> order.break_tie(int.compare(a.line, b.line))
  |> order.break_tie(int.compare(a.column, b.column))
  |> order.break_tie(string.compare(a.message, b.message))
  |> order.break_tie(string.compare(a.rule, b.rule))
}

/// The human form: one diagnostic per line, then one offense per line as
/// path:line:column: [Rule: severity] message, then the summary.
fn format_report(
  diagnostics: List(Diagnostic),
  located: List(Located),
) -> String {
  let summary = int.to_string(list.length(located)) <> " offense(s)"
  let diagnostic_summary = case diagnostics {
    [] -> []
    _ -> [int.to_string(list.length(diagnostics)) <> " diagnostic(s)"]
  }
  [
    list.map(diagnostics, format_diagnostic),
    list.map(located, format_located),
    [summary],
    diagnostic_summary,
  ]
  |> list.flatten
  |> string.join("\n")
}

fn format_diagnostic(diagnostic: Diagnostic) -> String {
  case diagnostic.path, diagnostic.place {
    "", _ -> diagnostic.message
    path, None -> path <> ": " <> diagnostic.message
    path, Some(place) ->
      path
      <> ":"
      <> int.to_string(place.line)
      <> ":"
      <> int.to_string(place.column)
      <> ": "
      <> diagnostic.message
  }
}

fn format_located(item: Located) -> String {
  item.path
  <> ":"
  <> int.to_string(item.line)
  <> ":"
  <> int.to_string(item.column)
  <> ": ["
  <> item.rule
  <> ": "
  <> format_severity(item.severity)
  <> "] "
  <> item.message
}

/// The JSON form: the schema version, the diagnostics, and the offenses,
/// in the same order as the human form.
fn serialize_report(
  rules rules: List(Rule),
  diagnostics diagnostics: List(Diagnostic),
  located located: List(Located),
) -> String {
  json.object([
    #("schema_version", json.int(json_schema_version)),
    #("rules", json.array(from: rules, of: rule_to_json)),
    #("diagnostics", json.array(from: diagnostics, of: diagnostic_to_json)),
    #("offenses", json.array(from: located, of: located_to_json)),
  ])
  |> json.to_string
}

/// A rule as the run has it: what an offense's rule name stands for.
fn rule_to_json(rule: Rule) -> json.Json {
  json.object([
    #("name", json.string(dream_quality.get_name(rule))),
    #(
      "severity",
      json.string(format_severity(dream_quality.get_severity(rule))),
    ),
    #("scope", json.string(serialize_scope(dream_quality.get_scope(rule)))),
    #(
      "include",
      json.array(from: dream_quality.get_include(rule), of: json.string),
    ),
    #(
      "exclude",
      json.array(from: dream_quality.get_exclude(rule), of: json.string),
    ),
    #(
      "settings",
      json.object(list.map(
        dream_quality.get_setting_values(rule),
        setting_to_json,
      )),
    ),
    #("standards_url", json.string(dream_quality.get_standards_url(rule))),
  ])
}

fn serialize_scope(scope: Scope) -> String {
  case scope {
    EachFile -> "each_file"
    AllFiles -> "all_files"
  }
}

fn setting_to_json(value: SettingValue) -> #(String, json.Json) {
  case value {
    IntValue(value: number, ..) -> #(
      dream_quality.get_setting_name(value),
      json.int(number),
    )
  }
}

fn diagnostic_to_json(diagnostic: Diagnostic) -> json.Json {
  json.object([
    #("path", json.string(diagnostic.path)),
    #("line", json.nullable(get_place_line(diagnostic.place), json.int)),
    #("column", json.nullable(get_place_column(diagnostic.place), json.int)),
    #("message", json.string(diagnostic.message)),
  ])
}

fn get_place_line(place: Option(Place)) -> Option(Int) {
  case place {
    Some(Place(line:, ..)) -> Some(line)
    None -> None
  }
}

fn get_place_column(place: Option(Place)) -> Option(Int) {
  case place {
    Some(Place(column:, ..)) -> Some(column)
    None -> None
  }
}

fn located_to_json(item: Located) -> json.Json {
  json.object([
    #("path", json.string(item.path)),
    #("line", json.int(item.line)),
    #("column", json.int(item.column)),
    #("rule", json.string(item.rule)),
    #("severity", json.string(format_severity(item.severity))),
    #("message", json.string(item.message)),
    #("standards_url", json.nullable(item.standards_url, json.string)),
  ])
}
