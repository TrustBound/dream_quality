//// The command in a new BEAM, as a team runs it: `run_command_line` reads the
//// arguments, prints the report and ends the program with its exit code.
//// A function cannot go to the new BEAM, so a test names its standards
//// with a `TestStandards` value, and the new BEAM makes them.

import dream_quality.{
  type Files, type Finding, type MessageKind, type Rule, type Safety,
  type Settings, AllFiles, ByReader, OnModules, create_package, create_rule,
  main, set_exclude, set_guidance, set_include, set_input, set_int, set_link,
  set_message_kinds, set_name, set_part_guidance, set_severity, set_why,
}
import dream_quality/command.{run_command_line, run_standards}
import dream_quality/reporter.{type Reporter, create_reporter}
import dream_quality/result.{AllProblems} as _
import dream_quality/rules/api.{no_hidden_type, no_text_error, shared_error}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case, no_panic,
}
import dream_quality/rules/docs.{guide_contents, readme_section_order}
import dream_quality/rules/git.{
  type ForbiddenPaths, FooterNeeded, NeedsScope, blank_line_after_title,
  breaking_change_footer, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_section, forbidden_files,
  forbidden_files_ignored, pull_request_labels, text_before_sections,
}
import dream_quality/rules/imports.{
  allowed_dependencies, dependency_levels, no_git_dependencies,
  no_path_dependencies,
}
import dream_quality/rules/modules.{
  type FilePart, no_needless_qualification, part_order,
}
import dream_quality/rules/names.{
  banned_first_words, banned_words, no_module_prefix,
}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type ChecklistMoment, type Standards, AtEachCommit, add_exception, add_package,
  add_reporter, add_rule, create_standards, set_agent_document, set_base_branch,
  set_baseline, set_checklist_moment, set_checklist_template, set_document,
  set_exclude as set_run_exclude, set_paths, set_root, set_rule,
  set_shown_problems,
}
import dream_test/vm.{
  type VmConfig, type VmError, type VmOutcome, arguments, directory, environment,
  format_error, new, run, timeout_ms,
}
import fixtures/fix_rules.{
  both_one_to_two, both_overlap, edit_path, first_one_to_two, missing_file,
  no_new, no_note, old_to_new, one_to_one, one_to_two, one_to_two_or_three,
  one_to_unknown, one_to_unused, outside_file, peel_one, price_one_to_two,
  rate_to_factor, text_file, three_fixes, touched_one_to_two, twice_one_unsafe,
  unsafe_one_to_two, unsafe_rate_to_factor,
}
import fixtures/message_rules.{every_kind, title_form}
import fixtures/reporters.{create_line_reporter}
import fixtures/rule_sets.{create_standards_with, get_core_rules}
import fixtures/rules.{
  every_line_rule, every_module_rule, limit_rule, limit_setting, line_rule,
  message_rule, size_setting,
}
import fixtures/standards_sets.{
  get_kitchen_sink_standards, get_warning_standards,
}
import fixtures/team_reporters.{
  exceptions_standards, exit_reporter, format_count, groups_standards,
  line_five_rule, listed_reporter, reasons_reporter,
}
import fixtures/text_fix_rules.{text_one_to_two}
import fixtures/text_rules.{line_one_text_rule, missing_file_rule}
import gleam/list.{fold, map}
import gleam/option.{type Option, None, Some}
import gleam/string.{drop_end, ends_with, join, trim}
import our_standards.{create_dream_quality_standards}
import shop_standards.{
  create_shop_standards, no_error_discard as shop_no_error_discard,
}
import simplifile.{read}
import snippets/all_files_rule.{tested_module}
import snippets/doc/branch_name_rule.{branch_name}
import snippets/doc/explained_rule.{no_nested_case_of_the_team}
import snippets/doc/print_report.{print_report}
import snippets/doc/reader_rule.{comments_are_true}
import snippets/doc/squash_kinds.{squashed_title}
import snippets/doc/team_reporter.{get_counted_standards}
import snippets/init/one_rule as init_one_rule
import snippets/init/package as init_package
import snippets/one_rule
import snippets/rules/baseline_standards.{get_baseline_standards}
import snippets/rules/body_rules.{get_body_standards}
import snippets/rules/documented_standards.{get_documented_standards}
import snippets/rules/git_rules.{get_message_standards}
import snippets/rules/secret_files.{get_secret_standards}
import snippets/rules/shop_commit_guidance.{get_shop_guidance_standards}
import snippets/rules/shop_commit_template.{get_shop_template_standards}
import snippets/rules/shop_commit_title.{get_shop_title_standards}
import snippets/rules/title_rules.{get_title_standards}

/// What the command printed, and its exit code. `output` is stdout without
/// the line break that the command adds after the report, and `errors` is
/// stderr.
/// A watch that prints what still runs after `milliseconds`.
type Watch

pub type Printed {
  Printed(exit_code: Int, output: String, errors: String)
}

/// The standards of a test in the new BEAM.
/// The steps of the guide of commit messages.
pub type ShopCommitStep {
  /// The form of the title.
  TitleStep
  /// The title and the template.
  TemplateStep
  /// The title and the template, with the guidance of the team.
  GuidanceStep
}

pub type TestStandards {
  /// The standards of `create_standards`, with no rule that checks the
  /// code.
  BlankStandards
  /// The core rules of the tests.
  CoreStandards
  /// The standards of the snippet `team_reporter`, with the reporter
  /// `count`.
  CountedStandards
  /// The standards of the snippet `one_rule`.
  OneRuleStandards
  /// The standards of `groups_standards`.
  GroupsStandards
  /// The standards of `exceptions_standards`.
  ExceptionsStandards
  /// The standards of `base`, then these rules and these reporters.
  BuiltStandards(
    base: TestStandards,
    rules: List(TestRule),
    reporters: List(TestReporter),
  )
  /// The standards of `create_standards`, with the rule package
  /// `shop_standards`.
  ShopPackageStandards
  /// The standards of `ShopPackageStandards` at `root`, where the team
  /// changes the severity and the reason of `Lint.NoNestedCase`.
  ChangedPackageStandards(root: String)
  /// The file that `init` writes, test/snippets/init/blank.gleam, with
  /// these rules added by `add_rule`, as the guide adds them, and nothing
  /// else. It has no root, so the run checks the folder that it runs in:
  /// run it with `run_in_vm_at`. With no rule, it is the file as written.
  InitStandards(rules: List(TestRule))
  /// The standards of `ShopPackageStandards` at `root`, where the team
  /// raises the limit of `Functions.FewParameters` to 3, turns off
  /// `Lint.NoErrorDiscard`, and adds `Lint.NoPanic` of its own for `src/**`.
  ConfiguredPackageStandards(root: String)
  /// The standards of `create_lined_standards`.
  LinedStandards(root: String)
  /// The standards of the warning package, with `warn_fails`.
  WarningStandards(warn_fails: Bool)
  /// The standards of the kitchen-sink package.
  KitchenSinkStandards
  /// The standards of the snippet `documented_standards`, which write
  /// `STANDARDS.md` and `AGENTS.md` in the package at `root`.
  DocumentedStandards(root: String)
  /// Standards that write `STANDARDS.md` and `AGENTS.md` in the
  /// package at `root`, with a group of one rule, a setting with an empty
  /// list, and no rule that is off.
  PlainDocumentedStandards(root: String)
  /// Standards that keep the section for agents of the package at `root`
  /// in the file at `path`, with a rule that the tool checks, a rule that
  /// a reader checks, a rule that is off, and the checklist at `moment`.
  AgentStandards(root: String, path: String, moment: ChecklistMoment)
  /// Standards that keep the section for agents of the package at `root`
  /// in `AGENTS.md`, with three rules that a reader checks, whose texts end
  /// with no mark, with `?` and with `!`.
  UnstoppedStandards(root: String)
  /// Standards that keep the section for agents of the package at `root`
  /// in `AGENTS.md`, with three rules of text settings: the banned
  /// `words`, the banned `first_words`, and the `levels`, which are
  /// ordered.
  SettingStandards(
    root: String,
    words: List(String),
    first_words: List(String),
    levels: List(List(String)),
  )
  /// The standards with `Git.CommitSections` for the headings `## Why`
  /// and `## What`, in `STANDARDS.md` and in `AGENTS.md`, with the why
  /// "A reader finds each part.", the guidance of the team when there is
  /// one, and the guidance of each part.
  GuidedStandards(
    root: String,
    guidance: Option(String),
    parts: List(#(String, String)),
  )
  /// The standards of the snippet `baseline_standards`, with the baseline
  /// in `standards_baseline` of the package at `root`.
  BaselineStandards(root: String)
  /// The standards of `BaselineStandards`, whose report of a pull request
  /// shows each problem: `set_shown_problems(AllProblems)`.
  ShowAllStandards(root: String)
  /// The rules `Api.NoTextError` and `Api.NoHiddenType`, with the baseline
  /// in `standards_baseline` of the package at `root`.
  TypedBaselineStandards(root: String)
  /// The standards of `BaselineStandards`, which compare with the branch
  /// `base_branch` in `check`.
  BranchStandards(root: String, base_branch: String)
  /// The standards of `BaselineStandards`, with the rules of messages
  /// `Git.TitleForm`, `Git.BranchPrefix` and `Git.EveryKind`.
  MessageStandards(root: String)
  /// The standards of `BaselineStandards`, with the one rule of messages
  /// `Git.TitleForm`, which reads commits and pull requests.
  TitleStandards(root: String)
  /// The standards of `BaselineStandards`, with the one rule of messages
  /// `Git.BranchPrefix`, which reads only the name of the branch.
  BranchNameStandards(root: String)
  /// Check both dependency sources without any baseline.
  DependencyStandards(root: String)
  /// The standards of `BaselineStandards`, with the item of the checklist
  /// `Docs.CommentsAreTrue` for `src`, in the pull request, and
  /// `STANDARDS.md`.
  ChecklistStandards(root: String)
  /// The standards of the messages of a shop in the docs, with the root at
  /// `root`.
  GitRulesStandards(root: String)
  /// The commit rules of the shop in the guide of commit messages, at one
  /// of its steps.
  ShopCommitStandards(step: ShopCommitStep, root: String)
  /// The title rules of the docs, `get_title_standards`, at `root`.
  TitleRulesStandards(root: String)
  /// The body rules of the docs, `get_body_standards`, at `root`.
  BodyRulesStandards(root: String)
  /// Each commit rule whose value the standard gives, with the values of
  /// 12.1 (the nine types, a scope, the three headings), at `root`.
  StandardCommitStandards(root: String)
  /// The title rule of a team that squashes in the docs, at `root`.
  SquashStandards(root: String)
  /// A title rule for feat and fix with a scope, that reads these kinds of
  /// message, at `root`.
  KindsStandards(root: String, kinds: List(MessageKind))
  /// A package `shop_commits` with the title rule for commits, where the
  /// team makes the rule read these kinds of message, at `root`.
  KindsPackageStandards(root: String, kinds: List(MessageKind))
  /// The standards of `ChecklistStandards`, with the template of the pull
  /// request in `docs/github/pr.md`.
  ChecklistElsewhereStandards(root: String)
  /// The standards of `ChecklistStandards`, with the checklist at each
  /// commit, and the rule of messages `Git.TitleForm`.
  CommitChecklistStandards(root: String)
  /// The two rules of secret files, with these paths, and the root at
  /// `root`.
  SecretStandards(root: String, paths: ForbiddenPaths)
  /// The standards of secret files in the docs, with the root at `root`.
  SecretDocStandards(root: String)
  /// The checklist of each commit, with `Lint.NoNestedCase` and no rule
  /// that is off, so that a clean run says only "No problems.".
  PlainCommitChecklistStandards(root: String)
  /// The standards of this repository.
  OurStandards
  /// These rules, with the root of the command.
  RulesStandards(rules: List(TestRule))
  /// These rules, with the root at `root`.
  RootedStandards(rules: List(TestRule), root: String)
  /// The rules at the root, with a baseline in `standards_baseline`.
  RecordedStandards(rules: List(TestRule), root: String)
  /// The rules at the root, with a baseline and an exception for each
  /// pair of a rule and a file.
  RecordedExceptedStandards(
    rules: List(TestRule),
    root: String,
    exceptions: List(#(TestRule, String)),
  )
  /// The rules at the root, with these paths and this exclude of the run.
  ScopedStandards(
    rules: List(TestRule),
    root: String,
    paths: List(String),
    exclude: List(String),
  )
  /// These rules, with the root at `root`, and an exception of the
  /// standards for each pair of a rule and a path.
  ExceptedStandards(
    rules: List(TestRule),
    root: String,
    exceptions: List(#(TestRule, String)),
  )
}

/// A reporter of the team in the tests, by name.
pub type TestReporter {
  /// The number of problems, under this name.
  CountReporter(name: String)
  /// The exit code of the run, as `exit`.
  ExitReporter
  /// Whether the run lists its exceptions, as `listed`.
  ListedReporter
  /// The reason of each exception, as `reasons`.
  ReasonsReporter
}

/// A setting of the rule `Test.Limit`.
pub type LimitSetting {
  Size
  Limit
}

/// A rule of the tests, by name.
pub type TestRule {
  NoNestedCase(max_depth: Int)
  /// `Api.NoTextError`, which reads the types of the public API.
  NoTextError
  /// `Api.NoTextError` with this include.
  NoTextErrorIn(include: List(String))
  /// `Api.SharedError` with the type `errors.Problem` and no package.
  SharedError
  /// `Naming.NoModulePrefix`, off, with these files.
  NoModulePrefixOff(include: List(String), exclude: List(String))
  TestedModule
  NoErrorDiscard
  /// `Test.Line`, which reports this line.
  LineRule(line: Int)
  /// `Test.Line` as a warning.
  WarnLineRule(line: Int)
  /// `Test.Line` on line 5, as `Test.Every`.
  LineFiveRule
  /// `Test.Message` with this message and this why.
  MessageRule(message: String, why: String)
  /// `Test.Every` with the input `AllFiles`.
  EveryModuleAllFiles
  /// `Test.EveryLine`, which reports every line.
  EveryLineRule
  /// `Test.Limit`, with each of these values set in turn.
  LimitRule(values: List(#(LimitSetting, Int)))
  /// `Lint.NoNestedCase` of the team, with its why and its link.
  TeamNoNestedCase
  /// `Test.Explain`: its description, why and link hold line breaks.
  LineBreakRule
  /// `Functions.FewParameters` under another name.
  NamedFewParameters(max_unlabelled: Int, name: String)
  NoNeedlessQualification
  OrderInFile(order: List(FilePart))
  BothOneToTwo
  BothOverlap
  FirstOneToTwo
  MissingFile
  /// `Test.Missing`: a check of texts with no path, which reports each of
  /// these files that the package does not have.
  MissingFilesRule(wanted: List(String))
  /// `Test.LineOne`: a check of texts that reports line 1 of each file of
  /// these paths.
  LineOneTextRule(paths: List(String))
  /// `Test.Line` on line 1, which does not report in these files.
  ExcludedLineRule(exclude: List(String))
  /// `Docs.GuideContents` on these guides.
  GuideContentsRule(paths: List(String))
  /// `Docs.ReadmeSectionOrder` with these sections.
  SectionOrderRule(sections: List(String))
  NoNew
  NoNote
  OldToNew
  OneToOne
  OneToTwo
  OneToUnknown
  OneToUnused
  OutsideFile
  /// `Fix.EditPath`, whose fix edits this path.
  EditPathRule(path: String)
  PriceOneToTwo
  RateToFactor
  TextFile
  TouchedOneToTwo(package: String)
  /// `Fix.TwiceOneUnsafe`.
  TwiceOneUnsafe
  /// `Fix.PeelOne`.
  PeelOne
  /// `Fix.ThreeFixes`.
  ThreeFixes
  UnsafeOneToTwo
  UnsafeRateToFactor
  /// `Fix.TextOneToTwo` on these texts, with fixes of this safety.
  TextOneToTwo(paths: List(String), safety: Safety)
  OneToTwoOrThree
  /// `Git.PullRequestLabel`.
  PullRequestLabels
}

/// A file of the guides that a user runs as it is, with its own `main`.
pub type SnippetMain {
  /// test/snippets/init/one_rule.gleam: the file that init writes, with
  /// one rule as a warning.
  OneRuleMain
  /// test/snippets/init/package.gleam: the file that init writes for the
  /// rule package `shop_standards`.
  PackageMain
}

/// The branch of this checkout, for `--branch`: the head branch of a pull
/// request or the pushed branch on GitHub Actions, where Git has a detached
/// commit, or the branch that Git has checked out.
@external(erlang, "branch_name_ffi", "load_branch_name")
pub fn load_branch_name() -> String

/// The base of a check of this repository: the branch of the remote that
/// `scripts/base-branch` names, as `make check` and CI read it.
pub fn load_standards_base() -> String {
  let assert Ok(text) = read("scripts/base-branch")
  "origin/" <> trim(text)
}

/// Runs the command in a new BEAM over `arguments`, with `standards`, and
/// gives what it printed. When the new BEAM gives no outcome, the exit code
/// is -1 and the output says why.
pub fn run_in_vm(
  arguments command_arguments: List(String),
  standards standards: TestStandards,
) -> Printed {
  new()
  |> arguments(command_arguments)
  |> timeout_ms(180_000)
  |> run_watched(standards:, arguments: command_arguments)
  |> create_printed
}

/// Runs the command in a new BEAM, as `run_in_vm` does, with these
/// variables in its environment.
pub fn run_in_vm_with(
  arguments command_arguments: List(String),
  standards standards: TestStandards,
  environment variables: List(#(String, String)),
) -> Printed {
  new()
  |> arguments(command_arguments)
  |> environment(variables)
  |> timeout_ms(180_000)
  |> run_watched(standards:, arguments: command_arguments)
  |> create_printed
}

/// Runs the command in a new BEAM in `folder`, as `run_in_vm` does. With
/// the root `.` in the standards, the run checks that folder.
pub fn run_in_vm_at(
  folder folder: String,
  arguments command_arguments: List(String),
  standards standards: TestStandards,
) -> Printed {
  new()
  |> arguments(command_arguments)
  |> directory(folder)
  |> timeout_ms(180_000)
  |> run_watched(standards:, arguments: command_arguments)
  |> create_printed
}

/// Runs the command in a new BEAM in `folder`, as `run_in_vm_at` does,
/// with these variables in its environment.
pub fn run_in_vm_at_with(
  folder folder: String,
  arguments command_arguments: List(String),
  standards standards: TestStandards,
  environment variables: List(#(String, String)),
) -> Printed {
  new()
  |> arguments(command_arguments)
  |> directory(folder)
  |> environment(variables)
  |> timeout_ms(180_000)
  |> run_watched(standards:, arguments: command_arguments)
  |> create_printed
}

/// Runs `gleam run -m dream_quality` in a new BEAM over these arguments,
/// and gives what it printed.
pub fn run_main_in_vm(arguments main_arguments: List(String)) -> Printed {
  new()
  |> arguments(main_arguments)
  |> run(main: run_dream_quality, input: Nil)
  |> create_printed
}

/// Runs the `main` of a file of the guides in a new BEAM in `folder`, as
/// `gleam run -m our_standards` runs it there, and gives what it printed.
pub fn run_snippet_in_vm(
  snippet: SnippetMain,
  folder folder: String,
) -> Printed {
  new()
  |> directory(folder)
  |> timeout_ms(180_000)
  |> run(main: run_snippet_main, input: snippet)
  |> create_printed
}

/// The main of the new BEAM for `run_snippet_in_vm`.
pub fn run_snippet_main(snippet: SnippetMain) -> Nil {
  case snippet {
    OneRuleMain -> init_one_rule.main()
    PackageMain -> init_package.main()
  }
}

/// Runs `gleam run -m dream_quality -- init` in a new BEAM in `folder`,
/// with these arguments after the word `init`, and gives what it printed.
pub fn run_init_in_vm(
  arguments init_arguments: List(String),
  folder folder: String,
) -> Printed {
  new()
  |> arguments(["init", ..init_arguments])
  |> directory(folder)
  |> run(main: run_dream_quality, input: Nil)
  |> create_printed
}

/// The main of the new BEAM for `gleam run -m dream_quality`.
pub fn run_dream_quality(_input: Nil) -> Nil {
  main()
}

/// Runs `run_standards` in a new BEAM with `standards`, and gives what it
/// printed. The exit code is 0 when the new BEAM ends after it.
pub fn run_standards_in_vm(standards: TestStandards) -> Printed {
  new()
  |> run(main: run_test_standards, input: standards)
  |> create_printed
}

/// The main of the new BEAM: `run_standards` with the standards of the test.
pub fn run_test_standards(standards: TestStandards) -> Nil {
  let _result = run_standards(create_test_standards(standards))
  Nil
}

/// The rule `Lint.NoNestedCase` at depth 1 over the package at `root`, and
/// the reporter `lines`.
pub fn create_lined_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_reporter(create_line_reporter())
  |> set_root(root)
}

/// Runs the snippet `print_report` in a new BEAM with `standards`, and
/// gives what it printed. The exit code is 0 when the new BEAM ends after
/// it.
pub fn run_print_report_in_vm(standards: TestStandards) -> Printed {
  new()
  |> run(main: run_test_print_report, input: standards)
  |> create_printed
}

/// The main of the new BEAM: the snippet `print_report` with the standards
/// of the test.
pub fn run_test_print_report(standards: TestStandards) -> Nil {
  let _exit_code = print_report(create_test_standards(standards))
  Nil
}

/// The standards of the test, made in this BEAM.
pub fn create_standards_of(standards: TestStandards) -> Standards {
  create_test_standards(standards)
}

/// The main of the new BEAM: the command with the standards of the test.
pub fn run_test_command(standards: TestStandards) -> Nil {
  run_command_line(create_test_standards(standards))
}

fn create_printed(ran: Result(VmOutcome, VmError)) -> Printed {
  case ran {
    Ok(outcome) ->
      Printed(
        exit_code: outcome.exit_code,
        output: drop_line_end(outcome.stdout),
        errors: outcome.stderr,
      )
    Error(error) ->
      Printed(exit_code: -1, output: format_error(error), errors: "")
  }
}

fn create_test_standards(standards: TestStandards) -> Standards {
  case standards {
    BlankStandards -> create_standards()
    CoreStandards -> create_standards_with(get_core_rules())
    CountedStandards -> get_counted_standards()
    OneRuleStandards -> one_rule.create_shop_standards()
    GroupsStandards -> groups_standards()
    ExceptionsStandards -> exceptions_standards()
    BuiltStandards(base:, rules:, reporters:) ->
      map(rules, create_test_rule)
      |> fold(create_test_standards(base), add_rule)
      |> fold(map(reporters, create_test_reporter), _, add_reporter)
    ShopPackageStandards ->
      create_standards() |> add_package(create_shop_standards())
    ChangedPackageStandards(root:) ->
      create_standards()
      |> add_package(create_shop_standards())
      |> set_rule(
        no_nested_case(max_depth: 1)
        |> set_severity(Warn)
        |> set_why("Our reason."),
      )
      |> set_root(root)
    ConfiguredPackageStandards(root:) ->
      create_standards()
      |> add_package(create_shop_standards())
      |> set_rule(
        few_parameters(max_unlabelled: 3)
        |> set_exclude(["test/**"])
        |> set_why("A label says which value goes where.")
        |> set_link("https://example.com/shop-standards#labels"),
      )
      |> set_rule(shop_no_error_discard() |> set_severity(Off))
      |> add_rule(no_panic() |> set_include(["src/**"]))
      |> set_root(root)
    LinedStandards(root:) -> create_lined_standards(root)
    WarningStandards(warn_fails:) -> get_warning_standards(warn_fails)
    KitchenSinkStandards -> get_kitchen_sink_standards()
    DocumentedStandards(root:) -> get_documented_standards(root)
    BaselineStandards(root:) -> get_baseline_standards(root)
    ShowAllStandards(root:) ->
      get_baseline_standards(root) |> set_shown_problems(AllProblems)
    TypedBaselineStandards(root:) ->
      create_standards()
      |> add_rule(no_text_error())
      |> add_rule(no_hidden_type())
      |> add_rule(no_nested_case(max_depth: 1))
      |> standards.set_baseline("standards_baseline")
      |> standards.set_root(root)
    BranchStandards(root:, base_branch:) ->
      get_baseline_standards(root) |> set_base_branch(base_branch)
    MessageStandards(root:) ->
      get_baseline_standards(root)
      |> add_rule(title_form())
      |> add_rule(branch_name())
      |> add_rule(every_kind())
    TitleStandards(root:) ->
      get_baseline_standards(root) |> add_rule(title_form())
    DependencyStandards(root:) ->
      create_standards()
      |> add_rule(no_git_dependencies())
      |> add_rule(no_path_dependencies())
      |> set_root(root)
    BranchNameStandards(root:) ->
      get_baseline_standards(root) |> add_rule(branch_name())
    ChecklistStandards(root:) -> get_checklist_standards(root)
    GitRulesStandards(root:) -> get_message_standards() |> set_root(root)
    TitleRulesStandards(root:) -> get_title_standards() |> set_root(root)
    BodyRulesStandards(root:) -> get_body_standards() |> set_root(root)
    StandardCommitStandards(root:) -> get_standard_commit_standards(root)
    SquashStandards(root:) ->
      create_standards() |> add_rule(squashed_title()) |> set_root(root)
    KindsStandards(root:, kinds:) ->
      create_standards()
      |> add_rule(feature_title() |> set_message_kinds(kinds))
      |> set_root(root)
    KindsPackageStandards(root:, kinds:) ->
      create_standards()
      |> add_package(
        create_package(name: "shop_commits", rules: [
          feature_title(),
        ]),
      )
      |> set_rule(feature_title() |> set_message_kinds(kinds))
      |> set_root(root)
    ShopCommitStandards(step: TitleStep, root:) ->
      get_shop_title_standards() |> set_root(root)
    ShopCommitStandards(step: TemplateStep, root:) ->
      get_shop_template_standards() |> set_root(root)
    ShopCommitStandards(step: GuidanceStep, root:) ->
      get_shop_guidance_standards() |> set_root(root)
    ChecklistElsewhereStandards(root:) ->
      get_checklist_standards(root)
      |> set_checklist_template("docs/github/pr.md")
    PlainCommitChecklistStandards(root:) ->
      create_standards()
      |> add_rule(no_nested_case(max_depth: 1))
      |> add_rule(comments_are_true())
      |> add_rule(title_form())
      |> set_checklist_moment(AtEachCommit)
      |> set_root(root)
    CommitChecklistStandards(root:) ->
      get_baseline_standards(root)
      |> add_rule(comments_are_true())
      |> add_rule(title_form())
      |> set_checklist_moment(AtEachCommit)
    SecretStandards(root:, paths:) ->
      create_standards()
      |> add_rule(forbidden_files(paths))
      |> add_rule(forbidden_files_ignored(paths))
      |> set_root(root)
    SecretDocStandards(root:) -> get_secret_standards() |> set_root(root)
    InitStandards(rules:) ->
      fold(rules, create_standards(), add_test_rule)
      |> set_document("STANDARDS.md")
      |> set_baseline("standards_baseline")
      |> set_agent_document("AGENTS.md")
    PlainDocumentedStandards(root:) ->
      create_standards()
      |> add_rule(allowed_dependencies([]))
      |> add_rule(no_error_discard() |> set_name("Errors.Discard"))
      |> set_document("STANDARDS.md")
      |> set_agent_document("AGENTS.md")
      |> set_root(root)
    AgentStandards(root:, path:, moment:) ->
      create_standards()
      |> add_rule(no_nested_case(max_depth: 1))
      |> add_rule(comments_are_true())
      |> add_rule(no_panic() |> set_severity(Off))
      |> set_checklist_moment(moment)
      |> set_agent_document(path)
      |> set_root(root)
    UnstoppedStandards(root:) ->
      create_standards()
      |> add_rule(
        create_reader_rule("Docs.NamesAreTrue", "Names say what values hold")
        |> set_include(["src/**"]),
      )
      |> add_rule(create_reader_rule("Docs.AskWhy", "Does each name say why?"))
      |> add_rule(create_reader_rule("Docs.Loud", "Each name is short!"))
      |> set_agent_document("AGENTS.md")
      |> set_root(root)
    SettingStandards(root:, words:, first_words:, levels:) ->
      create_standards()
      |> add_rule(banned_words(words:))
      |> add_rule(banned_first_words(words: first_words))
      |> add_rule(dependency_levels(from_lowest: levels))
      |> set_agent_document("AGENTS.md")
      |> set_root(root)
    GuidedStandards(root:, guidance:, parts:) ->
      create_standards()
      |> add_rule(create_guided_rule(guidance, parts:))
      |> set_document("STANDARDS.md")
      |> set_agent_document("AGENTS.md")
      |> set_root(root)
    OurStandards -> create_dream_quality_standards()
    RulesStandards(rules:) ->
      create_standards_with(map(rules, create_test_rule))
    RootedStandards(rules:, root:) ->
      create_standards_with(map(rules, create_test_rule))
      |> set_root(root)
    ScopedStandards(rules:, root:, paths:, exclude:) ->
      create_standards_with(map(rules, create_test_rule))
      |> set_root(root)
      |> set_paths(paths)
      |> set_run_exclude(exclude)
    RecordedStandards(rules:, root:) ->
      create_standards_with(map(rules, create_test_rule))
      |> set_root(root)
      |> set_baseline("standards_baseline")
    ExceptedStandards(rules:, root:, exceptions:) ->
      create_standards_with(map(rules, create_test_rule))
      |> set_root(root)
      |> fold(exceptions, _, add_test_exception)
    RecordedExceptedStandards(rules:, root:, exceptions:) ->
      create_standards_with(map(rules, create_test_rule))
      |> set_root(root)
      |> set_baseline("standards_baseline")
      |> fold(exceptions, _, add_test_exception)
  }
}

fn add_test_rule(standards: Standards, rule: TestRule) -> Standards {
  add_rule(standards, create_test_rule(rule))
}

fn create_test_rule(rule: TestRule) -> Rule {
  case rule {
    NoNestedCase(max_depth:) -> no_nested_case(max_depth:)
    NoTextError -> no_text_error()
    SharedError -> shared_error(module: "errors", name: "Problem", packages: [])
    NoTextErrorIn(include:) -> no_text_error() |> set_include(include)
    NoModulePrefixOff(include:, exclude:) ->
      no_module_prefix()
      |> set_severity(Off)
      |> set_include(include)
      |> set_exclude(exclude)
    TestedModule -> tested_module()
    NoErrorDiscard -> no_error_discard()
    LineRule(line:) -> line_rule(line)
    ExcludedLineRule(exclude:) -> line_rule(1) |> set_exclude(exclude)
    GuideContentsRule(paths:) -> guide_contents(paths)
    SectionOrderRule(sections:) -> readme_section_order(sections)
    WarnLineRule(line:) -> line_rule(line) |> set_severity(Warn)
    LineFiveRule -> line_five_rule()
    MessageRule(message:, why:) -> message_rule(message) |> set_why(why)
    EveryModuleAllFiles -> every_module_rule() |> set_input(AllFiles)
    EveryLineRule -> every_line_rule()
    LimitRule(values:) -> fold(values, limit_rule(), set_limit_value)
    TeamNoNestedCase -> no_nested_case_of_the_team()
    LineBreakRule ->
      create_rule(
        name: "Test.Explain",
        description: "Checks\nthings.",
        check: OnModules(check_nothing),
      )
      |> set_why("One\r\ntwo.")
      |> set_link("https://example.com/a\nb")
    NamedFewParameters(max_unlabelled:, name:) ->
      few_parameters(max_unlabelled:) |> set_name(name)
    NoNeedlessQualification -> no_needless_qualification()
    PullRequestLabels -> pull_request_labels()
    OrderInFile(order:) -> part_order(order:)
    BothOneToTwo -> both_one_to_two()
    BothOverlap -> both_overlap()
    FirstOneToTwo -> first_one_to_two()
    MissingFile -> missing_file()
    MissingFilesRule(wanted:) -> missing_file_rule(wanted)
    LineOneTextRule(paths:) -> line_one_text_rule(paths)
    UnsafeRateToFactor -> unsafe_rate_to_factor()
    TextOneToTwo(paths:, safety:) -> text_one_to_two(paths, safety)
    OneToTwoOrThree -> one_to_two_or_three()
    NoNew -> no_new()
    NoNote -> no_note()
    OldToNew -> old_to_new()
    OneToOne -> one_to_one()
    OneToTwo -> one_to_two()
    OneToUnknown -> one_to_unknown()
    OneToUnused -> one_to_unused()
    OutsideFile -> outside_file()
    EditPathRule(path:) -> edit_path(path)
    PriceOneToTwo -> price_one_to_two()
    RateToFactor -> rate_to_factor()
    TextFile -> text_file()
    TouchedOneToTwo(package:) -> touched_one_to_two(package:)
    TwiceOneUnsafe -> twice_one_unsafe()
    PeelOne -> peel_one()
    ThreeFixes -> three_fixes()
    UnsafeOneToTwo -> unsafe_one_to_two()
  }
}

fn check_nothing(_files: Files, _settings: Settings) -> List(Finding) {
  []
}

fn create_test_reporter(reporter: TestReporter) -> Reporter {
  case reporter {
    CountReporter(name:) -> create_reporter(name:, format: format_count)
    ExitReporter -> exit_reporter()
    ListedReporter -> listed_reporter()
    ReasonsReporter -> reasons_reporter()
  }
}

fn set_limit_value(rule: Rule, value: #(LimitSetting, Int)) -> Rule {
  case value {
    #(Size, size) -> set_int(rule, size_setting(), size)
    #(Limit, limit) -> set_int(rule, limit_setting(), limit)
  }
}

/// The command prints a line break after a report that is not empty.
fn drop_line_end(stdout: String) -> String {
  case ends_with(stdout, "\n") {
    True -> drop_end(stdout, 1)
    False -> stdout
  }
}

fn add_test_exception(
  standards: Standards,
  exception: #(TestRule, String),
) -> Standards {
  add_exception(
    standards,
    create_test_rule(exception.0),
    file: exception.1,
    reason: "a tool writes it",
  )
}

fn get_checklist_standards(root: String) -> Standards {
  get_baseline_standards(root)
  |> add_rule(comments_are_true())
  |> set_document("STANDARDS.md")
}

/// A rule that a reader checks, with one step.
fn create_reader_rule(name: String, description: String) -> Rule {
  create_rule(
    name:,
    description:,
    check: ByReader(
      steps: ["Read each name that you changed."],
      good: "Each name passes.",
      fix: "Rename it.",
    ),
  )
}

fn create_guided_rule(
  guidance: Option(String),
  parts parts: List(#(String, String)),
) -> Rule {
  let rule =
    commit_sections(create_template(headings: ["## Why", "## What"]))
    |> set_why("A reader finds each part.")
  let guided = case guidance {
    Some(text) -> set_guidance(rule, text)
    None -> rule
  }
  fold(parts, guided, add_part_guidance)
}

fn add_part_guidance(rule: Rule, part: #(String, String)) -> Rule {
  set_part_guidance(rule, part: part.0, text: part.1)
}

/// The commit rules whose values standard 12.1 gives.
fn get_standard_commit_standards(root: String) -> Standards {
  let template =
    create_template(headings: [
      "## Why This Change Was Made",
      "## What Was Changed",
      "## Note to Future Engineer",
    ])
  create_standards()
  |> add_rule(
    commit_title(create_title_form(
      types: [
        "feat", "fix", "docs", "refactor", "test", "perf", "build", "ci",
        "chore",
      ],
      scope: NeedsScope,
    )),
  )
  |> add_rule(commit_sections(template))
  |> add_rule(commit_section_order(template))
  |> add_rule(empty_commit_section(template))
  |> add_rule(text_before_sections(template))
  |> add_rule(blank_line_after_title())
  |> add_rule(breaking_change_footer(footer: FooterNeeded))
  |> set_root(root)
}

/// A title rule for feat and fix, with a scope.
fn feature_title() -> Rule {
  commit_title(create_title_form(types: ["feat", "fix"], scope: NeedsScope))
}

/// Runs the command with `standards` in the new BEAM of `config`. When it
/// still runs after 45 seconds, past the slowest test, a watch prints the
/// processes of this test run and the copy folders of `fix`, so a stall
/// names what it waits on. The watch changes no outcome.
fn run_watched(
  config: VmConfig,
  standards standards: TestStandards,
  arguments command_arguments: List(String),
) -> Result(VmOutcome, VmError) {
  let watch =
    start_watch(45_000, "the command " <> join(command_arguments, " "))
  let outcome = run(config, main: run_test_command, input: standards)
  stop_watch(watch)
  outcome
}

@external(erlang, "stall_watch_ffi", "start_watch")
fn start_watch(milliseconds: Int, label: String) -> Watch

@external(erlang, "stall_watch_ffi", "stop_watch")
fn stop_watch(watch: Watch) -> Nil
