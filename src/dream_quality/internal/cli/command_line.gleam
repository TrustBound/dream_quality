//// The command line: arguments in, output and an exit code out. The
//// functions here are pure. `command.run_command_line` reads the arguments,
//// prints the output and halts with the exit code of the run.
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
  type Edit, type Exception, type FileOutcome, type LintReport, type MessageKind,
  type PackageFile, type PackageOutcome, type Problem, type ProblemFix,
  type RepositoryFiles, type Rule, type RulePackage, type RuleProblem,
  type RuleRun, type SourceMessage, type ValidRules, AllFiles, CheckedFile,
  CheckedText, Commit, Edit, Exception, FileOutcome, Fix, LintReport, ListedFile,
  Problem, ProblemFix, UncheckedFile, apply_release_checks, get_exclude,
  get_ignore_paths, get_include, get_input, get_message_kinds, get_package_rules,
  get_severity, get_text_paths, get_tracked_files, get_valid_rules,
  has_release_checks, is_repository_check, is_text_check, is_types_check,
  run_rules_on_messages, run_rules_on_package, run_rules_on_repository,
  run_typed_rules_on_package, set_rules_off,
}
import dream_quality/internal/baseline/baseline_update.{
  type BaselineMode, type BaselineOutcome, CheckBranch, CheckOnBaseBranch,
  CheckStrict, CompareOnly, RecordRule, WriteInBranch, WriteStrict,
  WriteWhenRecorded, apply_baseline,
}
import dream_quality/internal/baseline/branch.{
  type BranchError, type BranchStart, type GitFlags, type Repository,
  ChangedRules, GitFlags, GitNotStarted, NoRepository, OnBaseBranch, SameRules,
  StartRulesUnreadable, StartedAt, compare_rules, copy_commit, delete_copy,
  find_branch_start, find_repository, format_branch_error, load_current_branch,
  load_repository, no_git_flags,
}
import dream_quality/internal/baseline/moves.{
  type OldFiles, CopiedCommit, LastCommit, NoOldFiles,
}
import dream_quality/internal/baseline/name_change.{
  format_rename_error, save_renamed_baseline,
}
import dream_quality/internal/checklist/commit_checklist.{
  type ChecklistError, format_checklist_error, run_commit_checklist,
}
import dream_quality/internal/cli/arguments.{
  type Parsed, RecordCommand, RenameCommand, empty_parsed,
}
import dream_quality/internal/cli/changed_files.{
  find_changed_files, format_changed_files_error,
}
import dream_quality/internal/cli/diagnostics.{create_message_diagnostic}
import dream_quality/internal/cli/files.{
  type Expansion, Expansion, get_canonical_path, get_repository_relative_path,
}
import dream_quality/internal/cli/hooks.{run_hook_command}
import dream_quality/internal/cli/numbers_command.{run_numbers_command}
import dream_quality/internal/cli/report_command.{run_report, save_log}
import dream_quality/internal/cli/saved_result.{save_hook_lines}
import dream_quality/internal/cli/type_run.{
  type RunTypes, NoTypedRule, TypesMissing, TypesReady, copy_dependencies,
  get_types_diagnostics, has_typed_rule, load_run_types,
}
import dream_quality/internal/document/document_files.{
  compare_documents, save_documents,
}
import dream_quality/internal/exceptions/exception_rules.{unused}
import dream_quality/internal/exceptions/file_exceptions.{
  apply_file_exceptions, get_gone_outcomes,
}
import dream_quality/internal/files/discovery.{get_package_root}
import dream_quality/internal/files/glob.{is_match}
import dream_quality/internal/files/repository_files.{
  type RepositoryFilesError, format_repository_files_error,
  load_repository_files,
}
import dream_quality/internal/files/rule_files
import dream_quality/internal/files/skipped_folders.{Read, Skipped, load_place}
import dream_quality/internal/files/text_walk.{
  type Walked, Walked, walk_named, walk_package,
}
import dream_quality/internal/fix/runner.{
  type FixFlags, FixFlags, parse_choice, run_fixes,
}
import dream_quality/internal/messages/commit_exceptions.{
  apply_commit_exceptions,
}
import dream_quality/internal/messages/message_read_text.{
  format_message_note, format_message_read_error,
}
import dream_quality/internal/messages/read_messages.{
  type MessageFlags, type MessageReadError, MessageFlags, load_message_file,
  load_messages, no_message_flags,
}
import dream_quality/internal/report/explain.{format_rule, format_unknown_rule}
import dream_quality/internal/report/lines.{format_diagnostic}
import dream_quality/internal/report/rule_changes.{
  add_rule_package, get_rule_changes,
}
import dream_quality/internal/report/usage.{format_usage}
import dream_quality/internal/system/failure.{type Failure, format_failure}
import dream_quality/reporter.{
  type Reporter, create_agent_reporter, create_github_reporter,
  create_sarif_reporter, create_terminal_reporter, format_result,
}
import dream_quality/result.{
  type Diagnostic, type DocumentState, type RuleNumbers, type RuleResult,
  type RunResult, type ShownProblems, type StartNumbers, AllModules, AllProblems,
  Diagnostic, DocumentTypesNotCompared, EachModule, Messages, NoStartNumbers,
  NumbersAtStart, Reader, Repository as RepositoryFacts, RuleResult,
  TextFiles as TextFileFacts, create_run_result, get_exit_code, get_fact_input,
  get_fact_name, get_rule_facts, get_rule_numbers, set_document_states,
  set_exceptions, set_exceptions_listed, set_fixes, set_gone_places, set_notes,
  set_numbered, set_off_rules, set_old_problems, set_package_folder, set_quiet,
  set_recorded_problems, set_rule_changes, set_rules_not_run,
  set_settings_listed, set_shown_problems, set_stale_lines, set_start_numbers,
  set_strict, set_timed, set_warn_fails,
} as _
import dream_quality/severity.{Off}
import dream_quality/standards.{type Standards}
import gleam/bit_array.{byte_size}
import gleam/int
import gleam/list.{
  any, append, count, filter, filter_map, find, first, flat_map, flatten, fold,
  reverse, sort, take, unique,
}
import gleam/option.{type Option, None, Some, from_result, to_result}
import gleam/order.{type Order}
import gleam/result.{
  map_error, partition, replace_error, try, try_recover, unwrap,
}
import gleam/string.{
  compare, concat, drop_end, drop_start, ends_with, join, length, split,
  starts_with, to_graphemes,
}
import simplifile.{type FileError, describe_error, is_file, read_bits}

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
    /// `--all`: the reporters also show the problems that the baseline
    /// records.
    all_shown: Bool,
    /// `--config`: the reporters show the final settings of each rule.
    settings: Bool,
    /// `--numbers`: the reporters show the numbers of each rule.
    numbered: Bool,
    exceptions: Bool,
    only: List(String),
    fix: Option(FixFlags),
    /// The run writes the files of the standards: a full run of the
    /// command line, with no `--only`.
    writes: Bool,
    /// The rule of `baseline record`.
    record: Option(String),
    /// The word `check`.
    check: Bool,
    /// The word `changed`: the run checks only the files that differ from
    /// the start of the branch.
    changed: Bool,
    /// The Git folder and the path of the package in the repository, from
    /// `--git-dir` and `--package-path`, which the Git hooks give, and the
    /// commit and the branch of `--head` and `--branch`.
    git: GitFlags,
    /// The file of `--hook-lines`, where the run saves its result for a
    /// Git hook.
    hook_lines: Option(String),
    /// The file of `--save-result`, where the run saves its SARIF log.
    save_result: Option(String),
    /// `--commits` and `--pull-request`.
    messages: MessageFlags,
    /// The file of the word `message`.
    message: Option(String),
    /// The tree of `--tree`: the staged files of the word `message`.
    tree: Option(String),
  )
}

/// The problems of a run, before the baseline.
type Found {
  Found(lint: LintRun, diagnostics: List(Diagnostic), rules: List(RuleResult))
}

/// What the baseline does in a run, the diagnostics of `check`, and the
/// temporary copy of the start of the branch to delete after the run.
type BaselineSetup {
  BaselineSetup(
    mode: BaselineMode,
    diagnostics: List(Diagnostic),
    copy: Option(String),
    /// Why the rules that read types were not compared with the start of
    /// the branch, when they were not.
    note: Option(String),
    /// The numbers of each rule where the branch began, or why the run
    /// has none.
    start: StartNumbers,
    /// What the run says about the start of the branch, one line each.
    notes: List(String),
  )
}

/// What the start of the branch must judge in the problems of this run.
type Judging {
  Judging(
    /// Nothing to judge: no problem, and no line with no problem.
    unjudged: Bool,
    /// The problems of the rules that read types that have their line.
    lined: List(Problem),
    /// The problems of the rules that read types that have no line.
    unlined: List(Problem),
  )
}

/// The problems of the same rules at the start of the branch, why the
/// rules that read types were not compared with it, when they were not,
/// and the numbers of each rule there.
type OldSide {
  OldSide(
    problems: List(Problem),
    kept: List(Problem),
    note: Option(String),
    start: StartNumbers,
  )
}

/// The lint so far: the problems, the exceptions and the diagnostics.
type LintRun {
  LintRun(
    problems: List(Problem),
    exceptions: List(Exception),
    diagnostics: List(Diagnostic),
    fixes: List(ProblemFix),
  )
}

/// What every step of a run over one package shares.
type PackageRun {
  PackageRun(
    root: String,
    standards: Standards,
    rules: ValidRules,
    request: Request,
  )
}

/// The copy of the package at the commit where the branch began, and the
/// folder to delete after the run.
/// What the rules of messages found, why the run could not read some
/// messages, and what it left out.
type MessagesChecked {
  MessagesChecked(
    problems: List(Problem),
    diagnostics: List(Diagnostic),
    notes: List(String),
    /// The messages that the run read.
    messages: List(SourceMessage),
  )
}

/// What the rules of the repository found, why the run could not read Git,
/// and the number of files that Git tracks, when the run read them.
type RepositoryChecked {
  RepositoryChecked(
    problems: List(Problem),
    diagnostics: List(Diagnostic),
    notes: List(String),
    tracked: Option(Int),
  )
}

type RepositoryReadError {
  StartFailed(cause: BranchError)
  FilesFailed(cause: RepositoryFilesError)
}

type StartCopy {
  StartCopy(root: Result(String, BranchError), folder: String)
}

/// A run that can start: its package, and the paths of the command line.
type Prepared {
  Prepared(run: PackageRun, targets: List(String))
}

/// The files of a run, and what the run found on the way to them.
/// The first check of `fix`: the outcome of each file, and why the check
/// could not read or parse a file.
type FixCheck {
  FixCheck(outcomes: List(FileOutcome), failures: List(Diagnostic))
}

type RunFiles {
  RunFiles(
    files: List(PackageFile),
    expansion: Expansion,
    walked: Expansion,
    texts: TextFiles,
    package_files: List(String),
    checked: List(String),
    targets: List(String),
  )
}

/// The texts of the run: each as a file, the diagnostics of the texts
/// that it cannot read, and the paths of the texts inside the paths of the
/// run, which report problems.
type TextFiles {
  TextFiles(
    files: List(PackageFile),
    diagnostics: List(Diagnostic),
    shown: List(String),
    paths: List(String),
  )
}

/// The most bytes of a text that a rule reads.
const max_text_bytes = 1_000_000

const empty_lint =
  LintRun(problems: [], exceptions: [], diagnostics: [], fixes: [])

/// Runs the command line over the arguments with the rules, the settings
/// and the reporters of `standards`, and returns the exit code and the
/// output. It prints nothing. `command.run_command_line` prints the output
/// and halts with the exit code.
///
/// Before it reads a file, the run checks the command line, the rules and
/// the reporters, and it stops with exit code 2 when no rule that checks
/// the code is on. When a rule with the input `AllFiles` is on, the run
/// reads every Gleam file of the package that the `exclude` of the run does
/// not cover. The paths of the run choose only which files report problems.
pub fn run_with(arguments: List(String), standards: Standards) -> CliOutcome {
  case arguments {
    ["hook", ..words] -> run_hooks(words, standards)
    ["report", ..words] -> run_saved_report(words, standards)
    ["numbers", ..words] -> run_numbers(words, standards)
    _ -> run_line(arguments, standards)
  }
}

/// Runs the rules with the settings of `standards` on the same path as the
/// command line with no argument, and returns the result. It prints nothing
/// and writes no file.
pub fn run_standards(standards: Standards) -> RunResult {
  let #(_request, prepared) = create_run(empty_parsed, standards)
  run_prepared(prepared).0
}

/// `hook install` and `hook remove`, for the package of the standards.
fn run_hooks(words: List(String), standards: Standards) -> CliOutcome {
  let answer =
    run_hook_command(words, get_canonical_path(standards.get_root(standards)))
  CliOutcome(exit_code: answer.exit_code, output: answer.output)
}

/// `report <file>`: shows a saved result with a reporter of the run.
fn run_saved_report(words: List(String), standards: Standards) -> CliOutcome {
  let answer = run_report(words, find: find_reporter(_, standards))
  CliOutcome(exit_code: answer.exit_code, output: answer.output)
}

/// `numbers <folder>`: adds the numbers of the commit to the history of the
/// branch `standards-reports`.
fn run_numbers(words: List(String), standards: Standards) -> CliOutcome {
  let answer = run_numbers_command(words, standards, measure: run_standards)
  CliOutcome(exit_code: answer.exit_code, output: answer.output)
}

fn run_line(arguments: List(String), standards: Standards) -> CliOutcome {
  case arguments.parse_arguments(arguments) {
    Error(problem) ->
      stop_command(
        create_plain_request(get_requested_reporter(arguments, standards)),
        standards,
        [
          create_message_diagnostic(
            problem <> ". Add --help to see the options",
          ),
        ],
      )
    Ok(parsed) -> run_parsed(parsed, standards)
  }
}

/// A request for the reporter alone, for a run that stops before it reads
/// a file.
fn create_plain_request(chosen: Reporter) -> Request {
  Request(
    reporter: chosen,
    quiet: False,
    timed: False,
    all_shown: False,
    settings: False,
    numbered: False,
    exceptions: False,
    only: [],
    fix: None,
    writes: False,
    record: None,
    check: False,
    changed: False,
    git: no_git_flags,
    hook_lines: None,
    save_result: None,
    messages: no_message_flags,
    message: None,
    tree: None,
  )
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
  |> filter_map(get_reporter_value)
  |> filter_map(find_reporter(_, standards))
  |> list.first
  |> unwrap(create_terminal_reporter())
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
    create_terminal_reporter(),
    create_agent_reporter(),
    create_sarif_reporter(),
    create_github_reporter(),
    ..standards.get_reporters(standards)
  ]
}

fn find_reporter(name: String, standards: Standards) -> Result(Reporter, Nil) {
  find(get_known_reporters(standards), has_reporter_name(_, name))
}

fn has_reporter_name(chosen: Reporter, name: String) -> Bool {
  reporter.get_name(chosen) == name
}

/// The help switch answers with the usage text; `explain` describes one
/// rule; the rest checks the rules, finds the package and lints every file
/// it resolves to.
fn run_parsed(parsed: Parsed, standards: Standards) -> CliOutcome {
  case parsed.help, parsed.explain {
    True, _ -> CliOutcome(exit_code: 0, output: format_usage())
    False, True -> run_explain(parsed.names, standards)
    False, False -> run_checked(parsed, set_run_base(parsed, standards))
  }
}

/// `--base` names the base branch of this run, in place of the base
/// branch of the standards.
fn set_run_base(parsed: Parsed, standards: Standards) -> Standards {
  case parsed.bases {
    [base] -> standards.set_base_branch(standards, base)
    _ -> standards
  }
}

/// The rule as the run has it: its severity, input, files and settings, its
/// description, its why and its link. An unknown name is an error, like an
/// unknown option.
fn run_explain(names: List(String), standards: Standards) -> CliOutcome {
  let rules = standards.get_rules(standards)
  let name = concat(names)
  case find(rules, has_name(_, name)) {
    Ok(rule) -> CliOutcome(exit_code: 0, output: format_rule(rule))
    Error(Nil) ->
      stop_command(create_plain_request(create_terminal_reporter()), standards, [
        create_message_diagnostic(format_unknown_rule(name, rules)),
      ])
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  dream_quality.get_name(rule) == name
}

/// Runs `fix`, or the check and its reporter, when the run can start.
/// Else the reporter says why it stopped.
fn run_checked(parsed: Parsed, standards: Standards) -> CliOutcome {
  case parsed.baseline {
    RenameCommand(old:, new:) -> run_rename(standards, #(old, new))
    _ -> run_rules(parsed, standards)
  }
}

fn run_rules(parsed: Parsed, standards: Standards) -> CliOutcome {
  let #(request, prepared) = create_run(parsed, standards)
  case prepared, request.fix {
    Ok(ready), Some(flags) -> run_fix(ready.run, ready.targets, flags)
    _, _ -> {
      let #(checked, messages) = run_prepared(prepared)
      let run = add_package_folder(checked, request)
      let #(outcome, asked) =
        create_run_outcome(run, request)
        |> add_checklist_outcome(messages:, prepared:)
      save_outcome_hook_lines(outcome, request:, standards:, asked:)
      |> save_run_log(run:, file: request.save_result)
    }
  }
}

/// The word `message` shows the checklist of the commit, when the
/// standards ask for it at each commit, and the commit then fails until its
/// message has the line `Checklist: done`.
///
/// Returns the outcome, and whether the checklist alone failed it.
fn add_checklist_outcome(
  outcome: CliOutcome,
  messages messages: Option(List(SourceMessage)),
  prepared prepared: Result(Prepared, RunResult),
) -> #(CliOutcome, Bool) {
  case messages, prepared {
    Some(written), Ok(ready) ->
      run_commit_checklist(
        ready.run.standards,
        messages: written,
        root: ready.run.root,
        git: ready.run.request.git,
        tree: ready.run.request.tree,
      )
      |> add_checklist(outcome, _)
    _, _ -> #(outcome, False)
  }
}

fn add_checklist(
  outcome: CliOutcome,
  checked: Result(Option(String), ChecklistError),
) -> #(CliOutcome, Bool) {
  case checked, outcome.exit_code {
    Ok(None), _ -> #(outcome, False)
    Ok(Some(text)), code -> #(
      CliOutcome(exit_code: 1, output: add_checklist_text(outcome.output, text)),
      code == 0,
    )
    Error(reason), _ -> #(
      CliOutcome(
        exit_code: 2,
        output: outcome.output <> "\n" <> format_checklist_error(reason),
      ),
      False,
    )
  }
}

/// The text of the checklist after the report. A report of no problems is
/// left out, because the commit stops for the checklist.
fn add_checklist_text(output: String, text: String) -> String {
  case output {
    "No problems." -> text
    _ -> output <> "\n\n" <> text
  }
}

/// The folder where the run started, in its Git repository, for the
/// output that GitHub reads: its paths start at the root of the
/// repository. Only a SARIF log and the `github` reporter need it, so only
/// they start Git for it.
fn add_package_folder(run: RunResult, request: Request) -> RunResult {
  case is_repository_output(request) {
    True -> set_package_folder(run, get_start_folder())
    False -> run
  }
}

fn is_repository_output(request: Request) -> Bool {
  request.save_result != None
  || list.contains(["sarif", "github"], reporter.get_name(request.reporter))
}

/// The folder of the run inside its repository. The paths need no Git:
/// with no repository, whatever Git said, they stay as they are.
fn get_start_folder() -> String {
  case load_repository(".", given: no_git_flags) {
    Ok(repository) -> get_prefix(repository)
    Error(GitNotStarted(..)) | Error(NoRepository(..)) -> ""
  }
}

fn get_prefix(repository: Repository) -> String {
  repository.prefix
}

/// Saves the SARIF log of the run for `report`. A log that cannot be
/// saved stops the run.
fn save_run_log(
  outcome: CliOutcome,
  run run: RunResult,
  file file: Option(String),
) -> CliOutcome {
  case save_log(file, run:) {
    Ok(Nil) -> outcome
    Error(message) ->
      CliOutcome(exit_code: 2, output: outcome.output <> "\n" <> message)
  }
}

/// Saves the result for a Git hook. A result that cannot be saved stops
/// the run, so the hook sees no answer.
fn save_outcome_hook_lines(
  outcome: CliOutcome,
  request request: Request,
  standards standards: Standards,
  asked asked: Bool,
) -> CliOutcome {
  case
    save_hook_lines(
      request.hook_lines,
      exit_code: outcome.exit_code,
      standards:,
      asked:,
    )
  {
    Ok(Nil) -> outcome
    Error(message) ->
      CliOutcome(exit_code: 2, output: outcome.output <> "\n" <> message)
  }
}

/// Return the checked message with the result so the checklist never reads
/// a second version of it. A read failure already has a diagnostic.
fn run_prepared(
  prepared: Result(Prepared, RunResult),
) -> #(RunResult, Option(List(SourceMessage))) {
  case prepared {
    Ok(ready) -> run_ready(ready)
    Error(stopped) -> #(stopped, None)
  }
}

/// The word `message` checks one commit message. Else the run checks the
/// files of the package.
fn run_ready(ready: Prepared) -> #(RunResult, Option(List(SourceMessage))) {
  case ready.run.request.message {
    Some(file) -> run_message(ready.run, file)
    None -> #(run_check(ready.run, ready.targets), None)
  }
}

/// The word `message`: the rules of messages check one commit message, as
/// Git will commit it. No file of the package is read.
fn run_message(
  run: PackageRun,
  file: String,
) -> #(RunResult, Option(List(SourceMessage))) {
  let read = load_message_file(file, root: run.root, git: run.request.git)
  let written = result.unwrap(read, [])
  let checked =
    create_result(
      request: run.request,
      standards: run.standards,
      rules: count_message_rules(
        [],
        rules: get_valid_rules(run.rules),
        messages: written,
      ),
      lint: LintRun(
        ..empty_lint,
        problems: find_written_message_problems(run, written),
        diagnostics: get_read_diagnostics(read),
      ),
    )
  #(checked, from_result(read))
}

/// The problems of the message that Git will commit. A `Nolint:` line of
/// the message can name an earlier commit of the branch, so the rules read
/// those commits too, and only the problems of the message count.
fn find_written_message_problems(
  run: PackageRun,
  written: List(SourceMessage),
) -> List(Problem) {
  let rules = filter(get_valid_rules(run.rules), is_on)
  let earlier =
    load_messages(
      [Commit],
      root: run.root,
      git: run.request.git,
      base_branch: standards.get_base_branch(run.standards),
      flags: no_message_flags,
    )
  let messages = append(earlier.messages, written)
  run_rules_on_messages(messages, run.rules)
  |> apply_commit_exceptions(messages:, commits: earlier.commits, rules:)
  |> filter(is_written_problem)
}

fn is_written_problem(problem: Problem) -> Bool {
  problem.path == "commit message"
}

fn get_read_diagnostics(
  read: Result(List(SourceMessage), MessageReadError),
) -> List(Diagnostic) {
  case read {
    Ok(_messages) -> []
    Error(error) -> [create_read_diagnostic(error)]
  }
}

/// The problems of the rules of messages, and why the run could not read
/// some messages.
fn create_read_diagnostic(error: MessageReadError) -> Diagnostic {
  create_message_diagnostic(format_message_read_error(error))
}

fn run_message_rules(run: PackageRun) -> MessagesChecked {
  let rules = filter(get_valid_rules(run.rules), is_on)
  let read =
    load_messages(
      rules |> flat_map(get_message_kinds) |> unique,
      root: run.root,
      git: run.request.git,
      base_branch: standards.get_base_branch(run.standards),
      flags: run.request.messages,
    )
  MessagesChecked(
    problems: run_rules_on_messages(read.messages, run.rules)
      |> apply_commit_exceptions(
        messages: read.messages,
        commits: read.commits,
        rules:,
      ),
    diagnostics: list.map(read.reasons, create_read_diagnostic),
    notes: list.map(read.notes, format_message_note),
    messages: read.messages,
  )
}

/// The rules, the reporters and the rule of `--only` must be valid before
/// any file is read, and a rule must be on. Then the run finds its package.
fn create_run(
  parsed: Parsed,
  standards: Standards,
) -> #(Request, Result(Prepared, RunResult)) {
  let rules = standards.get_rules(standards)
  let #(chosen, output_problems) = find_output_reporter(parsed, standards)
  let request =
    Request(
      reporter: chosen,
      quiet: parsed.quiet,
      timed: parsed.times,
      all_shown: parsed.all,
      settings: parsed.config,
      numbered: parsed.numbers,
      exceptions: parsed.exceptions,
      only: parsed.only,
      fix: get_fix_flags(parsed),
      writes: is_writing_run(parsed),
      record: get_record_rule(parsed),
      check: parsed.check,
      changed: parsed.changed,
      git: get_git_flags(parsed),
      hook_lines: first(parsed.hook_lines_files) |> from_result,
      save_result: first(parsed.save_results) |> from_result,
      messages: MessageFlags(
        commits: first(parsed.commits) |> from_result,
        pull_request: first(parsed.pull_requests) |> from_result,
        check: parsed.check,
      ),
      message: parsed.message,
      tree: first(parsed.trees) |> from_result,
    )
  let problems =
    flatten([
      get_reporter_problems(standards),
      output_problems,
      get_only_problems(parsed.only, rules),
      get_fix_rule_problems(parsed, rules),
      get_record_problems(parsed, standards),
    ])
  #(
    request,
    validate_run_setup(
      standards.validate_standards(standards),
      problems:,
      has_checking_rule: any(rules, is_checking_rule),
      request:,
      standards:,
      paths: parsed.paths,
    ),
  )
}

/// `baseline rename` carries the lines of the baseline, and runs no rule.
fn run_rename(standards: Standards, names: #(String, String)) -> CliOutcome {
  case standards.get_baseline(standards) {
    Some(folder) ->
      save_renamed_baseline(
        root: standards.get_root(standards),
        folder:,
        rules: list.map(standards.get_rules(standards), dream_quality.get_name),
        names:,
      )
      |> map_error(format_rename_error)
      |> create_rename_outcome(standards)
    None -> stop_with_message(standards, no_baseline)
  }
}

fn create_rename_outcome(
  renamed: Result(String, String),
  standards: Standards,
) -> CliOutcome {
  case renamed {
    Ok(sentence) -> CliOutcome(exit_code: 0, output: sentence)
    Error(message) -> stop_with_message(standards, message)
  }
}

fn stop_with_message(standards: Standards, message: String) -> CliOutcome {
  stop_command(
    request: create_plain_request(create_terminal_reporter()),
    standards:,
    diagnostics: [create_message_diagnostic(message)],
  )
}

const no_baseline =
  "the standards have no baseline, so this command has nothing to change: add set_baseline(\"standards_baseline\") to the standards"

fn get_record_rule(parsed: Parsed) -> Option(String) {
  case parsed.baseline {
    RecordCommand(rule:) -> Some(rule)
    _ -> None
  }
}

/// `baseline record` needs a baseline, and names a rule of the standards
/// that is on.
fn get_record_problems(
  parsed: Parsed,
  standards: Standards,
) -> List(Diagnostic) {
  case parsed.baseline, standards.get_baseline(standards) {
    RecordCommand(rule:), Some(_) ->
      get_record_rule_problems(rule, standards.get_rules(standards))
    RecordCommand(..), None -> [create_message_diagnostic(no_baseline)]
    _, _ -> []
  }
}

fn get_record_rule_problems(
  name: String,
  rules: List(Rule),
) -> List(Diagnostic) {
  case find(rules, has_name(_, name)) |> result.map(is_on) {
    Ok(True) -> []
    Ok(False) -> [
      create_message_diagnostic(
        "baseline record names "
        <> name
        <> ", and that rule is off, so it has no problem to record",
      ),
    ]
    Error(Nil) -> [
      create_message_diagnostic(
        "baseline record names an " <> format_unknown_rule(name, rules),
      ),
    ]
  }
}

/// A full run of the command line writes the files of the standards. A
/// run of `fix` or of `--only` does not.
fn is_writing_run(parsed: Parsed) -> Bool {
  parsed.writes && is_full_run(parsed)
}

fn is_full_run(parsed: Parsed) -> Bool {
  !parsed.fix && parsed.only == []
}

/// Runs the rules when the standards have no problem and a rule checks the
/// code. Else stops with the problems.
/// The run of the rules that validation gave, or the stop of the run. The
/// problems of the rules come first, then the other problems of the flags.
fn validate_run_setup(
  validated: Result(ValidRules, List(RuleProblem)),
  problems problems: List(Diagnostic),
  has_checking_rule has_checking_rule: Bool,
  request request: Request,
  standards standards: Standards,
  paths paths: List(String),
) -> Result(Prepared, RunResult) {
  case validated, problems, has_checking_rule {
    Ok(rules), [], True -> run_discovered(rules, request:, standards:, paths:)
    Ok(_), [], False ->
      Error(stop_run(request, standards, [diagnostics.no_rule_diagnostic]))
    Ok(_), _, _ -> Error(stop_run(request, standards, problems))
    Error(rule_problems), _, _ ->
      Error(stop_run(
        request,
        standards,
        append(
          list.map(rule_problems, diagnostics.format_rule_problem),
          problems,
        ),
      ))
  }
}

/// The flags of `fix`, when the word is `fix`.
/// The Git folder and the path of the package, which go together, and
/// the commit and the branch that the run judges.
fn get_git_flags(parsed: Parsed) -> GitFlags {
  GitFlags(
    place: get_git_place(parsed.git_folders, parsed.package_paths),
    head: first(parsed.heads) |> from_result,
    branch: first(parsed.branches) |> from_result,
  )
}

fn get_git_place(
  git_folders: List(String),
  package_paths: List(String),
) -> Option(#(String, String)) {
  case git_folders, package_paths {
    [git_folder], [package_path] -> Some(#(git_folder, package_path))
    _, _ -> None
  }
}

fn get_fix_flags(parsed: Parsed) -> Option(FixFlags) {
  case parsed.fix {
    True ->
      Some(FixFlags(
        unsafe: parsed.unsafe,
        show: parsed.show,
        allow_uncommitted: parsed.allow_uncommitted,
        rules: parsed.rules,
        choose: first(parsed.chooses)
          |> result.try(parse_choice)
          |> from_result,
        recorded: parsed.recorded,
      ))
    False -> None
  }
}

/// The output that the flags chose. An unknown reporter is a diagnostic,
/// and the terminal then says so.
fn find_output_reporter(
  parsed: Parsed,
  standards: Standards,
) -> #(Reporter, List(Diagnostic)) {
  case parsed.reporters {
    [name] -> find_named_reporter(name, standards)
    _ -> #(create_terminal_reporter(), [])
  }
}

fn find_named_reporter(
  name: String,
  standards: Standards,
) -> #(Reporter, List(Diagnostic)) {
  case find_reporter(name, standards) {
    Ok(found) -> #(found, [])
    Error(Nil) -> #(create_terminal_reporter(), [
      create_message_diagnostic(
        "unknown reporter: "
        <> name
        <> ". The reporters are "
        <> join(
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
/// A name that the reporters of the tool or another reporter of the team
/// already have is a problem, with one message for both.
fn get_reporter_problems(standards: Standards) -> List(Diagnostic) {
  let names = list.map(standards.get_reporters(standards), reporter.get_name)
  let known_names = list.map(get_known_reporters(standards), reporter.get_name)
  flatten([
    filter_map(names, get_reporter_name_problem),
    names
      |> filter(is_repeated(_, known_names))
      |> unique
      |> list.map(create_repeated_reporter_diagnostic),
  ])
}

fn get_reporter_name_problem(name: String) -> Result(Diagnostic, Nil) {
  case is_reporter_name(name) {
    True -> Error(Nil)
    False ->
      Ok(create_message_diagnostic(
        "the reporter name \""
        <> name
        <> "\" can hold only letters, digits, _ and -, and must not be empty",
      ))
  }
}

fn is_reporter_name(name: String) -> Bool {
  name != "" && list.all(to_graphemes(name), is_reporter_character)
}

fn is_reporter_character(character: String) -> Bool {
  string.contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-",
    character,
  )
}

fn is_repeated(name: String, names: List(String)) -> Bool {
  count(names, is_same_text(_, name)) > 1
}

fn is_same_text(a: String, b: String) -> Bool {
  a == b
}

fn create_repeated_reporter_diagnostic(name: String) -> Diagnostic {
  create_message_diagnostic(
    "the reporter name "
    <> name
    <> " is there already: give the reporter of the team another name",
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
  case find(rules, has_name(_, name)) {
    Ok(rule) -> get_off_only_problems(rule)
    Error(Nil) -> [
      create_message_diagnostic(
        "--only names an " <> format_unknown_rule(name, rules),
      ),
    ]
  }
}

/// Each rule of `fix --rule` must be a rule of the standards, with its
/// name in the same capitals, and it must be on.
fn get_fix_rule_problems(
  parsed: Parsed,
  rules: List(Rule),
) -> List(Diagnostic) {
  case parsed.fix {
    True -> list.flat_map(parsed.rules, get_fix_rule_name_problems(_, rules))
    False -> []
  }
}

fn get_fix_rule_name_problems(
  name: String,
  rules: List(Rule),
) -> List(Diagnostic) {
  case find(rules, has_name(_, name)) {
    Ok(rule) -> get_off_fix_rule_problems(rule)
    Error(Nil) -> [
      create_message_diagnostic(
        "fix --rule names an " <> format_unknown_rule(name, rules),
      ),
    ]
  }
}

fn get_off_fix_rule_problems(rule: Rule) -> List(Diagnostic) {
  case is_on(rule) {
    True -> []
    False -> [
      create_message_diagnostic(
        "fix --rule names "
        <> dream_quality.get_name(rule)
        <> ", which is off in the standards: turn it on with set_severity to fix its problems",
      ),
    ]
  }
}

fn get_off_only_problems(rule: Rule) -> List(Diagnostic) {
  case is_on(rule), dream_quality.get_name(rule) == unused {
    True, True -> [
      create_message_diagnostic(
        "--only cannot run Exceptions.Unused alone: it finds an exception that covers no problem of its rule, so that rule must run too. Run --only with the rule of the exception, and Exceptions.Unused runs with it",
      ),
    ]
    True, False -> []
    False, _ -> [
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
) -> RunResult {
  create_result(
    request:,
    standards:,
    rules: [],
    lint: LintRun(..empty_lint, diagnostics:),
  )
}

/// The output of a run that stops before it reads a file.
fn stop_command(
  request request: Request,
  standards standards: Standards,
  diagnostics diagnostics: List(Diagnostic),
) -> CliOutcome {
  stop_run(request:, standards:, diagnostics:)
  |> create_run_outcome(request)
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
  create_run_result(
    rules: list.map(rules, add_rule_package(_, standards)),
    problems: lint.problems,
    diagnostics: lint.diagnostics,
  )
  |> set_rule_changes(get_rule_changes(standards))
  |> set_exceptions(lint.exceptions)
  |> set_fixes(lint.fixes)
  |> set_exceptions_listed(request.exceptions)
  |> set_off_rules(get_off_names(all))
  |> set_rules_not_run(get_names_not_run(all, request.only))
  |> set_warn_fails(standards.get_warn_fails(standards))
  |> set_shown_problems(get_shown(standards, all_shown: request.all_shown))
  |> set_quiet(request.quiet)
  |> set_timed(request.timed)
  |> set_settings_listed(request.settings)
  |> set_numbered(request.numbered)
}

/// `--all` shows all problems. Without it, the standards decide, so the
/// flag never takes back the `AllProblems` of the standards.
fn get_shown(standards: Standards, all_shown all_shown: Bool) -> ShownProblems {
  case all_shown {
    True -> AllProblems
    False -> standards.get_shown_problems(standards)
  }
}

fn get_off_names(rules: List(Rule)) -> List(String) {
  rules
  |> filter(is_off)
  |> list.map(dream_quality.get_name)
}

fn is_off(rule: Rule) -> Bool {
  !is_on(rule)
}

/// With `--only` for a rule that is on, each other rule that is on did
/// not run, except the rules of the exceptions that run with it.
fn get_names_not_run(rules: List(Rule), only: List(String)) -> List(String) {
  case only, any(rules, is_on_with_name(_, only)) {
    [name], True ->
      rules
      |> filter(is_on)
      |> list.map(dream_quality.get_name)
      |> filter(is_left_out(_, get_only_names(name)))
    _, _ -> []
  }
}

fn is_on_with_name(rule: Rule, only: List(String)) -> Bool {
  is_on(rule) && [dream_quality.get_name(rule)] == only
}

fn is_left_out(name: String, run_names: List(String)) -> Bool {
  !list.contains(run_names, name)
}

/// The rules that `--only` runs. A rule of the exceptions runs alone. Any
/// other rule runs with the four rules of the exceptions, which check the
/// `nolint` comments for it.
fn get_only_names(name: String) -> List(String) {
  case list.contains(exception_rules.names, name) {
    True -> [name]
    False -> [name, ..exception_rules.names]
  }
}

/// A rule that is on and checks the code. The four rules of the
/// exceptions check only the `nolint` comments for the other rules, so a
/// run with only those four checks nothing.
fn is_checking_rule(rule: Rule) -> Bool {
  is_on(rule)
  && !list.contains(exception_rules.names, dream_quality.get_name(rule))
}

/// The output and the exit code of a result.
fn create_run_outcome(run: RunResult, request: Request) -> CliOutcome {
  CliOutcome(
    exit_code: get_exit_code(run),
    output: format_result(request.reporter, run),
  )
}

fn is_on(rule: Rule) -> Bool {
  get_severity(rule) != Off
}

/// Canonicalizes the targets, finds the package, then lints every file they
/// resolve to. With `--only`, every rule that it does not run is off for
/// this run, so it neither runs nor makes a `nolint` comment for it unused.
fn run_discovered(
  rules: ValidRules,
  request request: Request,
  standards standards: Standards,
  paths paths: List(String),
) -> Result(Prepared, RunResult) {
  let folder = get_canonical_path(standards.get_root(standards))
  let paths =
    list.map(paths, join_to_folder(folder, _)) |> list.map(get_canonical_path)
  let rules = get_run_rules(rules, request.only)
  let found = {
    use Nil <- try(validate_root(folder))
    get_package_root(get_discovery_paths(paths, folder))
    |> map_error(diagnostics.format_discovery_error)
  }
  create_prepared_run(found, request:, standards:, rules:, paths:)
}

/// A PR goes by its destination, never by the branch the author named.
/// A base SHA alone does not identify a release branch. In a checkout,
/// use the same branch as Git.BranchPrefix. An unknown target stays strict.
fn is_release_target(run: PackageRun) -> Bool {
  case run.request.messages.pull_request {
    Some(_) -> is_release_base(standards.get_base_branch(run.standards))
    None -> is_release_checkout(run.root, run.request.git)
  }
}

fn set_target_checks(run: PackageRun) -> PackageRun {
  case is_release_run(run) {
    True -> PackageRun(..run, rules: apply_release_checks(run.rules))
    False -> run
  }
}

fn is_release_run(run: PackageRun) -> Bool {
  has_release_checks(run.rules) && is_release_target(run)
}

fn is_release_base(base: String) -> Bool {
  case base {
    "origin/" <> branch -> is_release_branch(branch)
    branch -> is_release_branch(branch)
  }
}

fn is_release_checkout(folder: String, git: GitFlags) -> Bool {
  let who = "the dependency check"
  find_repository(folder, given: git, who:)
  |> try(load_current_branch(_, who))
  |> unwrap("")
  |> is_release_branch
}

fn is_release_branch(branch: String) -> Bool {
  starts_with(branch, "release/") && branch != "release/"
}

/// The run of the package that discovery found, or the stop of the run.
fn create_prepared_run(
  found: Result(String, Diagnostic),
  request request: Request,
  standards standards: Standards,
  rules rules: ValidRules,
  paths paths: List(String),
) -> Result(Prepared, RunResult) {
  case found, request.changed {
    Error(diagnostic), _ -> Error(stop_run(request, standards, [diagnostic]))
    Ok(root), False ->
      Ok(Prepared(
        run: set_target_checks(PackageRun(root:, standards:, rules:, request:)),
        targets: paths,
      ))
    Ok(root), True ->
      find_changed_targets(
        set_target_checks(PackageRun(root:, standards:, rules:, request:)),
      )
  }
}

/// The word `changed`: the targets are the changed files that a full run
/// checks, the Gleam modules and the texts that a rule reads. With no such
/// file, the run reads nothing and finds nothing. When Git cannot say
/// which files changed, the run stops with exit code 2.
fn find_changed_targets(run: PackageRun) -> Result(Prepared, RunResult) {
  case
    find_changed_files(
      run.root,
      base_branch: standards.get_base_branch(run.standards),
    )
  {
    Error(reason) ->
      Error(
        stop_run(run.request, run.standards, [
          create_message_diagnostic(format_changed_files_error(reason)),
        ]),
      )
    Ok(changed) -> find_checked_targets(run, changed)
  }
}

fn find_checked_targets(
  run: PackageRun,
  changed: List(String),
) -> Result(Prepared, RunResult) {
  let texts = get_text_files(run, [run.root]).shown
  let scope = get_target_paths(run, [])
  case filter(changed, is_checked_change(_, root: run.root, scope:, texts:)) {
    [] -> Error(stop_run(run.request, run.standards, []))
    targets ->
      Ok(Prepared(run:, targets: list.map(targets, join_to_root(run.root, _))))
  }
}

/// A Gleam module under the paths of the standards, as a run with no path
/// checks, or a text that a rule of the standards reads.
fn is_checked_change(
  path: String,
  root root: String,
  scope scope: List(String),
  texts texts: List(String),
) -> Bool {
  is_gleam_in_scope(path, root:, scope:) || list.contains(texts, path)
}

fn is_gleam_in_scope(
  path: String,
  root root: String,
  scope scope: List(String),
) -> Bool {
  ends_with(path, ".gleam")
  && any(scope, is_in_scope(join_to_root(root, path), _))
}

/// The file is the path of the scope, or under its folder. The scope `.`,
/// the root of a run in the folder of the package, holds each file:
/// `join_to_root` writes those paths with no `./` before them.
fn is_in_scope(file: String, scope: String) -> Bool {
  scope == "." || is_inside_scope(file, scope)
}

fn is_inside_scope(file: String, scope: String) -> Bool {
  file == scope || starts_with(file, scope <> "/")
}

/// The root of `set_root` must be the folder of a package, with its own
/// gleam.toml.
fn validate_root(folder: String) -> Result(Nil, Diagnostic) {
  case folder, get_package_root([folder]) {
    ".", _ -> Ok(Nil)
    _, Ok(root) if root == folder -> Ok(Nil)
    _, Ok(_) -> Error(create_root_diagnostic(folder))
    _, Error(error) -> Error(diagnostics.format_discovery_error(error))
  }
}

/// A path of the command line, relative to the root that `set_root` gave.
/// An absolute path stays as it is.
fn join_to_folder(folder: String, path: String) -> String {
  case folder, starts_with(path, "/") {
    ".", _ | _, True -> path
    _, False -> folder <> "/" <> path
  }
}

/// The paths that find the package: the paths of the command line, or the
/// root of `set_root` when there is none.
fn get_discovery_paths(paths: List(String), folder: String) -> List(String) {
  case paths, folder {
    [], "." -> []
    [], _ -> [folder]
    _, _ -> paths
  }
}

fn create_root_diagnostic(folder: String) -> Diagnostic {
  Diagnostic(
    path: folder,
    place: None,
    message: "the root of set_root holds no gleam.toml: give the folder of the package, relative to the folder where the command runs",
  )
}

fn get_run_rules(rules: ValidRules, only: List(String)) -> ValidRules {
  case only {
    [name] -> set_rules_off(rules, where: is_not_run(_, get_only_names(name)))
    _ -> rules
  }
}

fn is_not_run(rule: Rule, run_names: List(String)) -> Bool {
  !list.contains(run_names, dream_quality.get_name(rule))
}

/// `fix` works with absolute paths, so the same targets name the files of
/// the copy.
fn run_fix(
  run: PackageRun,
  targets targets: List(String),
  flags flags: FixFlags,
) -> CliOutcome {
  let root = get_absolute_path(run.root)
  let run = PackageRun(..run, root:)
  let targets = list.map(targets, get_absolute_path)
  let old_files = get_old_files(run, CompareOnly)
  let first = get_moved_outcomes(root, run, targets)
  case first.failures {
    [] -> run_checked_fix(first, run:, targets:, flags:, old_files:)
    failures -> format_check_failures(failures)
  }
}

/// `fix` from a first check that read and parsed each file.
fn run_checked_fix(
  first: FixCheck,
  run run: PackageRun,
  targets targets: List(String),
  flags flags: FixFlags,
  old_files old_files: OldFiles,
) -> CliOutcome {
  let outcomes =
    omit_recorded_fixes(
      first.outcomes,
      root: run.root,
      run:,
      flags:,
      old_files:,
    )
  let outcome =
    run_fixes(root: run.root, flags:, outcomes:, check: run_open_fix_check(
      _,
      run:,
      targets:,
      flags:,
      old_files:,
    ))
  CliOutcome(exit_code: outcome.exit_code, output: outcome.output)
}

/// A first check that could not read or parse each file stops `fix`: no
/// proof covers such a file. The lines are those of a plain check, and the
/// exit code is the one of a check with a diagnostic.
fn format_check_failures(failures: List(Diagnostic)) -> CliOutcome {
  CliOutcome(
    exit_code: 2,
    output: "fix wrote nothing: the check could not read or parse these files:\n"
      <> join(list.map(failures, format_diagnostic), "\n"),
  )
}

/// The fixes of the problems that the baseline records stay out, unless
/// `--recorded` asks for them: a change then holds only the fixes of its
/// own problems, and a team fixes the old ones as a change of its own.
/// The outcomes of the files in the copy at `root`, with only the fixes
/// that stay open.
fn run_open_fix_check(
  root: String,
  run run: PackageRun,
  targets targets: List(String),
  flags flags: FixFlags,
  old_files old_files: OldFiles,
) -> List(FileOutcome) {
  get_moved_outcomes(root, run, targets).outcomes
  |> omit_recorded_fixes(root:, run:, flags:, old_files:)
}

fn omit_recorded_fixes(
  outcomes: List(FileOutcome),
  root root: String,
  run run: PackageRun,
  flags flags: FixFlags,
  old_files old_files: OldFiles,
) -> List(FileOutcome) {
  case flags.recorded, standards.get_baseline(run.standards) {
    True, _ | _, None -> outcomes
    False, Some(_folder) -> {
      let reports = filter_map(outcomes, get_outcome_report)
      let recorded =
        apply_baseline(
          run.standards,
          root:,
          problems: flat_map(reports, get_report_problems)
            |> list.map(move_problem_to_root(_, root)),
          exceptions: flat_map(reports, get_report_exceptions)
            |> list.map(move_exception_to_root(_, root)),
          mode: CompareOnly,
          ran: list.filter(get_valid_rules(run.rules), is_on)
            |> list.map(dream_quality.get_name),
          old_files:,
        ).recorded
      list.map(outcomes, omit_recorded_problems(_, recorded:, root:))
    }
  }
}

/// The baseline reads a problem at its path under the root, as a run
/// reports it.
fn move_problem_to_root(problem: Problem, root: String) -> Problem {
  set_problem_path(problem, join_to_root(root, problem.path))
}

fn move_exception_to_root(exception: Exception, root: String) -> Exception {
  Exception(..exception, problem: move_problem_to_root(exception.problem, root))
}

fn get_outcome_report(outcome: FileOutcome) -> Result(LintReport, Nil) {
  replace_error(outcome.report, Nil)
}

fn get_report_problems(report: LintReport) -> List(Problem) {
  report.problems
}

fn get_report_exceptions(report: LintReport) -> List(Exception) {
  report.exceptions
}

fn omit_recorded_problems(
  outcome: FileOutcome,
  recorded recorded: List(Problem),
  root root: String,
) -> FileOutcome {
  FileOutcome(
    ..outcome,
    report: result.map(outcome.report, omit_recorded_fixes_of_report(
      _,
      recorded:,
      root:,
    )),
  )
}

fn omit_recorded_fixes_of_report(
  report: LintReport,
  recorded recorded: List(Problem),
  root root: String,
) -> LintReport {
  LintReport(
    ..report,
    fixes: list.filter(report.fixes, is_open_fix(_, recorded:, root:)),
  )
}

fn is_open_fix(
  candidate: ProblemFix,
  recorded recorded: List(Problem),
  root root: String,
) -> Bool {
  !list.contains(recorded, move_problem_to_root(candidate.problem, root))
}

fn get_absolute_path(path: String) -> String {
  case path {
    "." -> get_current_folder()
    "/" <> _ -> path
    _ -> get_canonical_path(get_current_folder() <> "/" <> path)
  }
}

/// The outcome of each file of the package at `root`, with the targets of
/// the run moved from the root of the run to it.
fn get_moved_outcomes(
  root: String,
  run run: PackageRun,
  targets targets: List(String),
) -> FixCheck {
  let moved = PackageRun(..run, root:)
  let files =
    get_run_files(moved, list.map(targets, set_target_root(_, run.root, root)))
  let outcomes =
    run_package(
      files.files,
      run.rules,
      types: load_run_types(root, get_valid_rules(run.rules)),
    ).files
    |> apply_file_exceptions(
      files: files.files,
      exceptions: standards.get_file_exceptions(run.standards),
      rules: get_valid_rules(run.rules),
    )
  FixCheck(
    outcomes:,
    failures: flatten([
      files.expansion.diagnostics,
      files.walked.diagnostics,
      files.texts.diagnostics,
      filter_map(outcomes, get_outcome_failure),
    ]),
  )
}

/// The diagnostic of a file that the check could not read or parse.
fn get_outcome_failure(outcome: FileOutcome) -> Result(Diagnostic, Nil) {
  case outcome.report {
    Ok(_) -> Error(Nil)
    Error(error) -> Ok(diagnostics.format_lint_error(error, outcome.read_path))
  }
}

/// A file that the paths name, that is not a Gleam module, and that no
/// rule of the run reads as text.
fn is_unread_target(
  target: String,
  run run: PackageRun,
  shown shown: List(String),
) -> Bool {
  case ends_with(target, ".gleam"), is_file(target) {
    False, Ok(True) ->
      !list.contains(shown, get_repository_relative_path(run.root, target))
    _, _ -> False
  }
}

fn create_unread_target_diagnostic(target: String) -> Diagnostic {
  Diagnostic(
    path: target,
    place: None,
    message: "not a Gleam file, and no rule of the run reads it as text",
  )
}

/// The target relative to the root `from`, under the root `to`. The run
/// checks only targets in its package.
fn set_target_root(target: String, from from: String, to to: String) -> String {
  to <> drop_start(target, length(from))
}

fn get_run_files(run: PackageRun, targets: List(String)) -> RunFiles {
  let resolved =
    get_target_paths(run, targets)
    |> list.map(get_canonical_path)
    |> unique
  let expansion = files.load_target_files(resolved, root: run.root)
  let walked = get_walked_files(run)
  let package_files =
    walked.files
    |> unique
    |> list.map(get_repository_relative_path(run.root, _))
  let checked =
    unique(expansion.files)
    |> filter(is_in_package(_, run))
  let unchecked = get_unchecked_files(run, walked, checked)
  let texts = get_text_files(run, resolved)
  let expansion =
    Expansion(
      ..expansion,
      diagnostics: append(
        expansion.diagnostics,
        resolved
          |> filter(is_unread_target(_, run:, shown: texts.shown))
          |> list.map(create_unread_target_diagnostic),
      ),
    )
  let read =
    flatten([
      list.map(checked, create_checked_file(_, run)),
      list.map(unchecked, create_unchecked_file(_, run.root)),
      texts.files,
    ])
  let read_paths = list.map(read, get_package_report_path)
  let files =
    texts.paths
    |> filter(is_missing_path(_, read_paths))
    |> list.map(create_listed_file(_, run.root))
    |> append(read, _)
    |> sort(get_package_file_order)
  RunFiles(
    files:,
    expansion:,
    walked:,
    texts:,
    package_files:,
    checked:,
    targets: resolved,
  )
}

/// Resolves the target paths, reads every file of the run, then runs the
/// rules. Command line paths replace the paths of the standards; with
/// neither, the package root is the target. The files that the targets
/// expand to report problems. When a rule with the input `AllFiles` is on,
/// the rest of the package is read too, so that the rule sees every module;
/// those files report nothing. Every path pattern must match a file of the
/// package.
fn run_check(run: PackageRun, targets: List(String)) -> RunResult {
  let found = find_problems(run, targets)
  let written = save_run_documents(run, found.diagnostics)
  let setup = get_baseline_setup(run, found:, targets:)
  let baseline =
    apply_baseline(
      run.standards,
      root: run.root,
      problems: found.lint.problems,
      exceptions: found.lint.exceptions,
      mode: setup.mode,
      ran: list.filter(get_valid_rules(run.rules), is_on)
        |> list.map(dream_quality.get_name),
      old_files: get_old_files(run, setup.mode),
    )
  option.map(setup.copy, delete_copy)
  let messages = run_message_rules(run)
  let repository = run_repository_rules(run)
  create_result(
    request: run.request,
    standards: run.standards,
    rules: count_message_rules(
      found.rules,
      rules: get_valid_rules(run.rules),
      messages: messages.messages,
    )
      |> filter(is_not_repository_result)
      |> append(count_repository_rules(
        get_valid_rules(run.rules),
        repository.tracked,
      )),
    lint: LintRun(
      ..found.lint,
      problems: flatten([
        baseline.failing,
        messages.problems,
        repository.problems,
      ]),
      diagnostics: flatten([
        found.diagnostics,
        written.1,
        setup.diagnostics,
        baseline.diagnostics,
        messages.diagnostics,
        repository.diagnostics,
      ]),
    ),
  )
  |> set_document_states(
    flatten([written.0, baseline.states, create_types_note(run, setup.note)]),
  )
  |> set_recorded_problems(baseline.recorded)
  |> set_gone_places(baseline.gone)
  |> set_old_problems(baseline.old)
  |> set_stale_lines(baseline.stale)
  |> set_strict(baseline.strict)
  |> set_start_numbers(get_compared_start(setup.start, strict: baseline.strict))
  |> set_notes(flatten([messages.notes, repository.notes, setup.notes]))
}

/// The problems of the rules that read the files of Git. A run outside Git
/// runs none of them, and says so in a note, as for the rules of messages.
/// A command of Git that fails makes the run incomplete.
fn run_repository_rules(run: PackageRun) -> RepositoryChecked {
  let rules =
    filter(get_valid_rules(run.rules), is_on) |> filter(is_repository_check)
  case rules {
    [] ->
      RepositoryChecked(problems: [], diagnostics: [], notes: [], tracked: None)
    _ -> run_repository_check(run, rules)
  }
}

fn run_repository_check(
  run: PackageRun,
  rules: List(Rule),
) -> RepositoryChecked {
  case find_repository(run.root, given: run.request.git, who: "the run") {
    Error(reason) ->
      RepositoryChecked(
        problems: [],
        diagnostics: [],
        notes: [
          "The rules of the repository did not read Git: "
          <> format_branch_error(reason)
          <> ".",
        ],
        tracked: None,
      )
    Ok(repository) ->
      run_read_repository_rules(
        load_rule_repository(run, repository:, rules:),
        rules: run.rules,
      )
  }
}

fn run_read_repository_rules(
  read: Result(RepositoryFiles, RepositoryReadError),
  rules rules: ValidRules,
) -> RepositoryChecked {
  case read {
    Ok(files) ->
      RepositoryChecked(
        problems: run_rules_on_repository(files, rules),
        diagnostics: [],
        notes: [],
        tracked: Some(list.length(get_tracked_files(files))),
      )
    Error(reason) ->
      RepositoryChecked(
        problems: [],
        diagnostics: [
          create_message_diagnostic(
            "The rules of the repository could not read Git: "
            <> format_repository_read_error(reason),
          ),
        ],
        notes: [],
        tracked: None,
      )
  }
}

fn format_repository_read_error(error: RepositoryReadError) -> String {
  case error {
    StartFailed(cause:) -> format_branch_error(cause)
    FilesFailed(cause:) -> format_repository_files_error(cause)
  }
}

fn load_rule_repository(
  run: PackageRun,
  repository repository: Repository,
  rules rules: List(Rule),
) -> Result(RepositoryFiles, RepositoryReadError) {
  use start <- result.try(
    find_branch_start(
      repository,
      base_branch: standards.get_base_branch(run.standards),
      who: "the rules of the repository",
    )
    |> map_error(StartFailed),
  )
  load_repository_files(
    repository,
    start:,
    ignore_paths: rules |> flat_map(get_ignore_paths) |> unique,
  )
  |> map_error(FilesFailed)
}

/// A rule of the repository counts the files that Git tracks, and has no
/// numbers when the run did not read Git.
fn count_repository_rules(
  rules: List(Rule),
  tracked: Option(Int),
) -> List(RuleResult) {
  case tracked {
    None -> []
    Some(files) ->
      rules
      |> filter(is_on)
      |> filter(is_repository_check)
      |> list.map(create_repository_rule_result(_, files))
  }
}

/// The run of the files counts a rule of the repository with no file, so
/// that count gives way to the count of the files of Git.
fn is_not_repository_result(ran: RuleResult) -> Bool {
  case get_fact_input(ran.facts) {
    RepositoryFacts(..) -> False
    EachModule | AllModules | TextFileFacts(..) | Messages(..) | Reader(..) ->
      True
  }
}

fn create_repository_rule_result(rule: Rule, files: Int) -> RuleResult {
  RuleResult(facts: get_rule_facts(rule), files:, microseconds: 0)
}

/// The note of a run whose rules that read types were not compared with
/// the start of the branch.
fn create_types_note(
  run: PackageRun,
  note: Option(String),
) -> List(DocumentState) {
  case note {
    Some(reason) -> [
      DocumentTypesNotCompared(path: get_baseline_path(run), reason:),
    ]
    None -> []
  }
}

/// The folder of the baseline. The old side runs only with a baseline, so
/// the empty path is never written.
fn get_baseline_path(run: PackageRun) -> String {
  standards.get_baseline(run.standards)
  |> to_result(Nil)
  |> unwrap("")
}

/// Where the proof of a move reads the old files: the copy of the start of
/// the branch in `check`, else the last commit. A package with no baseline
/// or not in Git has none.
fn get_old_files(run: PackageRun, mode: BaselineMode) -> OldFiles {
  case mode, standards.get_baseline(run.standards) {
    CheckBranch(root:, ..), _ -> CopiedCommit(root:)
    _, None -> NoOldFiles
    _, Some(_folder) -> get_last_commit(run)
  }
}

fn get_last_commit(run: PackageRun) -> OldFiles {
  // Old files are an extra: with no repository, whatever Git said, the
  // run checks every file as new.
  case load_repository(run.root, given: run.request.git) {
    Ok(repository) -> LastCommit(repository)
    Error(GitNotStarted(..)) | Error(NoRepository(..)) -> NoOldFiles
  }
}

/// Runs the rules on the files of the targets, and writes nothing.
fn find_problems(run: PackageRun, targets: List(String)) -> Found {
  let RunFiles(
    files:,
    expansion:,
    walked:,
    texts:,
    package_files:,
    checked:,
    targets: resolved,
  ) = get_run_files(run, targets)
  let run_types = load_run_types(run.root, get_valid_rules(run.rules))
  let outcome = run_package(files, run.rules, types: run_types)
  let #(found, missing) = split_outcomes(outcome.files, files)
  let gone =
    get_gone_outcomes(
      standards.get_file_exceptions(run.standards),
      known: append(
        get_all_paths(run, texts.paths),
        list.map(missing, get_outcome_read_path),
      ),
      rules: get_valid_rules(run.rules),
    )
    |> filter(is_shown_outcome(_, run:, targets: resolved))
    |> list.map(move_to_root(_, run.root))
  let missing =
    missing
    |> filter(is_shown_outcome(_, run:, targets: resolved))
    |> list.map(move_to_root(_, run.root))
  let lint =
    append(found, missing)
    |> apply_file_exceptions(
      files: append(files, list.map(missing, create_missing_file(_, run.root))),
      exceptions: standards.get_file_exceptions(run.standards),
      rules: get_valid_rules(run.rules),
    )
    |> append(gone)
    |> add_outcomes(empty_lint)
  Found(
    lint:,
    diagnostics: flatten([
      expansion.diagnostics,
      walked.diagnostics,
      texts.diagnostics,
      get_pattern_diagnostics(run, package_files),
      get_types_diagnostics(
        run_types,
        rules: get_valid_rules(run.rules),
        files: package_files,
      ),
      get_coverage_diagnostics(
        run:,
        expansion:,
        checked: append(checked, texts.shown),
        package_files:,
      ),
      lint.diagnostics,
    ])
      // The walk of the Gleam files and the walk of the texts can each
      // meet the same path that they cannot read.
      |> unique,
    rules: filter_map(outcome.rules, create_rule_result(
      _,
      get_valid_rules(run.rules),
    )),
  )
}

/// What the baseline does in this run. `check` and a full run with a
/// baseline ask Git where the branch began. In a branch that does not
/// change the rules, they run the same rules on a copy of the package at
/// that commit.
fn get_baseline_setup(
  run: PackageRun,
  found found: Found,
  targets targets: List(String),
) -> BaselineSetup {
  get_baseline_mode(run.request, diagnostics: found.diagnostics, targets:)
  |> create_baseline_setup(run, found:, mode: _)
}

fn create_baseline_setup(
  run: PackageRun,
  found found: Found,
  mode mode: BaselineMode,
) -> BaselineSetup {
  case is_branch_check(run, found.diagnostics), is_branch_writing(run, mode) {
    True, _ -> get_check_setup(run, judging: get_judging(run, found.lint))
    False, True -> get_write_setup(run, judging: get_judging(run, found.lint))
    False, False ->
      BaselineSetup(
        mode:,
        diagnostics: [],
        copy: None,
        note: None,
        start: no_compare,
        notes: [],
      )
  }
}

/// The start of the branch judges each problem: a problem with a line can
/// be one that the branch brought back, when the line had no problem at
/// the start. It also judges each line with no problem. A run with no
/// problem and no such line has nothing for it to judge, so its result is
/// the same whatever the start has.
fn get_judging(run: PackageRun, lint: LintRun) -> Judging {
  let trial =
    apply_baseline(
      run.standards,
      root: run.root,
      problems: lint.problems,
      exceptions: lint.exceptions,
      mode: CheckOnBaseBranch,
      ran: list.filter(get_valid_rules(run.rules), is_on)
        |> list.map(dream_quality.get_name),
      old_files: NoOldFiles,
    )
  let typed = get_typed_names(get_valid_rules(run.rules))
  Judging(
    unjudged: lint.problems == [] && is_trial_clean(trial),
    lined: list.filter(trial.recorded, is_problem_of(_, typed)),
    unlined: list.filter(trial.failing, is_problem_of(_, typed)),
  )
}

/// Whether the trial of the baseline found no stale and no gone entry.
fn is_trial_clean(trial: BaselineOutcome) -> Bool {
  trial.stale == [] && trial.gone == []
}

fn get_typed_names(rules: List(Rule)) -> List(String) {
  rules
  |> list.filter(is_types_check)
  |> list.map(dream_quality.get_name)
}

fn is_problem_of(problem: Problem, names: List(String)) -> Bool {
  list.contains(names, problem.rule)
}

/// The problems of the same rules at the start of the branch. When they
/// stop there, the rules that read no types run alone. If that works and
/// each problem of a rule that reads types has its line, those problems
/// count as old, and the note says why: a run must never stop the repair
/// of a start that does not compile. A run with nothing to judge does not
/// need the start, unless it shows or keeps the numbers of the start.
fn run_old_side(
  run: PackageRun,
  root root: String,
  judging judging: Judging,
) -> Result(OldSide, String) {
  case judging.unjudged, is_numbered_run(run.request) {
    True, False ->
      Ok(OldSide(
        problems: [],
        kept: [],
        note: None,
        start: NoStartNumbers(nothing_to_judge),
      ))
    True, True ->
      run_judged_old_side(run, root:, judging:)
      |> try_recover(create_viewed_side)
    False, _ -> run_judged_old_side(run, root:, judging:)
  }
}

/// The numbers are only a view: a run with nothing to judge passes
/// whatever the start has, so a start that stops gives no numbers, and
/// the reason says why.
fn create_viewed_side(message: String) -> Result(OldSide, String) {
  Ok(OldSide(problems: [], kept: [], note: None, start: NoStartNumbers(message)))
}

/// `--numbers` shows the numbers of the start, and a SARIF log keeps them.
fn is_numbered_run(request: Request) -> Bool {
  request.numbered || is_repository_output(request)
}

fn run_judged_old_side(
  run: PackageRun,
  root root: String,
  judging judging: Judging,
) -> Result(OldSide, String) {
  case run_on_copy(run, root:) {
    Ok(found) ->
      Ok(OldSide(
        problems: found.lint.problems,
        kept: [],
        note: None,
        start: NumbersAtStart(get_start_rule_numbers(found)),
      ))
    Error(message) ->
      run_old_side_without_types(run, root:, judging:, message:)
      |> result.map_error(add_start_words)
  }
}

fn run_old_side_without_types(
  run: PackageRun,
  root root: String,
  judging judging: Judging,
  message message: String,
) -> Result(OldSide, String) {
  let untyped =
    PackageRun(..run, rules: set_rules_off(run.rules, where: is_types_check))
  case has_typed_rule(get_valid_rules(run.rules)), judging.unlined {
    True, [] ->
      run_on_copy(untyped, root:)
      |> result.map(add_lined(_, judging:, message:))
      |> map_error(add_copy_failure(message, _))
    _, _ -> Error(message)
  }
}

/// The reason that the rules that read types did not run, and the reason
/// that the other rules did not run either.
fn add_copy_failure(message: String, failure: String) -> String {
  message <> ". The other rules did not run on that commit either: " <> failure
}

fn add_start_words(message: String) -> String {
  "the same rules stop on the commit where the branch began: " <> message
}

/// The numbers of the start would leave out the rules that read types, so
/// the run has none.
fn add_lined(
  found: Found,
  judging judging: Judging,
  message message: String,
) -> OldSide {
  OldSide(
    problems: found.lint.problems,
    kept: judging.lined,
    start: NoStartNumbers(
      "the rules that read types stop on the commit where the branch began: "
      <> message,
    ),
    note: Some(
      "The rules that read types were not compared with the commit where the branch began, so each of their problems that has its line counts as old. At that commit, "
      <> message,
    ),
  )
}

fn is_branch_check(run: PackageRun, diagnostics: List(Diagnostic)) -> Bool {
  run.request.check && diagnostics == []
}

/// A full run that writes the baseline compares with the start of the
/// branch.
fn is_branch_writing(run: PackageRun, mode: BaselineMode) -> Bool {
  mode == WriteWhenRecorded(None)
  && standards.get_baseline(run.standards) != None
}

fn get_check_setup(run: PackageRun, judging judging: Judging) -> BaselineSetup {
  case get_branch_start(run, "check") {
    Error(error) -> create_check_stop(format_branch_error(error))
    Ok(OnBaseBranch) ->
      BaselineSetup(
        CheckOnBaseBranch,
        [],
        None,
        None,
        NoStartNumbers(on_base_branch),
        [],
      )
    Ok(StartedAt(commit:, repository:)) ->
      copy_start(commit, repository:, who: "check")
      |> create_check_branch_setup(run, copy: _, judging:)
  }
}

fn get_branch_start(
  run: PackageRun,
  who: String,
) -> Result(BranchStart, BranchError) {
  use repository <- try(find_repository(run.root, given: run.request.git, who:))
  find_branch_start(
    repository,
    base_branch: standards.get_base_branch(run.standards),
    who:,
  )
}

/// A full run in a branch. With no Git or no base commit, it does not
/// stop: each problem with no line fails, as on the base branch, and the
/// run says why. A Git folder from the command line must be right, but
/// it can have no base branch, such as in a new repository.
fn get_write_setup(run: PackageRun, judging judging: Judging) -> BaselineSetup {
  case
    find_repository(run.root, given: run.request.git, who: "The run"),
    run.request.git.place
  {
    Ok(repository), _ -> get_branch_write_setup(run, repository, judging:)
    Error(error), Some(_given) -> create_check_stop(format_branch_error(error))
    Error(error), None -> create_noted_setup(format_branch_error(error), None)
  }
}

fn get_branch_write_setup(
  run: PackageRun,
  repository: Repository,
  judging judging: Judging,
) -> BaselineSetup {
  case
    find_branch_start(
      repository,
      base_branch: standards.get_base_branch(run.standards),
      who: "The run",
    )
  {
    Ok(OnBaseBranch) ->
      BaselineSetup(
        WriteWhenRecorded(None),
        [],
        None,
        None,
        NoStartNumbers(on_base_branch),
        [],
      )
    Ok(StartedAt(commit:, repository:)) ->
      copy_start(commit, repository:, who: "The run")
      |> create_write_branch_setup(run, copy: _, judging:)
    Error(error) -> create_noted_setup(format_branch_error(error), None)
  }
}

fn create_noted_setup(message: String, copy: Option(String)) -> BaselineSetup {
  BaselineSetup(
    WriteWhenRecorded(Some(message)),
    [],
    copy,
    None,
    NoStartNumbers(message),
    [],
  )
}

fn copy_start(
  commit: String,
  repository repository: Repository,
  who who: String,
) -> StartCopy {
  let folder = get_temporary_folder()
  StartCopy(
    root: copy_commit(commit, repository:, folder:, who:)
      |> result.map(get_canonical_path),
    folder:,
  )
}

fn create_check_branch_setup(
  run: PackageRun,
  copy copy: StartCopy,
  judging judging: Judging,
) -> BaselineSetup {
  case copy.root {
    Error(error) -> {
      let message = format_branch_error(error)
      BaselineSetup(
        CompareOnly,
        [create_check_diagnostic(message)],
        Some(copy.folder),
        None,
        NoStartNumbers(message),
        [],
      )
    }
    Ok(root) -> load_check_setup(run, root:, folder: copy.folder, judging:)
  }
}

fn load_check_setup(
  run: PackageRun,
  root root: String,
  folder folder: String,
  judging judging: Judging,
) -> BaselineSetup {
  case compare_rules(run.root, start: root) {
    Error(failure) ->
      create_check_mode(Error(format_failure(failure)), root:, folder:)
    Ok(ChangedRules) ->
      BaselineSetup(
        CheckStrict,
        [],
        Some(folder),
        None,
        NoStartNumbers(rules_change),
        [],
      )
    Ok(StartRulesUnreadable(cause:)) ->
      create_unreadable_start_setup(CheckStrict, cause:, folder:)
    Ok(SameRules) ->
      run_old_side(run, root:, judging:)
      |> create_check_mode(root:, folder:)
  }
}

fn create_check_mode(
  found: Result(OldSide, String),
  root root: String,
  folder folder: String,
) -> BaselineSetup {
  case found {
    Ok(OldSide(problems:, kept:, note:, start:)) ->
      BaselineSetup(
        CheckBranch(root:, problems:, kept:),
        [],
        Some(folder),
        note,
        start,
        [],
      )
    Error(message) ->
      BaselineSetup(
        CompareOnly,
        [create_check_diagnostic(message)],
        Some(folder),
        None,
        NoStartNumbers(message),
        [],
      )
  }
}

fn create_write_branch_setup(
  run: PackageRun,
  copy copy: StartCopy,
  judging judging: Judging,
) -> BaselineSetup {
  case copy.root {
    Error(error) ->
      create_noted_setup(format_branch_error(error), Some(copy.folder))
    Ok(root) -> load_write_setup(run, root:, folder: copy.folder, judging:)
  }
}

fn load_write_setup(
  run: PackageRun,
  root root: String,
  folder folder: String,
  judging judging: Judging,
) -> BaselineSetup {
  case compare_rules(run.root, start: root) {
    Error(failure) -> create_unread_package_setup(failure, folder:)
    Ok(ChangedRules) ->
      BaselineSetup(
        WriteStrict,
        [],
        Some(folder),
        None,
        NoStartNumbers(rules_change),
        [],
      )
    Ok(StartRulesUnreadable(cause:)) ->
      create_unreadable_start_setup(WriteStrict, cause:, folder:)
    Ok(SameRules) ->
      run_old_side(run, root:, judging:)
      |> create_write_mode(root:, folder:)
  }
}

fn create_write_mode(
  found: Result(OldSide, String),
  root root: String,
  folder folder: String,
) -> BaselineSetup {
  case found {
    Ok(OldSide(problems:, kept:, note:, start:)) ->
      BaselineSetup(
        WriteInBranch(root:, problems:, kept:),
        [],
        Some(folder),
        note,
        start,
        [],
      )
    Error(message) -> create_noted_setup(message, Some(folder))
  }
}

/// Runs the same rules on the copy of the package at the commit where the
/// branch began, and writes nothing. The paths of the problems are
/// canonical, so the root of the copy is too: a temporary folder can be
/// under a link, such as /var on macOS.
fn run_on_copy(run: PackageRun, root root: String) -> Result(Found, String) {
  let request =
    Request(..run.request, writes: False, check: False, record: None)
  use Nil <- try(
    copy_dependencies(get_valid_rules(run.rules), from: run.root, to: root)
    |> map_error(format_failure),
  )
  let found = find_problems(PackageRun(..run, root:, request:), [])
  case found.diagnostics {
    [] -> Ok(found)
    [first, ..] -> Error(first.message)
  }
}

/// The rules with the types, when the run has them. Without them, a rule
/// that reads types looks at nothing, and the diagnostics say why.
fn run_package(
  files: List(PackageFile),
  rules: ValidRules,
  types run_types: RunTypes,
) -> PackageOutcome {
  case run_types {
    TypesReady(types) -> run_typed_rules_on_package(files, rules, types)
    NoTypedRule | TypesMissing(..) -> run_rules_on_package(files, rules)
  }
}

/// The numbers of each rule in the run on the commit where the branch
/// began, counted as the run counts its own.
fn get_start_rule_numbers(found: Found) -> List(RuleNumbers) {
  create_run_result(
    rules: found.rules,
    problems: found.lint.problems,
    diagnostics: [],
  )
  |> set_exceptions(found.lint.exceptions)
  |> get_rule_numbers
}

/// A strict check compares no number: the branch changes the rules, so an
/// old number would come from other rules.
fn get_compared_start(
  start: StartNumbers,
  strict strict: Bool,
) -> StartNumbers {
  case strict {
    True -> NoStartNumbers(rules_change)
    False -> start
  }
}

const no_compare =
  NoStartNumbers(
    "only check, and a full run of a package with a baseline, compare with the commit where the branch began",
  )

const on_base_branch = "the run is on the base branch"

const rules_change = "the branch changes the rules"

/// A start whose rules do not parse counts as a change of the rules, and
/// the run says so with the words of the parser.
fn create_unreadable_start_setup(
  mode: BaselineMode,
  cause cause: Failure,
  folder folder: String,
) -> BaselineSetup {
  BaselineSetup(mode, [], Some(folder), None, NoStartNumbers(rules_change), [
    "The rules at the commit where the branch began do not parse, so the run counts the rules of the branch as changed: "
    <> format_failure(cause),
  ])
}

const nothing_to_judge =
  "the run has no problem to judge, so it did not run the commit where the branch began"

fn create_check_stop(message: String) -> BaselineSetup {
  BaselineSetup(
    CompareOnly,
    [create_check_diagnostic(message)],
    None,
    None,
    NoStartNumbers(message),
    [],
  )
}

/// A file of the package that the comparison with the start of the
/// branch cannot read stops the run, as in `check`: the run cannot tell
/// whether the branch changed the rules.
fn create_unread_package_setup(
  failure: Failure,
  folder folder: String,
) -> BaselineSetup {
  let message = format_failure(failure)
  BaselineSetup(
    CompareOnly,
    [create_check_diagnostic(message)],
    Some(folder),
    None,
    NoStartNumbers(message),
    [],
  )
}

fn create_check_diagnostic(message: String) -> Diagnostic {
  Diagnostic(path: "", place: None, message:)
}

fn get_baseline_mode(
  request: Request,
  diagnostics diagnostics: List(Diagnostic),
  targets targets: List(String),
) -> BaselineMode {
  case diagnostics, request.record, is_whole_writing_run(request, targets) {
    [_, ..], _, _ -> CompareOnly
    [], Some(rule), _ -> RecordRule(rule)
    [], None, True -> WriteWhenRecorded(None)
    [], None, False -> CompareOnly
  }
}

fn is_whole_writing_run(request: Request, targets: List(String)) -> Bool {
  request.writes && targets == []
}

/// A full run of the command line with no diagnostic writes the files of
/// the standards. `check` compares them. Any other run writes nothing.
fn save_run_documents(
  run: PackageRun,
  diagnostics: List(Diagnostic),
) -> #(List(DocumentState), List(Diagnostic)) {
  case run.request.writes, run.request.check, diagnostics {
    True, _, [] -> save_documents(run.standards, root: run.root)
    _, True, [] -> compare_documents(run.standards, root: run.root)
    _, _, _ -> #([], [])
  }
}

/// The outcomes of the files of the run, and the outcomes of files that
/// do not exist, which a check of texts reported.
fn split_outcomes(
  outcomes: List(FileOutcome),
  files: List(PackageFile),
) -> #(List(FileOutcome), List(FileOutcome)) {
  let read_paths = list.map(files, get_package_read_path)
  list.partition(outcomes, is_outcome_of(_, read_paths))
}

fn is_outcome_of(outcome: FileOutcome, read_paths: List(String)) -> Bool {
  list.contains(read_paths, outcome.read_path)
}

/// A file that does not exist reports only when it is inside the paths of
/// the run.
fn is_shown_outcome(
  outcome: FileOutcome,
  run run: PackageRun,
  targets targets: List(String),
) -> Bool {
  is_shown_text(outcome.read_path, run:, targets:)
}

/// The outcome of a file that does not exist, at its place under the root,
/// as the outcome of each other file.
fn move_to_root(outcome: FileOutcome, root: String) -> FileOutcome {
  FileOutcome(..outcome, read_path: join_to_root(root, outcome.read_path))
}

/// A file that does not exist, as a text, so that an exception of the
/// standards can cover its problem.
fn create_missing_file(outcome: FileOutcome, root: String) -> PackageFile {
  CheckedText(
    read_path: outcome.read_path,
    report_path: get_repository_relative_path(root, outcome.read_path),
    skipped_rules: [],
  )
}

/// Every path of the package, from the walk of the texts when the run
/// made one. A run with no exception of the standards needs none.
fn get_all_paths(run: PackageRun, text_paths: List(String)) -> List(String) {
  case standards.get_file_exceptions(run.standards), text_paths {
    [], _ -> []
    _, [] -> walk_package(run.root).paths
    _, paths -> paths
  }
}

fn get_outcome_read_path(outcome: FileOutcome) -> String {
  outcome.read_path
}

fn create_listed_file(path: String, root: String) -> PackageFile {
  ListedFile(read_path: join_to_root(root, path), report_path: path)
}

fn get_package_report_path(file: PackageFile) -> String {
  file.report_path
}

fn get_package_read_path(file: PackageFile) -> String {
  file.read_path
}

/// The rules that ran, where each rule of messages that is on counts the
/// messages of its kinds that the run read, in place of files. A rule of
/// messages that the run did not list yet comes after the others, so the
/// reports find its why and the guidance of the team. A rule of messages
/// that read no message did not run, so it has no result and no numbers.
fn count_message_rules(
  ran: List(RuleResult),
  rules rules: List(Rule),
  messages messages: List(SourceMessage),
) -> List(RuleResult) {
  let counted = list.map(ran, set_message_counts(_, messages))
  let names = list.map(ran, get_ran_name)
  rules
  |> filter(is_on)
  |> filter(is_message_rule)
  |> filter(is_not_named(_, names))
  |> list.map(create_message_rule_result(_, messages))
  |> append(counted, _)
  |> filter(has_read_something)
}

/// A rule of messages ran when it read a message.
fn has_read_something(ran: RuleResult) -> Bool {
  case get_fact_input(ran.facts) {
    Messages(..) -> ran.files > 0
    EachModule
    | AllModules
    | TextFileFacts(..)
    | Reader(..)
    | RepositoryFacts(..) -> True
  }
}

fn set_message_counts(
  ran: RuleResult,
  messages: List(SourceMessage),
) -> RuleResult {
  case get_fact_input(ran.facts) {
    Messages(kinds:) ->
      RuleResult(..ran, files: count_kind_messages(kinds, messages))
    EachModule
    | AllModules
    | TextFileFacts(..)
    | Reader(..)
    | RepositoryFacts(..) -> ran
  }
}

fn create_message_rule_result(
  rule: Rule,
  messages: List(SourceMessage),
) -> RuleResult {
  RuleResult(
    facts: get_rule_facts(rule),
    files: count_kind_messages(get_message_kinds(rule), messages),
    microseconds: 0,
  )
}

/// The count of messages of the kinds that a rule reads.
fn count_kind_messages(
  kinds: List(MessageKind),
  messages: List(SourceMessage),
) -> Int {
  list.count(messages, is_message_of(_, kinds))
}

fn is_message_of(source: SourceMessage, kinds: List(MessageKind)) -> Bool {
  list.contains(kinds, source.message.kind)
}

fn is_message_rule(rule: Rule) -> Bool {
  get_message_kinds(rule) != []
}

fn is_not_named(rule: Rule, names: List(String)) -> Bool {
  !list.contains(names, dream_quality.get_name(rule))
}

fn get_ran_name(ran: RuleResult) -> String {
  get_fact_name(ran.facts)
}

/// The rule of a rule run, with its files and its time.
fn create_rule_result(
  work: RuleRun,
  rules: List(Rule),
) -> Result(RuleResult, Nil) {
  rules
  |> find(has_name(_, work.name))
  |> result.map(add_rule_work(_, work))
}

fn add_rule_work(rule: Rule, work: RuleRun) -> RuleResult {
  RuleResult(
    facts: get_rule_facts(rule),
    files: work.files,
    microseconds: work.microseconds,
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

/// The path under the root, with no `./` before it, as the docs show it.
fn join_to_root(root: String, path: String) -> String {
  get_canonical_path(root <> "/" <> path)
}

/// Every Gleam file under the package root, when a path pattern must be
/// matched against the package or a rule with the input `AllFiles` is on.
/// Otherwise the run reads only the files that it reports on.
fn get_walked_files(run: PackageRun) -> Expansion {
  case is_walk_needed(run) {
    True -> files.load_files(run.root, root: run.root)
    False -> Expansion(files: [], diagnostics: [])
  }
}

/// Whether the run must walk the package: a rule has patterns, reads all
/// files, or reads types and must say when it covers no public module.
fn is_walk_needed(run: PackageRun) -> Bool {
  has_patterns(run) || is_file_walk_needed(get_valid_rules(run.rules))
}

fn is_file_walk_needed(rules: List(Rule)) -> Bool {
  any(rules, is_all_files_rule_on) || has_typed_rule(rules)
}

fn has_patterns(run: PackageRun) -> Bool {
  standards.get_exclude(run.standards) != []
  || any(get_valid_rules(run.rules), has_rule_patterns)
}

fn has_rule_patterns(rule: Rule) -> Bool {
  get_include(rule) != [] || get_exclude(rule) != []
}

fn is_all_files_rule_on(rule: Rule) -> Bool {
  get_input(rule) == AllFiles && get_severity(rule) != Off
}

/// A pattern that matches no file of the package is most likely a typo, so
/// the run reports it: the run's own `exclude`, then each rule's `include`
/// and `exclude`.
fn get_pattern_diagnostics(
  run: PackageRun,
  package_files: List(String),
) -> List(Diagnostic) {
  flatten([
    get_unmatched_diagnostics(
      "exclude",
      standards.get_exclude(run.standards),
      package_files,
    ),
    get_valid_rules(run.rules)
      |> filter(is_on)
      |> filter(has_team_patterns(_, standards.get_packages(run.standards)))
      |> flat_map(get_rule_pattern_diagnostics(_, package_files)),
  ])
}

/// A rule whose include and exclude the team wrote: a rule of its own, or a
/// rule of a rule package with patterns that the team changed. The patterns
/// of a package fit many packages, so a pattern of a package that matches
/// nothing here is no typo.
fn has_team_patterns(rule: Rule, packages: List(RulePackage)) -> Bool {
  !any(flat_map(packages, get_package_rules), has_same_patterns(_, rule))
}

fn has_same_patterns(first: Rule, rule: Rule) -> Bool {
  dream_quality.get_name(first) == dream_quality.get_name(rule)
  && has_same_file_patterns(first, rule)
}

fn has_same_file_patterns(first: Rule, rule: Rule) -> Bool {
  get_include(first) == get_include(rule)
  && get_exclude(first) == get_exclude(rule)
}

fn get_rule_pattern_diagnostics(
  rule: Rule,
  package_files: List(String),
) -> List(Diagnostic) {
  let name = dream_quality.get_name(rule)
  let rule_files = get_rule_files(rule, package_files)
  append(
    get_unmatched_diagnostics(name <> " include", get_include(rule), rule_files),
    get_unmatched_diagnostics(name <> " exclude", get_exclude(rule), rule_files),
  )
}

/// The files that the patterns of a rule are about: the modules of the
/// package, or the texts that the rule reads.
fn get_rule_files(rule: Rule, package_files: List(String)) -> List(String) {
  case is_text_check(rule), get_text_paths(rule) {
    True, [_, ..] -> get_text_paths(rule)
    _, _ -> package_files
  }
}

fn get_unmatched_diagnostics(
  label label: String,
  patterns patterns: List(String),
  package_files package_files: List(String),
) -> List(Diagnostic) {
  patterns
  |> filter(is_unmatched(_, package_files))
  |> list.map(create_unmatched_diagnostic(_, label))
}

fn is_unmatched(pattern: String, package_files: List(String)) -> Bool {
  !any(package_files, is_match(pattern, _))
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
      get_valid_rules(run.rules)
      |> filter(is_uncovering_rule(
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
  is_active_pattern_rule(rule, package_files:)
  && !any(get_rule_files(rule, package_files), is_covered(
    relative: _,
    rule: rule,
    run: run,
  ))
}

/// Whether the rule is on, and has patterns with no problem.
fn is_active_pattern_rule(
  rule: Rule,
  package_files package_files: List(String),
) -> Bool {
  get_severity(rule) != Off && has_valid_patterns(rule, package_files:)
}

fn has_valid_patterns(
  rule: Rule,
  package_files package_files: List(String),
) -> Bool {
  has_rule_patterns(rule)
  && get_rule_pattern_diagnostics(rule, package_files) == []
}

fn is_covered(
  relative relative: String,
  rule rule: Rule,
  run run: PackageRun,
) -> Bool {
  !any(standards.get_exclude(run.standards), is_match(_, relative))
  && !rule_files.is_skipped(rule, relative)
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
  let relative = get_repository_relative_path(run.root, path)
  !any(standards.get_exclude(run.standards), is_match(_, relative))
}

/// The files of the package that the targets left out, when a rule with
/// the input `AllFiles` is on: the walked package, without the excluded
/// files and the files that the targets already name.
fn get_unchecked_files(
  run run: PackageRun,
  walked walked: Expansion,
  checked checked: List(String),
) -> List(String) {
  case any(get_valid_rules(run.rules), is_all_files_rule_on) {
    False -> []
    True -> {
      let checked_relative =
        list.map(checked, get_repository_relative_path(run.root, _))
      walked.files
      |> unique
      |> filter(is_in_package(_, run))
      |> filter(is_unlisted(_, run.root, checked_relative))
    }
  }
}

fn is_unlisted(
  path path: String,
  root root: String,
  listed listed: List(String),
) -> Bool {
  !list.contains(listed, get_repository_relative_path(root, path))
}

/// The package files in the order of their paths in the package, so a
/// rule with the input `AllFiles` sees the modules in the same order on
/// every run.
/// The text files that the rules with the check `OnTexts` or
/// `OnModulesAndTexts` read, each one
/// time, and the paths of all files of the package, which those checks
/// get. The run walks the package only when such a rule is on. A file
/// outside the paths of the run reports nothing. A path with no `*` that
/// names no file, and a file that no rule can read, are diagnostics. A
/// pattern that names no file is none: the package has no such file, and
/// the rule read each file that it can read.
fn get_text_files(run: PackageRun, targets: List(String)) -> TextFiles {
  case filter(get_valid_rules(run.rules), is_on) |> filter(is_text_reader) {
    [] -> TextFiles(files: [], diagnostics: [], shown: [], paths: [])
    rules -> find_text_files(run, targets:, rules:)
  }
}

/// A rule of texts, or a rule of modules that also reads texts.
fn is_text_reader(rule: Rule) -> Bool {
  is_text_check(rule) || get_text_paths(rule) != []
}

fn find_text_files(
  run: PackageRun,
  targets targets: List(String),
  rules rules: List(Rule),
) -> TextFiles {
  let walked = walk_package_and_targets(run, targets)
  let named =
    rules
    |> flat_map(get_named_texts(_, walked.paths))
    |> unique
    |> sort(string.compare)
  let #(found, unreadable) =
    named
    |> list.map(load_readable_text(_, run))
    |> partition
  let found = reverse(found)
  TextFiles(
    files: list.map(found, create_text_file(path: _, run: run, targets: targets)),
    diagnostics: flatten([
      list.map(walked.unread, create_unread_diagnostic),
      rules
        |> flat_map(get_exact_text_paths)
        |> unique
        |> filter(is_missing_path(_, walked.paths))
        |> list.map(create_missing_text_diagnostic(_, run)),
      reverse(unreadable),
    ]),
    shown: filter(named, is_shown_text(_, run:, targets:)),
    paths: walked.paths,
  )
}

/// The walk of the package, with the files of each target in a folder
/// that the walk skips, so that a named target means the same for a rule
/// of texts as for a rule of modules.
fn walk_package_and_targets(run: PackageRun, targets: List(String)) -> Walked {
  let package = walk_package(run.root)
  let named =
    targets
    |> filter(is_under(_, run.root))
    |> list.map(get_repository_relative_path(run.root, _))
    |> filter(is_named_path)
    |> list.map(walk_named(run.root, _))
  Walked(
    paths: list.fold(named, package.paths, add_named_paths)
      |> unique
      |> sort(string.compare),
    unread: append(package.unread, flat_map(named, get_unread)),
  )
}

fn is_named_path(path: String) -> Bool {
  path != "" && path != "."
}

fn add_named_paths(paths: List(String), walked: Walked) -> List(String) {
  append(paths, walked.paths)
}

fn get_unread(walked: Walked) -> List(#(String, FileError)) {
  walked.unread
}

fn create_unread_diagnostic(unread: #(String, FileError)) -> Diagnostic {
  files.create_read_diagnostic(unread.0, unread.1)
}

/// The texts that the paths of a rule name. A Gleam module is never a
/// text.
fn get_named_texts(rule: Rule, paths: List(String)) -> List(String) {
  filter(paths, is_named_text(_, get_text_paths(rule)))
}

fn is_named_text(path: String, patterns: List(String)) -> Bool {
  !ends_with(path, ".gleam") && any(patterns, is_match(_, path))
}

/// The paths of a rule with no `*`, which must each name a file.
fn get_exact_text_paths(rule: Rule) -> List(String) {
  filter(get_text_paths(rule), is_exact_path)
}

fn is_exact_path(path: String) -> Bool {
  !string.contains(path, "*")
}

fn is_missing_path(path: String, paths: List(String)) -> Bool {
  !list.contains(paths, path)
}

/// A text that a rule can read: UTF-8, with no zero byte, and at most
/// 1,000,000 bytes. Else the run is incomplete, and the diagnostic says
/// which file it is.
fn load_readable_text(
  path: String,
  run: PackageRun,
) -> Result(String, Diagnostic) {
  let full = join_to_root(run.root, path)
  case read_bits(full) {
    Ok(bits) -> validate_text_bytes(bits, path:)
    Error(cause) -> Error(files.create_read_diagnostic(full, cause))
  }
}

fn validate_text_bytes(
  bits: BitArray,
  path path: String,
) -> Result(String, Diagnostic) {
  let size = byte_size(bits)
  case size > max_text_bytes {
    True ->
      Error(create_unreadable_text_diagnostic(
        path,
        reason: "has "
          <> int.to_string(size)
          <> " bytes, more than "
          <> int.to_string(max_text_bytes),
      ))
    False -> validate_utf8(bits, path:)
  }
}

fn validate_utf8(
  bits: BitArray,
  path path: String,
) -> Result(String, Diagnostic) {
  case bit_array.to_string(bits) {
    Ok(text) -> validate_no_zero_byte(text, path:)
    Error(Nil) ->
      Error(create_unreadable_text_diagnostic(path, reason: "is not UTF-8 text"))
  }
}

fn validate_no_zero_byte(
  text: String,
  path path: String,
) -> Result(String, Diagnostic) {
  case string.contains(text, "\u{0000}") {
    True ->
      Error(create_unreadable_text_diagnostic(path, reason: "has a zero byte"))
    False -> Ok(path)
  }
}

fn create_unreadable_text_diagnostic(
  path: String,
  reason reason: String,
) -> Diagnostic {
  Diagnostic(
    path:,
    place: None,
    message: reason
      <> ", so no rule reads it: take it out of the paths of the rule with set_exclude, or change the paths",
  )
}

fn is_shown_text(
  path: String,
  run run: PackageRun,
  targets targets: List(String),
) -> Bool {
  any(targets, is_under(join_to_root(run.root, path), _))
}

fn create_text_file(
  path path: String,
  run run: PackageRun,
  targets targets: List(String),
) -> PackageFile {
  let read_path = join_to_root(run.root, path)
  let shown = is_shown_text(path, run:, targets:)
  CheckedText(
    read_path:,
    report_path: path,
    skipped_rules: filter(get_valid_rules(run.rules), is_text_skipped(
      rule: _,
      path: path,
      shown: shown,
    )),
  )
}

/// A rule that does not report in a text file: its include or exclude
/// leave it out, or the file is outside the paths of the run. The run gives
/// a check of texts only the files that it names.
fn is_text_skipped(
  rule rule: Rule,
  path path: String,
  shown shown: Bool,
) -> Bool {
  !shown || rule_files.is_skipped(rule, path)
}

/// Each relative path is under the root `.`.
fn is_under(path: String, target: String) -> Bool {
  case target {
    "." -> !starts_with(path, "/")
    _ -> is_within(path, target)
  }
}

fn is_within(path: String, target: String) -> Bool {
  path == target || starts_with(path, target <> "/")
}

fn create_missing_text_diagnostic(path: String, run: PackageRun) -> Diagnostic {
  let names =
    get_valid_rules(run.rules)
    |> filter(is_on)
    |> filter(has_text_path(_, path))
    |> list.map(dream_quality.get_name)
  Diagnostic(
    path: path,
    place: None,
    message: load_missing_text_message(path, run:, names: join(names, ", ")),
  )
}

/// A file in a folder of outputs or dependencies is there, but the tool
/// never reads it, so the message names the folder.
fn load_missing_text_message(
  path: String,
  run run: PackageRun,
  names names: String,
) -> String {
  case load_place(root: run.root, folders: trim_last(split(path, "/"))) {
    Error(#(unread, cause)) ->
      "the tool cannot check "
      <> unread
      <> " to tell whether it reads this file: "
      <> describe_error(cause)
    Ok(Skipped(folder)) ->
      "the tool never reads the folders of outputs and dependencies, such as "
      <> folder
      <> ", and "
      <> names
      <> " reads this file: move the file, or change the paths of the rule"
    Ok(Read(_)) ->
      "no such file, and "
      <> names
      <> " reads it: add the file, or change the paths of the rule"
  }
}

fn trim_last(segments: List(String)) -> List(String) {
  take(segments, list.length(segments) - 1)
}

fn has_text_path(rule: Rule, path: String) -> Bool {
  list.contains(get_text_paths(rule), path)
}

fn get_package_file_order(a: PackageFile, b: PackageFile) -> Order {
  compare(a.report_path, b.report_path)
}

/// A file the targets name, skipping the rules that do not cover it.
fn create_checked_file(path: String, run: PackageRun) -> PackageFile {
  let relative = get_repository_relative_path(run.root, path)
  CheckedFile(
    read_path: path,
    report_path: relative,
    skipped_rules: filter(get_valid_rules(run.rules), rule_files.is_skipped(
      _,
      relative,
    )),
  )
}

fn create_unchecked_file(path: String, root: String) -> PackageFile {
  UncheckedFile(
    read_path: path,
    report_path: get_repository_relative_path(root, path),
  )
}

/// Each file's problems, placed on their lines, or its diagnostic when the
/// file could not be read or parsed.
fn add_outcomes(outcomes: List(FileOutcome), run: LintRun) -> LintRun {
  fold(outcomes, run, add_outcome)
}

fn add_outcome(run: LintRun, outcome: FileOutcome) -> LintRun {
  case outcome.report {
    Ok(report) -> {
      let path = outcome.read_path
      LintRun(
        ..run,
        problems: append(
          run.problems,
          list.map(report.problems, set_problem_path(_, path)),
        ),
        exceptions: append(
          run.exceptions,
          list.map(report.exceptions, set_exception_path(_, path)),
        ),
        fixes: append(run.fixes, list.map(report.fixes, set_fix_path(_, path))),
      )
    }
    Error(error) ->
      LintRun(
        ..run,
        diagnostics: append(run.diagnostics, [
          diagnostics.format_lint_error(error, outcome.read_path),
        ]),
      )
  }
}

/// A problem with the path that the run reports.
fn set_problem_path(problem: Problem, path: String) -> Problem {
  Problem(..problem, path: path)
}

/// A fix with the path that the run reports for its problem. Each edit
/// gets the same folder in front of its path from the root. The problem
/// has the report path of its file, which is the end of the read path:
/// get_repository_relative_path cuts it from there.
fn set_fix_path(fixed: ProblemFix, path: String) -> ProblemFix {
  let folder = drop_end(path, length(fixed.problem.path))
  ProblemFix(
    problem: set_problem_path(fixed.problem, path),
    fix: Fix(
      ..fixed.fix,
      edits: list.map(fixed.fix.edits, add_edit_folder(_, folder)),
    ),
  )
}

fn add_edit_folder(edit: Edit, folder: String) -> Edit {
  Edit(..edit, path: folder <> edit.path)
}

/// An exception with the path that the run reports.
fn set_exception_path(exception: Exception, path: String) -> Exception {
  Exception(..exception, problem: set_problem_path(exception.problem, path))
}

@external(erlang, "dream_quality_main", "get_current_folder")
fn get_current_folder() -> String

@external(erlang, "dream_quality_fix", "get_temporary_folder")
fn get_temporary_folder() -> String
