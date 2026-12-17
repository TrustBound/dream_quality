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

import dream_quality.{
  type FileOutcome, type Offense, type PackageFile, type Rule, type RuleRun,
  AllFiles, CheckedFile, ContextFile, byte_to_position,
}
import dream_quality/internal/cli/arguments.{type Parsed}
import dream_quality/internal/cli/diagnostics.{create_message_diagnostic}
import dream_quality/internal/cli/files.{
  type Expansion, Expansion, get_canonical_path, get_repo_relative_path,
}
import dream_quality/internal/discovery
import dream_quality/internal/glob
import dream_quality/internal/report/agent
import dream_quality/internal/report/explain
import dream_quality/internal/report/sarif
import dream_quality/internal/report/terminal
import dream_quality/internal/report/usage
import dream_quality/reporter.{type Reporter}
import dream_quality/result.{
  type Diagnostic, type Exception, type Problem, type RuleResult, type RunResult,
  Diagnostic, Exception, Problem, RuleResult,
} as run_result
import dream_quality/severity
import dream_quality/standards.{type Standards}
import gleam/list
import gleam/option.{None}
import gleam/order
import gleam/result
import gleam/string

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

/// What the command line asked for, beside the files: the reporter, the
/// switches, and the rule of `--only`.
type Request {
  Request(
    reporter: Reporter,
    quiet: Bool,
    timed: Bool,
    exceptions: Bool,
    only: List(String),
  )
}

/// A request for the reporter alone, for a run that stops before it reads
/// a file.
fn create_plain_request(chosen: Reporter) -> Request {
  Request(
    reporter: chosen,
    quiet: False,
    timed: False,
    exceptions: False,
    only: [],
  )
}

/// The lint so far: the problems, the exceptions and the diagnostics.
type LintRun {
  LintRun(
    problems: List(Problem),
    exceptions: List(Exception),
    diagnostics: List(Diagnostic),
  )
}

const empty_lint = LintRun(problems: [], exceptions: [], diagnostics: [])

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
  case arguments.parse_arguments(arguments) {
    Error(problem) ->
      stop_run(
        create_plain_request(get_requested_reporter(arguments, standards)),
        standards,
        [create_message_diagnostic(problem)],
      )
    Ok(parsed) -> run_parsed(parsed, standards)
  }
}

/// The reporter that the arguments ask for, also when they do not parse:
/// the reporter that a `--reporter=<name>` before the separator names when
/// the name is known, and else the terminal. So a run that stops on a wrong
/// argument says so in the form that was asked for.
fn get_requested_reporter(
  arguments: List(String),
  standards: Standards,
) -> Reporter {
  let #(before, _) = arguments.parse_separator(arguments)
  before
  |> list.filter_map(get_reporter_value)
  |> list.filter_map(find_reporter(_, standards))
  |> list.first
  |> result.unwrap(get_terminal_reporter())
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
    get_sarif_reporter(),
    ..standards.get_reporters(standards)
  ]
}

fn get_terminal_reporter() -> Reporter {
  reporter.create_reporter(name: "terminal", format: terminal.format_terminal)
}

fn get_agent_reporter() -> Reporter {
  reporter.create_reporter(name: "agent", format: agent.format_agent)
}

fn get_sarif_reporter() -> Reporter {
  reporter.create_reporter(name: "sarif", format: sarif.format_sarif)
}

fn find_reporter(name: String, standards: Standards) -> Result(Reporter, Nil) {
  list.find(get_known_reporters(standards), has_reporter_name(_, name))
}

fn has_reporter_name(chosen: Reporter, name: String) -> Bool {
  reporter.get_name(chosen) == name
}

/// The help switch answers with the usage text; `explain` describes one
/// rule; the rest checks the rules, finds the package and lints every file
/// it resolves to.
fn run_parsed(parsed: Parsed, standards: Standards) -> CliOutcome {
  case parsed.help, parsed.explain {
    True, _ -> CliOutcome(exit_code: 0, output: usage.format_usage())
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
    Ok(rule) -> CliOutcome(exit_code: 0, output: explain.format_rule(rule))
    Error(Nil) ->
      stop_run(create_plain_request(get_terminal_reporter()), standards, [
        create_message_diagnostic(explain.format_unknown_rule(name, rules)),
      ])
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  dream_quality.get_name(rule) == name
}

/// The rules, the reporters and the rule of `--only` must be valid before
/// any file is read, and a rule must be on.
fn run_checked(parsed: Parsed, standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  let #(chosen, output_problems) = resolve_output(parsed, standards)
  let request =
    Request(
      reporter: chosen,
      quiet: parsed.quiet,
      timed: parsed.times,
      exceptions: parsed.exceptions,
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
    [], False -> stop_run(request, standards, [diagnostics.no_rule_diagnostic])
    _, _ -> stop_run(request, standards, problems)
  }
}

fn get_rule_problems(standards: Standards) -> List(Diagnostic) {
  case standards.validate_standards(standards) {
    Ok(Nil) -> []
    Error(problems) -> list.map(problems, diagnostics.format_rule_problem)
  }
}

/// The output that the flags chose. An unknown reporter is a diagnostic,
/// and the terminal then says so.
fn resolve_output(
  parsed: Parsed,
  standards: Standards,
) -> #(Reporter, List(Diagnostic)) {
  case parsed.reporters {
    [name] -> resolve_reporter(name, standards)
    _ -> #(get_terminal_reporter(), [])
  }
}

fn resolve_reporter(
  name: String,
  standards: Standards,
) -> #(Reporter, List(Diagnostic)) {
  case find_reporter(name, standards) {
    Ok(found) -> #(found, [])
    Error(Nil) -> #(get_terminal_reporter(), [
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
    "terminal", _ | "agent", _ | "sarif", _ ->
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
        "--only names an " <> explain.format_unknown_rule(name, rules),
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
  create_result(
    request:,
    standards:,
    rules: [],
    lint: LintRun(..empty_lint, diagnostics:),
  )
  |> finish_run(request)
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
  |> run_result.set_exceptions(lint.exceptions)
  |> run_result.set_exceptions_listed(request.exceptions)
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
fn finish_run(run: RunResult, request: Request) -> CliOutcome {
  CliOutcome(
    exit_code: run_result.get_exit_code(run),
    output: reporter.format_result(request.reporter, run),
  )
}

fn is_on(rule: Rule) -> Bool {
  dream_quality.get_severity(rule) != severity.Off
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
      stop_run(request, standards, [diagnostics.format_discovery_error(error)])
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
  let expansion = files.get_target_files(resolved)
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
  let lint = add_outcomes(outcome.files, empty_lint)
  create_result(
    request: run.request,
    standards: run.standards,
    rules: list.filter_map(outcome.rules, create_rule_result(_, run.rules)),
    lint: LintRun(
      ..lint,
      diagnostics: list.flatten([
        expansion.diagnostics,
        walked.diagnostics,
        get_pattern_diagnostics(run, package_files),
        get_coverage_diagnostics(run, expansion, checked, package_files),
        lint.diagnostics,
      ]),
    ),
  )
  |> finish_run(run.request)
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
    True -> files.get_files(run.root)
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
      let place =
        Placing(
          path: outcome.read_path,
          source: report.source,
          source_lines: string.split(report.source, "\n"),
        )
      LintRun(
        ..run,
        problems: list.append(
          run.problems,
          list.map(report.offenses, offense_to_problem(_, place)),
        ),
        exceptions: list.append(
          run.exceptions,
          list.map(report.exceptions, create_exception(_, place)),
        ),
      )
    }
    Error(error) ->
      LintRun(
        ..run,
        diagnostics: list.append(run.diagnostics, [
          diagnostics.format_lint_error(error, outcome.read_path),
        ]),
      )
  }
}

/// An offense placed on its line and grapheme column, with the text of its
/// line.
fn offense_to_problem(offense: Offense, place: Placing) -> Problem {
  let #(line, column) = byte_to_position(place.source, offense.span.start)
  Problem(
    rule: offense.rule,
    severity: offense.severity,
    path: place.path,
    line: line,
    column: column,
    message: offense.message,
    code: get_source_line(place.source_lines, line),
  )
}

/// What a file needs to place its offenses: the path that the run reports,
/// the text, and its lines.
type Placing {
  Placing(path: String, source: String, source_lines: List(String))
}

/// An exception of the engine, placed like a problem, with its reason.
fn create_exception(
  exception: dream_quality.Exception,
  place: Placing,
) -> Exception {
  Exception(
    problem: offense_to_problem(exception.offense, place),
    reason: exception.reason,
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
