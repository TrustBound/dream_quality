//// The command line: arguments in, output and an exit code out. The
//// functions here are pure, except `run_command`, which reads the
//// arguments, prints the output and halts with the exit code of the run.
////
//// The command reads the word and the flags, makes one `RunResult`, and a
//// reporter makes the text. The exit code is 0 when each rule ran and found
//// nothing that fails the run, 1 for a problem that fails the run, and 2
//// when a part of the run did not happen: a wrong argument, a problem of the
//// rules or the reporters, a file that cannot be read, or a file that does
//// not parse. A file that does not parse is a diagnostic with its path, and
//// the run goes on over the other files. The console is the edge of the
//// system, so this module turns typed errors into text.

import dream_errors.{type Error as DreamError, cause, message}
import dream_quality.{
  type FileOutcome, type Offense, type PackageFile, type QualityError, type Rule,
  type RuleProblem, type RuleRun, type Scope, type SettingValue, AllFiles,
  BadExampleNotReported, CheckedFile, ContextFile, DuplicateRule, EachFile,
  ExampleUnparseable, FileUnreadable, GoodExampleReported, IntValue,
  InvalidRuleName, NoRuleToSet, PlaceOutsideFile, ReservedRuleName,
  ScopeNotAllowed, SettingBelowMinimum, SourceUnparseable, byte_to_position,
}
import dream_quality/internal/discovery
import dream_quality/internal/glob
import dream_quality/internal/report/agent
import dream_quality/internal/report/lines
import dream_quality/internal/report/terminal
import dream_quality/reporter.{type Reporter}
import dream_quality/result.{
  type Diagnostic, type Place, type Problem, type RuleResult, type RunResult,
  Diagnostic, Place, Problem, RuleResult,
} as run_result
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
/// version travels with the output so a consumer can tell.
pub const json_schema_version = 1

/// One run's result: the process exit code and the output to print.
pub type CliOutcome {
  /// The outcome of one run.
  CliOutcome(
    /// 0 when each rule ran and found nothing that fails the run, 1 for a
    /// problem that fails the run, and 2 when a part of the run did not
    /// happen.
    exit_code: Int,
    /// The text that the command prints.
    output: String,
  )
}

/// The parsed command line: the word `explain` with its rule names, the
/// switches, the values of `--only` and `--reporter`, and the paths. A
/// value flag keeps each value that it got, so a second one is an error
/// and not a silent choice.
type Parsed {
  Parsed(
    explain: Bool,
    names: List(String),
    help: Bool,
    json: Bool,
    quiet: Bool,
    times: Bool,
    only: List(String),
    reporters: List(String),
    paths: List(String),
  )
}

/// The form of the output: the JSON form, or the text of a reporter.
type Output {
  JsonOutput
  ReporterOutput(reporter: Reporter)
}

/// What the command line asked for, beside the files: the output, the
/// switches, and the rule of `--only`.
type Request {
  Request(output: Output, quiet: Bool, timed: Bool, only: List(String))
}

/// The lint so far: the problems and the diagnostics.
type LintRun {
  LintRun(problems: List(Problem), diagnostics: List(Diagnostic))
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

/// The directories a walk never enters: build artifacts and version
/// control, not source.
const skipped_directories = ["build", "ebin", "gen", "_build", ".git", "deps"]

/// Runs the command line over the arguments with the rules, the settings
/// and the reporters of `standards`, and returns the exit code and the
/// output. It prints nothing. `command.run_command` prints the output and
/// halts with the exit code.
///
/// Before it reads a file, the run checks the command line, the rules and
/// the reporters, and it stops with exit code 2 when no rule is on. When a
/// rule with the scope `AllFiles` is on, the run reads every Gleam file of
/// the package that the `exclude` of the run does not cover. The paths of
/// the run choose only which files report problems.
pub fn run_with(arguments: List(String), standards: Standards) -> CliOutcome {
  case parse_arguments(arguments) {
    Error(problem) ->
      stop_run(
        Request(
          output: get_requested_output(arguments, standards),
          quiet: False,
          timed: False,
          only: [],
        ),
        standards,
        [create_message_diagnostic(problem)],
      )
    Ok(parsed) -> run_parsed(parsed, standards)
  }
}

/// The usage text: what the tool takes and what its exit codes mean.
fn format_help() -> String {
  "dream_quality — a linter for any team's coding standards in Gleam.\n"
  <> "\n"
  <> "Usage: dream_quality [options] [paths...] [-- paths...]\n"
  <> "       dream_quality explain RULE\n"
  <> "\n"
  <> "Words:\n"
  <> "  explain RULE       Show what a rule checks, its settings, its why and its link.\n"
  <> "\n"
  <> "Options:\n"
  <> "  --only=RULE        Run only this rule. The output names the rules that did not run.\n"
  <> "  --reporter=NAME    Choose the output: terminal (the default), agent, or a reporter of the team.\n"
  <> "  --quiet            Leave out the why of each rule.\n"
  <> "  --times            Show the time and the files of each rule.\n"
  <> "  --json             Print the JSON form: the rules, the diagnostics and the problems.\n"
  <> "  --help             Show this help. -h is a synonym.\n"
  <> "  --                 End the options; every argument after it is a path.\n"
  <> "\n"
  <> "Paths are files or directories to lint. Command line paths replace the\n"
  <> "paths that the run's standards set; with neither, the package root is\n"
  <> "the target.\n"
  <> "\n"
  <> "Exit codes:\n"
  <> "  0  each rule ran, and found nothing that fails the run\n"
  <> "  1  a problem at severity error, or a warning with warn_fails on\n"
  <> "  2  a part of the run did not happen: a wrong argument, a problem of the\n"
  <> "     rules or the reporters, no rule that is on, or a file that cannot be\n"
  <> "     read or parsed\n"
}

/// The output that the arguments ask for, also when they do not parse:
/// the JSON form for `--json` before the separator, the reporter that a
/// `--reporter=<name>` names when the name is known, and else the terminal.
/// So a run that stops on a wrong argument says so in the form that was
/// asked for.
fn get_requested_output(
  arguments: List(String),
  standards: Standards,
) -> Output {
  let #(before, _) = parse_separator(arguments)
  case list.contains(before, "--json") {
    True -> JsonOutput
    False ->
      before
      |> list.filter_map(get_reporter_value)
      |> list.filter_map(find_reporter(_, standards))
      |> list.first
      |> result.map(ReporterOutput)
      |> result.unwrap(ReporterOutput(get_terminal_reporter()))
  }
}

fn get_reporter_value(argument: String) -> Result(String, Nil) {
  case argument {
    "--reporter=" <> name -> Ok(name)
    _ -> Error(Nil)
  }
}

/// The reporters of the tool, then the reporters of the team. A reporter of
/// the team with the name of a reporter of the tool never wins, and the run
/// says so before it starts.
fn get_known_reporters(standards: Standards) -> List(Reporter) {
  [
    get_terminal_reporter(),
    get_agent_reporter(),
    ..standards.get_reporters(standards)
  ]
}

fn get_terminal_reporter() -> Reporter {
  reporter.create_reporter(name: "terminal", format: terminal.format_terminal)
}

fn get_agent_reporter() -> Reporter {
  reporter.create_reporter(name: "agent", format: agent.format_agent)
}

fn find_reporter(name: String, standards: Standards) -> Result(Reporter, Nil) {
  list.find(get_known_reporters(standards), has_reporter_name(_, name))
}

fn has_reporter_name(chosen: Reporter, name: String) -> Bool {
  reporter.get_name(chosen) == name
}

fn create_message_diagnostic(message: String) -> Diagnostic {
  Diagnostic(path: "", place: None, message: message)
}

/// Splits the arguments at the first `--`, then parses the word and the
/// flags. A flag that is not the tool's is an error, not a silently ignored
/// argument. With the word `explain`, the plain arguments before the
/// separator are rule names.
fn parse_arguments(arguments: List(String)) -> Result(Parsed, String) {
  let #(before, after) = parse_separator(arguments)
  let #(explain, flags) = case before {
    ["explain", ..rest] -> #(True, rest)
    _ -> #(False, before)
  }
  use parsed <- result.try(parse_flags(flags, Parsed(..empty_parsed, explain:)))
  let parsed = case explain {
    True -> Parsed(..parsed, names: parsed.paths, paths: after)
    False -> Parsed(..parsed, paths: list.append(parsed.paths, after))
  }
  check_parsed(parsed)
}

const empty_parsed =
  Parsed(
    explain: False,
    names: [],
    help: False,
    json: False,
    quiet: False,
    times: False,
    only: [],
    reporters: [],
    paths: [],
  )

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

/// The flags. The switches set their field, `--only=` and `--reporter=`
/// keep their value, a bare argument is a path, and anything else starting
/// with a dash is an unknown option: an option is never a path. The lists
/// gather in reverse and turn around at the end.
fn parse_flags(
  arguments: List(String),
  parsed: Parsed,
) -> Result(Parsed, String) {
  case arguments {
    [] ->
      Ok(
        Parsed(
          ..parsed,
          paths: list.reverse(parsed.paths),
          only: list.reverse(parsed.only),
          reporters: list.reverse(parsed.reporters),
        ),
      )
    ["--json", ..rest] -> parse_flags(rest, Parsed(..parsed, json: True))
    ["--quiet", ..rest] -> parse_flags(rest, Parsed(..parsed, quiet: True))
    ["--times", ..rest] -> parse_flags(rest, Parsed(..parsed, times: True))
    ["--help", ..rest] | ["-h", ..rest] ->
      parse_flags(rest, Parsed(..parsed, help: True))
    ["--only=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, only: [name, ..parsed.only]))
    ["--reporter=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, reporters: [name, ..parsed.reporters]))
    ["--only", ..] -> Error(only_needs_name)
    ["--reporter", ..] -> Error(reporter_needs_name)
    [first, ..rest] -> parse_plain_argument(first, rest, parsed)
  }
}

const only_needs_name =
  "--only needs a rule name after =, such as --only=Lint.NoNestedCase"

const reporter_needs_name =
  "--reporter needs a name after =, such as --reporter=agent"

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

/// The flags must make sense together. `--help` answers with the usage
/// text whatever else is there.
fn check_parsed(parsed: Parsed) -> Result(Parsed, String) {
  case parsed.help {
    True -> Ok(parsed)
    False -> {
      use _ <- result.try(check_explain(parsed))
      use _ <- result.try(check_values(
        parsed.only,
        flag: "--only can name one rule",
        empty: only_needs_name,
      ))
      use _ <- result.try(check_values(
        parsed.reporters,
        flag: "--reporter can name one reporter",
        empty: reporter_needs_name,
      ))
      use _ <- result.try(check_json(parsed))
      Ok(parsed)
    }
  }
}

/// `explain` prints one rule, so it takes one name, and no flag or path.
fn check_explain(parsed: Parsed) -> Result(Nil, String) {
  let has_flag =
    parsed.json
    || parsed.quiet
    || parsed.times
    || parsed.only != []
    || parsed.reporters != []
    || parsed.paths != []
  case parsed.explain, parsed.names, has_flag {
    False, _, _ -> Ok(Nil)
    True, _, True -> Error("explain takes one rule name, and no flag or path")
    True, [], False ->
      Error("explain needs a rule name, such as explain Lint.NoNestedCase")
    True, [_], False -> Ok(Nil)
    True, _, False -> Error("explain takes one rule name")
  }
}

/// A value flag names one thing, and the value is not empty.
fn check_values(
  values values: List(String),
  flag flag: String,
  empty empty: String,
) -> Result(Nil, String) {
  case values {
    [] -> Ok(Nil)
    [""] -> Error(empty)
    [_] -> Ok(Nil)
    _ ->
      Error(
        flag
        <> ", and it is given "
        <> int.to_string(list.length(values))
        <> " times",
      )
  }
}

/// The JSON form is the whole result, so it has no reporter, and nothing to
/// make quieter or to time.
fn check_json(parsed: Parsed) -> Result(Nil, String) {
  case parsed.json, parsed.reporters, parsed.quiet, parsed.times {
    False, _, _, _ -> Ok(Nil)
    True, [_, ..], _, _ ->
      Error("--json and --reporter do not go together: choose one of them")
    True, _, True, _ ->
      Error(
        "--quiet changes the text of a reporter, so it does not go with --json",
      )
    True, _, _, True ->
      Error(
        "--times changes the text of a reporter, so it does not go with --json",
      )
    True, [], False, False -> Ok(Nil)
  }
}

/// The help switch answers with the usage text; `explain` describes one
/// rule; the rest checks the rules, finds the package and lints every file
/// it resolves to.
fn run_parsed(parsed: Parsed, standards: Standards) -> CliOutcome {
  case parsed.help, parsed.explain {
    True, _ -> CliOutcome(exit_code: 0, output: format_help())
    False, True -> run_explain(parsed.names, standards)
    False, False -> run_checked(parsed, standards)
  }
}

/// The rule as the run has it: its severity, scope, files and settings, its
/// description, its why and its link. An unknown name is an error, like an
/// unknown option.
fn run_explain(names: List(String), standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  let name = string.concat(names)
  case list.find(rules, has_name(_, name)) {
    Ok(rule) -> CliOutcome(exit_code: 0, output: format_rule(rule))
    Error(Nil) ->
      stop_run(
        Request(
          output: ReporterOutput(get_terminal_reporter()),
          quiet: False,
          timed: False,
          only: [],
        ),
        standards,
        [create_message_diagnostic(format_unknown_rule(name, rules))],
      )
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  dream_quality.get_name(rule) == name
}

/// An unknown rule name. Names tell capitals apart, so a name that differs
/// only in capitals names the rule that the standards have.
fn format_unknown_rule(name: String, rules: List(Rule)) -> String {
  let lower = string.lowercase(name)
  case list.find(rules, has_lowercase_name(_, lower)) {
    Ok(rule) ->
      "unknown rule: "
      <> name
      <> ". The standards have "
      <> dream_quality.get_name(rule)
      <> ", and a rule name tells capitals apart"
    Error(Nil) -> "unknown rule: " <> name
  }
}

fn has_lowercase_name(rule: Rule, lower: String) -> Bool {
  string.lowercase(dream_quality.get_name(rule)) == lower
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
    option.values([dream_quality.get_why(rule), dream_quality.get_link(rule)]),
  ]
  |> list.flatten
  |> list.map(lines.join_lines)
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

/// The rules, the reporters and the rule of `--only` must be valid before
/// any file is read, and a rule must be on.
fn run_checked(parsed: Parsed, standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  let #(output, output_problems) = resolve_output(parsed, standards)
  let request =
    Request(
      output: output,
      quiet: parsed.quiet,
      timed: parsed.times,
      only: parsed.only,
    )
  let problems =
    list.flatten([
      get_rule_problems(standards),
      get_reporter_problems(standards),
      output_problems,
      get_only_problems(parsed.only, rules),
    ])
  case problems, list.any(rules, is_on) {
    [], True -> run_discovered(request, standards, parsed.paths)
    [], False -> stop_run(request, standards, [no_rule_diagnostic])
    _, _ -> stop_run(request, standards, problems)
  }
}

fn get_rule_problems(standards: Standards) -> List(Diagnostic) {
  case standards.validate_standards(standards) {
    Ok(Nil) -> []
    Error(problems) -> list.map(problems, format_rule_problem)
  }
}

/// The output that the flags chose. An unknown reporter is a diagnostic,
/// and the terminal then says so.
fn resolve_output(
  parsed: Parsed,
  standards: Standards,
) -> #(Output, List(Diagnostic)) {
  case parsed.json, parsed.reporters {
    True, _ -> #(JsonOutput, [])
    False, [name] -> resolve_reporter(name, standards)
    False, _ -> #(ReporterOutput(get_terminal_reporter()), [])
  }
}

fn resolve_reporter(
  name: String,
  standards: Standards,
) -> #(Output, List(Diagnostic)) {
  case find_reporter(name, standards) {
    Ok(found) -> #(ReporterOutput(found), [])
    Error(Nil) -> #(ReporterOutput(get_terminal_reporter()), [
      create_message_diagnostic(
        "unknown reporter: "
        <> name
        <> ". The reporters are "
        <> string.join(
          list.map(get_known_reporters(standards), reporter.get_name),
          ", ",
        ),
      ),
    ])
  }
}

/// A reporter of the team needs a name that `--reporter=` can take, that
/// is not the name of a reporter of the tool, and that no other reporter
/// has.
fn get_reporter_problems(standards: Standards) -> List(Diagnostic) {
  let names = list.map(standards.get_reporters(standards), reporter.get_name)
  list.flatten([
    list.filter_map(names, get_reporter_name_problem),
    names
      |> list.filter(is_repeated(_, names))
      |> list.unique
      |> list.map(create_repeated_reporter_diagnostic),
  ])
}

fn get_reporter_name_problem(name: String) -> Result(Diagnostic, Nil) {
  case name, is_reporter_name(name) {
    "terminal", _ | "agent", _ ->
      Ok(create_message_diagnostic(
        "the reporter name "
        <> name
        <> " is the tool's own: give the reporter of the team another name",
      ))
    _, True -> Error(Nil)
    _, False ->
      Ok(create_message_diagnostic(
        "the reporter name \""
        <> name
        <> "\" can hold only letters, digits, _ and -, and must not be empty",
      ))
  }
}

fn is_reporter_name(name: String) -> Bool {
  name != "" && list.all(string.to_graphemes(name), is_reporter_character)
}

fn is_reporter_character(character: String) -> Bool {
  string.contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-",
    character,
  )
}

fn is_repeated(name: String, names: List(String)) -> Bool {
  list.count(names, is_same_text(_, name)) > 1
}

fn is_same_text(a: String, b: String) -> Bool {
  a == b
}

fn create_repeated_reporter_diagnostic(name: String) -> Diagnostic {
  create_message_diagnostic(
    "two reporters are named " <> name <> ": give one of them another name",
  )
}

/// The rule of `--only` must be a rule of the standards, with its name
/// in the same capitals, and it must be on.
fn get_only_problems(
  only: List(String),
  rules: List(Rule),
) -> List(Diagnostic) {
  case only {
    [name] -> get_only_rule_problems(name, rules)
    _ -> []
  }
}

fn get_only_rule_problems(name: String, rules: List(Rule)) -> List(Diagnostic) {
  case list.find(rules, has_name(_, name)) {
    Ok(rule) -> get_off_only_problems(rule)
    Error(Nil) -> [
      create_message_diagnostic(
        "--only names an " <> format_unknown_rule(name, rules),
      ),
    ]
  }
}

fn get_off_only_problems(rule: Rule) -> List(Diagnostic) {
  case is_on(rule) {
    True -> []
    False -> [
      create_message_diagnostic(
        "--only names "
        <> dream_quality.get_name(rule)
        <> ", which is off in the standards: turn it on with set_severity to run it alone",
      ),
    ]
  }
}

/// A run that stopped before it read a file: its diagnostics, in the
/// output that was asked for.
fn stop_run(
  request request: Request,
  standards standards: Standards,
  diagnostics diagnostics: List(Diagnostic),
) -> CliOutcome {
  create_result(request:, standards:, rules: [], lint: LintRun([], diagnostics))
  |> finish_run(request, standards)
}

/// The result of a run, with the rules that are off in the standards, the
/// rules that `--only` left out, and the switches of the command line.
fn create_result(
  request request: Request,
  standards standards: Standards,
  rules rules: List(RuleResult),
  lint lint: LintRun,
) -> RunResult {
  let all = standards.get_rules(standards)
  run_result.create_run_result(
    rules: rules,
    problems: lint.problems,
    diagnostics: lint.diagnostics,
  )
  |> run_result.set_off_rules(get_off_names(all))
  |> run_result.set_rules_not_run(get_names_not_run(all, request.only))
  |> run_result.set_warn_fails(standards.get_warn_fails(standards))
  |> run_result.set_quiet(request.quiet)
  |> run_result.set_timed(request.timed)
}

fn get_off_names(rules: List(Rule)) -> List(String) {
  rules
  |> list.filter(is_off)
  |> list.map(dream_quality.get_name)
}

fn is_off(rule: Rule) -> Bool {
  !is_on(rule)
}

/// With `--only` for a rule that is on, each other rule that is on did
/// not run.
fn get_names_not_run(rules: List(Rule), only: List(String)) -> List(String) {
  case only, list.any(rules, is_on_with_name(_, only)) {
    [name], True ->
      rules
      |> list.filter(is_on)
      |> list.map(dream_quality.get_name)
      |> list.filter(is_other_name(_, name))
    _, _ -> []
  }
}

fn is_on_with_name(rule: Rule, only: List(String)) -> Bool {
  is_on(rule) && [dream_quality.get_name(rule)] == only
}

fn is_other_name(name: String, chosen: String) -> Bool {
  name != chosen
}

/// The output and the exit code of a result.
fn finish_run(
  run run: RunResult,
  request request: Request,
  standards standards: Standards,
) -> CliOutcome {
  let output = case request.output {
    JsonOutput -> serialize_report(standards.get_rules(standards), run)
    ReporterOutput(chosen) -> reporter.format_result(chosen, run)
  }
  CliOutcome(exit_code: run_result.get_exit_code(run), output: output)
}

/// A run with no rule that is on checks nothing, so it must not look clean.
const no_rule_diagnostic =
  Diagnostic(
    path: "",
    place: None,
    message: "No rule is on, so nothing was checked. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.",
  )

fn is_on(rule: Rule) -> Bool {
  dream_quality.get_severity(rule) != severity.Off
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
      <> "\" must have the form Department.Name, with only letters, digits and underscores in each part"
    ReservedRuleName(name:) ->
      "the rule name \""
      <> name
      <> "\" is reserved: the tool reports the problems of nolint comments under it, so give the rule another name"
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
    ExampleUnparseable(rule:, path:) ->
      rule <> ": the example " <> path <> " does not parse"
    BadExampleNotReported(rule:, path:) ->
      rule
      <> " finds nothing in the bad source of its example "
      <> path
      <> ": correct the check or the example"
    GoodExampleReported(rule:, path:) ->
      rule
      <> " reports the good source of its example "
      <> path
      <> ": correct the check or the example"
  }
  Diagnostic(path: "", place: None, message: message)
}

/// Canonicalizes the targets, finds the package, then lints every file they
/// resolve to. With `--only`, every other rule is off for this run, so it
/// neither runs nor makes a `nolint` comment for it unknown or stale.
fn run_discovered(
  request request: Request,
  standards standards: Standards,
  paths paths: List(String),
) -> CliOutcome {
  let paths = list.map(paths, get_canonical_path)
  let rules = get_run_rules(standards.get_rules(standards), request.only)
  case discovery.get_package_root(paths) {
    Error(error) ->
      stop_run(request, standards, [format_discovery_error(error)])
    Ok(root) ->
      run_package(PackageRun(root:, standards:, rules:, request:), paths)
  }
}

fn get_run_rules(rules: List(Rule), only: List(String)) -> List(Rule) {
  case only {
    [name] -> list.map(rules, turn_off_other(_, name))
    _ -> rules
  }
}

fn turn_off_other(rule: Rule, name: String) -> Rule {
  case dream_quality.get_name(rule) == name {
    True -> rule
    False -> dream_quality.set_severity(rule, severity.Off)
  }
}

/// What every step of a run over one package shares.
type PackageRun {
  PackageRun(
    root: String,
    standards: Standards,
    rules: List(Rule),
    request: Request,
  )
}

/// Resolves the target paths, reads every file of the run, then runs the
/// rules. Command line paths replace the paths of the standards; with
/// neither, the package root is the target. The files that the targets
/// expand to report problems. When a rule with the scope `AllFiles` is on,
/// the rest of the package is read too, so that the rule sees every module;
/// those files report nothing. Every path pattern must match a file of the
/// package.
fn run_package(
  run run: PackageRun,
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
  let outcome = dream_quality.run_rules_on_package(files, run.rules)
  let lint = add_outcomes(outcome.files, LintRun(problems: [], diagnostics: []))
  create_result(
    request: run.request,
    standards: run.standards,
    rules: list.filter_map(outcome.rules, create_rule_result(_, run.rules)),
    lint: LintRun(
      problems: lint.problems,
      diagnostics: list.flatten([
        expansion.diagnostics,
        walked.diagnostics,
        get_pattern_diagnostics(run, package_files),
        get_coverage_diagnostics(run, expansion, checked, package_files),
        lint.diagnostics,
      ]),
    ),
  )
  |> finish_run(run.request, run.standards)
}

/// The rule of a rule run, with its files and its time.
fn create_rule_result(
  work: RuleRun,
  rules: List(Rule),
) -> Result(RuleResult, Nil) {
  rules
  |> list.find(has_name(_, work.name))
  |> result.map(add_rule_work(_, work))
}

fn add_rule_work(rule: Rule, work: RuleRun) -> RuleResult {
  RuleResult(rule: rule, files: work.files, microseconds: work.microseconds)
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

/// A run that checks nothing must not look clean. With no file to check,
/// the run says so, unless a path already gave a diagnostic. Otherwise each
/// rule that is on must cover a file of the package: a file outside the
/// `exclude` of the run, inside the `include` of the rule and outside its
/// `exclude`. A rule that covers no file of the part that the run checks,
/// but covers other files of the package, is correct. A rule with a pattern
/// that matches no file already has its diagnostic, so it gets no second
/// one.
fn get_coverage_diagnostics(
  run run: PackageRun,
  expansion expansion: Expansion,
  checked checked: List(String),
  package_files package_files: List(String),
) -> List(Diagnostic) {
  case checked, expansion.diagnostics {
    [], [] -> [no_file_diagnostic]
    [], _ -> []
    _, _ ->
      run.rules
      |> list.filter(is_uncovering_rule(
        rule: _,
        run: run,
        package_files: package_files,
      ))
      |> list.map(create_uncovered_diagnostic)
  }
}

const no_file_diagnostic =
  Diagnostic(
    path: "",
    place: None,
    message: "the run has no Gleam file to check: the paths hold none, or the exclude of the run covers them all",
  )

/// A rule that is on, has patterns that each match a file, and still covers
/// no file of the package. A rule with no pattern covers every file of the
/// package, and the run has files, so it is never one.
fn is_uncovering_rule(
  rule rule: Rule,
  run run: PackageRun,
  package_files package_files: List(String),
) -> Bool {
  dream_quality.get_severity(rule) != severity.Off
  && has_rule_patterns(rule)
  && get_rule_pattern_diagnostics(rule, package_files) == []
  && !list.any(package_files, is_covered(relative: _, rule: rule, run: run))
}

fn is_covered(
  relative relative: String,
  rule rule: Rule,
  run run: PackageRun,
) -> Bool {
  !list.any(standards.get_exclude(run.standards), glob.is_match(_, relative))
  && !is_rule_out_of_scope(rule, relative)
}

fn create_uncovered_diagnostic(rule: Rule) -> Diagnostic {
  Diagnostic(
    path: "",
    place: None,
    message: dream_quality.get_name(rule)
      <> " covers no file of the package: check its include and exclude, and the exclude of the run",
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
fn add_outcomes(outcomes: List(FileOutcome), run: LintRun) -> LintRun {
  list.fold(outcomes, run, add_outcome)
}

fn add_outcome(run: LintRun, outcome: FileOutcome) -> LintRun {
  case outcome.report {
    Ok(report) -> {
      let source_lines = string.split(report.source, "\n")
      LintRun(
        ..run,
        problems: list.append(
          run.problems,
          list.map(report.offenses, offense_to_problem(
            offense: _,
            path: outcome.read_path,
            source: report.source,
            source_lines: source_lines,
          )),
        ),
      )
    }
    Error(error) ->
      LintRun(
        ..run,
        diagnostics: list.append(run.diagnostics, [
          format_lint_error(error, outcome.read_path),
        ]),
      )
  }
}

/// An offense placed on its line and grapheme column, with the text of its
/// line.
fn offense_to_problem(
  offense offense: Offense,
  path path: String,
  source source: String,
  source_lines source_lines: List(String),
) -> Problem {
  let #(line, column) = byte_to_position(source, offense.span.start)
  Problem(
    rule: offense.rule,
    severity: offense.severity,
    path: path,
    line: line,
    column: column,
    message: offense.message,
    code: get_source_line(source_lines, line),
  )
}

/// The text of a line, counted from 1, without a carriage return at its
/// end.
fn get_source_line(source_lines: List(String), line: Int) -> String {
  source_lines
  |> list.drop(line - 1)
  |> list.first
  |> result.unwrap("")
  |> string.replace("\r", "")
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
fn get_link(rules: List(Rule), name: String) -> Option(String) {
  list.find(rules, has_name(_, name))
  |> option.from_result
  |> option.then(dream_quality.get_link)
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
  error: DreamError(QualityError),
  path: String,
) -> Diagnostic {
  cause(error)
  |> option.map(format_standards_error(_, path))
  |> option.unwrap(Diagnostic(path: path, place: None, message: message(error)))
}

fn format_standards_error(error: QualityError, path: String) -> Diagnostic {
  case error {
    FileUnreadable(cause:, ..) -> create_read_diagnostic(path, cause)
    SourceUnparseable(line:, column:, cause:, ..) ->
      Diagnostic(
        path: path,
        place: Some(Place(line:, column:)),
        message: "could not parse: " <> format_parse_error(cause),
      )
    PlaceOutsideFile(rule:, ..) ->
      Diagnostic(
        path: path,
        place: None,
        message: rule
          <> " reported a place that is not in the file: correct the check of the rule",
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

/// The JSON form: the schema version, the rules of the standards, the
/// diagnostics, the problems in the order of the result, and the rules that
/// did not run because of `--only`.
fn serialize_report(rules: List(Rule), run: RunResult) -> String {
  json.object([
    #("schema_version", json.int(json_schema_version)),
    #("rules", json.array(from: rules, of: rule_to_json)),
    #(
      "diagnostics",
      json.array(from: run_result.get_diagnostics(run), of: diagnostic_to_json),
    ),
    #(
      "offenses",
      json.array(from: run_result.get_problems(run), of: problem_to_json(
        _,
        rules,
      )),
    ),
    #(
      "not_run",
      json.array(from: run_result.get_rules_not_run(run), of: json.string),
    ),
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
    #("why", json.nullable(dream_quality.get_why(rule), json.string)),
    #("link", json.nullable(dream_quality.get_link(rule), json.string)),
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

fn problem_to_json(problem: Problem, rules: List(Rule)) -> json.Json {
  json.object([
    #("path", json.string(problem.path)),
    #("line", json.int(problem.line)),
    #("column", json.int(problem.column)),
    #("rule", json.string(problem.rule)),
    #("severity", json.string(format_severity(problem.severity))),
    #("message", json.string(problem.message)),
    #("link", json.nullable(get_link(rules, problem.rule), json.string)),
  ])
}
