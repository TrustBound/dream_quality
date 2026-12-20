# Dream Quality 0.1.0 Release Notes

**Release Date:** Unreleased

This is the first release of Dream Quality. It checks Gleam code against the coding standards of a team. It holds no rule set of its own: no rule that checks the code is on until a team adds it. Only the four rules that check the `nolint` comments are on from the start. A team writes its own rules, turns on some of the optional rules that come with the tool, or does both. It reports the problems in groups by rule, with the severity of each group, and each problem with its file, line, column and rule.

## Key Highlights

- **Optional rules, all off until you add them**: nested `case` (`Lint.NoNestedCase`), dropped error reasons (`Lint.NoErrorDiscard`), module names in function names (`Naming.NoModulePrefix`), parameters without labels (`Functions.FewParameters`), and the levels and development dependencies of packages (`Imports.DependencyLevels`, `Imports.ForbiddenDevelopmentDependencies`). Also rules for crashes and debug output (`panic`, `todo`, `echo`, `let assert`, `assert`), anonymous logic, kept captures, hidden unused parameters, paths, lines, banned calls, copied functions, `Bool` fields, paired and fixed options, fixed texts, the place of a client, names, doc comments, the order of a file, modules and folders, imports, and tests. [The list of all rules](https://github.com/TrustBound/dream_quality/blob/0.1.0/docs/rules.md) shows each one
- **Only certain reports**: a rule claims less when correct code could get a report
- **Rules as Gleam values**: a rule of your own runs with the same engine as the optional rules
- **A test kit for rules**: `dream_quality/sample` runs one rule on sample code in memory, the same way as the command, and a test states the exact problems by the code where each one starts. A rule that did not run fails the test. The guide "Testing rules" shows it with real output.
- **Examples that are checked**: a rule carries a bad and a good source, and each run first checks that the rule gets both right
- **No empty run**: a run with no rule that checks the code stops with exit code 2. So does a run with no Gleam file to check, or with a rule that covers no file
- **Each file, or all files together**: the input of a rule says whether its check gets one file at a time or every file of the package
- **Your standards in `dev/`**: `run_command_line(standards)` gives your own module the whole command
- **Settings in Gleam**: the settings of a rule are the labelled arguments of its function, such as `no_nested_case(max_depth: 2)`, so a typo does not compile
- **Exceptions with a reason**: `// nolint:Rule -- reason`. Four rules check them: `Exceptions.Unused`, `Exceptions.UnknownRule`, `Exceptions.NoReason` and `Exceptions.Repeated`. They are rules like all others: on in each new standards, and a team can change or turn off each one.
- **Exceptions that are counted**: each run counts the problems that a `nolint` comment covers. `--exceptions` lists them with their reasons
- **Reporters**: problems in groups by rule with the why one time, a short form for a coding agent, and reporters of your team as Gleam functions
- **SARIF for other tools**: `--reporter=sarif` prints one SARIF 2.1.0 log. SARIF is the OASIS standard. The tests check each log against its schema
- **One rule at a time**: `--only=RULE` runs one rule with the rules of the exceptions and names the rules that did not run, `--quiet` leaves out the why, and `--times` shows the time of each rule
- **The base of each pull request**: `--base=BRANCH` compares a full run, `check` or `changed` with the branch that a pull request goes into, such as `release/1.0.0`, in place of the one base branch of the standards
- **Exit codes for CI**: 0 when each rule of the run ran and found nothing new, 1 for a problem, and 2 when something did not run
- **`explain RULE`**: what a rule checks, and its settings in your run
- **`fix`, with proof**: the tool makes the fixes in a copy of the package, and writes them only when the copy compiles with no new warning, with the same compiled code and the same public interface, and passes its tests. It proves on the Erlang build, so it holds a file with code for JavaScript only. `Modules.PartOrder` and `Imports.NoNeedlessQualification` give fixes, and so can each rule of your team, with `add_fix`
- **Rule packages**: one package gives the same rules to each package of a team. The team can change each rule or turn it off, and each run shows what it changed
- **`init`**: `gleam run -m dream_quality -- init` writes the first standards of a package, blank or from a rule package. It never changes a file
- **Rules for other files**: a rule with `OnTexts` reads files such as `gleam.toml`. Two optional rules check the levels and the development dependencies of the packages of a team
- **The baseline**: `standards.set_baseline` keeps the problems that a team accepts, so a package with old problems can start today. A run fails only for a problem that is not recorded. `baseline record` and `baseline rename` change it. See the guide "The baseline"
- **`check` and `changed` for CI**: `check` writes nothing, and fails only for what the branch added. A problem from before the branch is told, and does not fail. `changed` checks only the files that differ from the commit where the branch began
- **`--all` and `--config`**: `--all` also lists each problem that the baseline records. `--config` shows the final settings of each rule that ran, what a rule package changed, and the rules that are off
- **Git hooks**: `hook install` writes hooks that check each commit with the staged files, and the commit message. Each package of a repository keeps its own hooks. A hook that cannot finish its run, or cannot build its copy, says why and lets the commit go on. A program that the tool starts gets no variable of Git that points at a repository, and the tool asks Git for that list one time for each run. See the guide "The Git hooks"
- **Rules of messages**: `OnMessages` checks commit messages, the name of the branch and the pull request. `message FILE` checks one commit message. See the guide "Commit messages"
- **Rules that read types**: `OnTypes` gets the types of the public API from the compiler. The rules of `dream_quality/rules/api` and `dream_quality/rules/errors` use it
- **Rules for hidden code**: `Tests.NoHiddenCode` reports a test that uses an item with `@internal`, or calls an Erlang module that Gleam hides. `Api.NoInternalAttribute` keeps `@internal` for an item that must stay in the module of an opaque type. Both read the line `internal_modules` of `gleam.toml`, and the check `OnModulesAndTexts` gives a rule the modules and such texts in one call
- **Checks of the repository**: `OnRepository` gets the files that Git tracks. `Git.ForbiddenFiles` and `Git.ForbiddenFilesIgnored` find a secret file in Git, also one that the branch added and deleted, and a pattern of secret files that Git does not ignore
- **A checklist for what no tool checks**: `ByReader` makes a rule that a person or an agent checks, in the pull request or at each commit
- **`STANDARDS.md` and `AGENTS.md`**: each full run writes the rules of the package into these files. `init` writes both, and turns the baseline on
- **A saved result for CI**: `--save-result=FILE` writes the SARIF log, and `report FILE` shows it again with any reporter, with no rule run. The reporter `github` gives the check run of a pull request, with an annotation on each line. See the guide "CI and pull requests"
- **The numbers of each rule**: `--numbers` gives the problems and the percentage of clean files of each rule, and `check` compares them with the commit where the branch began. `numbers FOLDER` keeps them for each merge

## What's New

### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_quality.{
  type Problem, type QualityError, type RuleProblem, type ValidRules,
  run_rules_on_file, validate_rules,
}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// The two rules of the run, checked one time before any file is read.
pub fn get_rules() -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([no_nested_case(max_depth: 1), no_error_discard()])
}

/// Runs the rules over one file and returns the rule of each problem, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
  rules: ValidRules,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.problems, get_rule)
}

fn get_rule(problem: Problem) -> String {
  problem.rule
}
```

`run_rules_on_file` reads the file, parses it, runs the rules that you give it, and applies the `nolint` comments. `run_rules_on_file_at` reads one path and reports another. Both take the rules as `ValidRules`, which only `validate_rules` makes, as every function that runs rules does.

### The library

Each public module, with its types (and their constructors), functions and constants:

- `dream_quality`: types `AddedFile`, `BodyLine`, `Check` (`OnModules`, `OnTypes`, `OnTexts`, `OnModulesAndTexts`, `OnMessages`, `OnRepository`, `ByReader`), `Comments`, `Edit`, `Example`, `Exception`, `File`, `FileOutcome`, `Files`, `Finding`, `Fix`, `Input` (`EachFile`, `AllFiles`), `IntSetting`, `LineBelowTitle` (`EmptyLineBelowTitle`, `TextBelowTitle`, `NothingBelowTitle`), `LintReport`, `Message`, `MessageFinding`, `MessageKind` (`Commit`, `MergeCommit`, `FixupCommit`, `BranchName`, `PullRequest`), `ModuleKind` (`Source`, `Test`, `Dev`), `PackageFile` (`CheckedFile`, `UncheckedFile`, `CheckedText`, `ListedFile`), `PackageOutcome`, `PatternFault` (`UnclosedBrace`, `UnopenedBrace`, `EmptyBraces`, `UnknownName`, `NestedBraces`), `Problem`, `ProblemFix`, `QualityError` (`FileUnreadable`, `SourceUnparseable`, `PlaceOutsideFile`), `ReportedPlace` (`ReportedBytes`, `ReportedLine`), `RepositoryFiles`, `Rule`, `RulePackage`, `RuleProblem` (`DuplicateRule`, `InvalidRuleName`, `SettingValueUnknown`, `SettingBelowMinimum`, `SettingDefaultBelowMinimum`, `InvalidPattern`, `UnknownPart`, `PartGuidanceTwice`, `NoMessageKinds`, `PartGuidanceWithoutParts`, `InputNotAllowed`, `InvalidLink`, `NoRuleToSet`, `InvalidTextPath`, `ExampleUnparseable`, `BadExampleNotReported`, `GoodExampleReported`, `ExceptionForUnknownRule`, `ExceptionNotAllowed`, `ExceptionWithoutReason`, `InvalidExceptionPath`, `RepeatedException`), `RuleRun`, `Safety` (`Safe`, `Unsafe`, `Suggestion`), `SettingChange` (`ValueChange`, `OtherChange`), `SettingValue` (`IntValue`, `TextsValue`), `Settings`, `SourceFile`, `SourceMessage`, `TextFile`, `Texts`, `TextsSetting`, `ValidRules`; functions `add_fix`, `byte_to_position`, `create_checked_comments`, `create_choice_setting`, `create_example`, `create_file_finding`, `create_finding`, `create_int_setting`, `create_kept_comments`, `create_line_finding`, `create_message`, `create_message_finding`, `create_package`, `create_pattern_setting`, `create_removed_comments`, `create_repository_files`, `create_rule`, `create_text_finding`, `create_text_span_finding`, `create_texts_setting`, `format_input`, `format_message_kind`, `format_reported_place`, `format_setting_value`, `get_added_files`, `get_body_lines`, `get_comment_lines`, `get_description`, `get_examples`, `get_exclude`, `get_files`, `get_guidance`, `get_ignore_paths`, `get_ignored_paths`, `get_include`, `get_input`, `get_int`, `get_kind`, `get_link`, `get_message_kinds`, `get_module_name`, `get_name`, `get_package_name`, `get_package_rules`, `get_part`, `get_part_guidances`, `get_parts`, `get_path`, `get_paths`, `get_reader_fix`, `get_reader_good`, `get_reader_steps`, `get_setting_changes`, `get_setting_description`, `get_setting_name`, `get_setting_values`, `get_severity`, `get_source`, `get_suggestion`, `get_syntax`, `get_text`, `get_text_files`, `get_text_path`, `get_text_paths`, `get_texts`, `get_tracked_files`, `get_valid_rules`, `get_why`, `is_exceptions_allowed`, `is_ordered_setting`, `is_reader_check`, `is_removed_by_git`, `is_repository_check`, `is_text_check`, `is_types_check`, `main`, `quality_error_to_dream_error`, `run_rules_on_file`, `run_rules_on_file_at`, `run_rules_on_messages`, `run_rules_on_package`, `run_rules_on_repository`, `run_rules_on_sources`, `set_allowed_inputs`, `set_examples`, `set_exceptions_allowed`, `set_exclude`, `set_guidance`, `set_include`, `set_input`, `set_int`, `set_link`, `set_message_kinds`, `set_name`, `set_ordered`, `set_part`, `set_part_guidance`, `set_parts`, `set_rules_off`, `set_severity`, `set_suggestion`, `set_texts`, `set_why`, `validate_rules`; constants `no_comments`
- `dream_quality/command`: functions `run_command_line`, `run_standards`
- `dream_quality/markdown`: types `Block` (`Heading`, `Fence`, `Comment`, `Paragraph`, `Definition`, `OtherBlock`), `Link` (`TextLink`, `ImageLink`, `HtmlLink`); functions `get_block_links`, `get_plain_text`, `parse_links`, `parse_markdown`
- `dream_quality/reporter`: types `Reporter`; functions `create_agent_reporter`, `create_github_reporter`, `create_reporter`, `create_sarif_reporter`, `create_terminal_reporter`, `format_result`, `get_name`
- `dream_quality/result`: types `Diagnostic`, `DocumentState` (`DocumentWritten`, `DocumentCreated`, `DocumentUpToDate`, `DocumentKept`, `DocumentOutOfDate`, `DocumentConflicted`, `DocumentNotCompared`, `DocumentTypesNotCompared`, `DocumentUnread`), `FileCount` (`FileCount`, `UnknownFiles`), `GonePlace` (`GoneFile`, `GoneItem`), `Place`, `RuleChange`, `RuleFacts`, `RuleInput` (`EachModule`, `AllModules`, `TextFiles`, `Messages`, `Reader`, `Repository`), `RuleNumbers`, `RuleResult`, `RunResult`, `ShownProblems` (`NewProblems`, `AllProblems`), `StaleLines`, `StartNumbers` (`NumbersAtStart`, `NoStartNumbers`); functions `create_rule_facts`, `create_run_result`, `get_diagnostics`, `get_document_states`, `get_exceptions`, `get_exit_code`, `get_fact_description`, `get_fact_exclude`, `get_fact_guidance`, `get_fact_include`, `get_fact_input`, `get_fact_link`, `get_fact_name`, `get_fact_package`, `get_fact_part_guidances`, `get_fact_settings`, `get_fact_severity`, `get_fact_why`, `get_fixes`, `get_gone_places`, `get_notes`, `get_off_rules`, `get_old_problems`, `get_package_folder`, `get_percent`, `get_problems`, `get_recorded_problems`, `get_rule_changes`, `get_rule_facts`, `get_rule_numbers`, `get_rules`, `get_rules_not_run`, `get_shown_problems`, `get_stale_lines`, `get_start_numbers`, `is_checked`, `is_exceptions_listed`, `is_numbered`, `is_quiet`, `is_settings_listed`, `is_strict`, `is_timed`, `is_warn_failing`, `set_document_states`, `set_exceptions`, `set_exceptions_listed`, `set_fact_exclude`, `set_fact_guidance`, `set_fact_include`, `set_fact_link`, `set_fact_package`, `set_fact_part_guidances`, `set_fact_settings`, `set_fact_severity`, `set_fact_why`, `set_fixes`, `set_gone_places`, `set_notes`, `set_numbered`, `set_off_rules`, `set_old_problems`, `set_package_folder`, `set_quiet`, `set_recorded_problems`, `set_rule_changes`, `set_rules_not_run`, `set_settings_listed`, `set_shown_problems`, `set_stale_lines`, `set_start_numbers`, `set_strict`, `set_timed`, `set_warn_fails`
- `dream_quality/rules/api`: functions `no_function_result`, `no_hidden_type`, `no_nil_error`, `no_text_error`, `shared_error`
- `dream_quality/rules/checklist`: functions `missing_box`, `open_box`
- `dream_quality/rules/code`: types `ClientPlace` (`FirstOrLast`, `FirstOnly`, `LastOnly`); functions `banned_calls`, `bool_prefix`, `client_place`, `few_parameters`, `few_paths`, `get_client_place`, `max_bool_fields`, `max_file_lines`, `max_function_lines`, `no_anonymous_logic`, `no_assert`, `no_copied_function`, `no_echo`, `no_error_discard`, `no_fixed_option`, `no_fixed_text`, `no_hidden_unused_parameter`, `no_kept_capture`, `no_let_assert`, `no_nested_case`, `no_paired_options`, `no_panic`, `no_todo`, `set_client_place`, `written_return_type`
- `dream_quality/rules/docs`: functions `constant_doc`, `constructor_doc`, `fence_language`, `function_doc`, `function_example`, `guide_contents`, `guide_example`, `link_target`, `link_text`, `module_doc`, `readme_extra_section`, `readme_missing_section`, `readme_section_order`, `release_note_missing_section`, `type_doc`
- `dream_quality/rules/erlang`: functions `no_anonymous_fun`
- `dream_quality/rules/errors`: functions `no_dropped_error`, `no_inspected_error`
- `dream_quality/rules/exceptions`: functions `get_exception_rules`, `no_reason`, `repeated`, `unknown_rule`, `unused`
- `dream_quality/rules/git`: types `BreakingFooter` (`FooterNeeded`, `FooterOptional`), `BreakingMark` (`MarkAllowed`, `MarkForbidden`), `FirstLetter` (`AnyLetter`, `LowerLetter`, `UpperLetter`), `ForbiddenPaths`, `LetterCase` (`ExactCase`, `AnyCase`), `Scope` (`NeedsScope`, `OptionalScope`, `NoScope`), `Template`, `TitleForm`; functions `blank_line_after_title`, `body_line_length`, `branch_prefix`, `breaking_change_footer`, `commit_section_order`, `commit_sections`, `commit_title`, `create_forbidden_paths`, `create_template`, `create_title_form`, `empty_commit_section`, `forbidden_files`, `forbidden_files_ignored`, `get_allowed_patterns`, `get_breaking_mark`, `get_first_letter`, `get_free_type_case`, `get_free_types`, `get_headings`, `get_path_case`, `get_patterns`, `get_scope`, `get_scope_patterns`, `get_scopes`, `get_type_case`, `get_types`, `pull_request_labels`, `required_footer`, `set_allowed_paths`, `set_breaking_mark`, `set_first_letter`, `set_free_types`, `set_path_case`, `set_scope_patterns`, `set_scopes`, `set_token_case`, `set_type_case`, `text_before_sections`, `title_end`, `title_length`, `title_pattern`
- `dream_quality/rules/hidden_modules`: functions `no_hidden_outside_internal`
- `dream_quality/rules/imports`: functions `allowed_dependencies`, `dependency_levels`, `forbidden_development_dependencies`, `no_git_dependencies`, `no_path_dependencies`
- `dream_quality/rules/modules`: types `FilePart` (`Imports`, `Types`, `Constants`, `PublicFunctions`, `PrivateFunctions`), `InternalAllowance` (`NoInternal`, `OpaqueTypeAccess`), `InternalCallers` (`AnyPackage`, `OwnPackageOnly`); functions `forbidden_imports`, `get_internal_allowance`, `get_internal_callers`, `internal_folders`, `necessary_files`, `no_internal_attribute`, `no_module_and_folder`, `no_needless_qualification`, `part_order`, `set_internal_allowance`, `set_internal_callers`
- `dream_quality/rules/names`: functions `banned_first_words`, `banned_words`, `listed_verb`, `max_name_words`, `no_get_from_storage`, `no_module_prefix`, `no_property_without_get`
- `dream_quality/rules/tests`: functions `arrange_act_assert`, `get_joined_sections`, `get_optional_sections`, `no_compared_bool`, `no_hidden_code`, `no_lost_assertion`, `one_matcher_per_file`, `set_joined_sections`, `set_optional_sections`, `test_file_for_module`
- `dream_quality/sample`: types `ExpectedProblem`, `Mismatch` (`NotRun`, `UnclearPlace`, `OtherProblems`), `Sample`, `SampleError` (`InvalidPath`, `DuplicatePath`, `InvalidRule`, `RuleOff`, `NoFileCovered`, `BrokenFiles`, `TypesUnavailable`, `NoPublicFile`, `NoSuchFile`, `EditsOverlap`, `EditOutsideText`), `SampleRun`, `TextPlace`; functions `add_file`, `create_expected_file_problem`, `create_expected_problem`, `create_sample`, `format_mismatch`, `format_problems`, `get_fixed_source`, `get_fixes`, `get_problems`, `run_rule`, `set_path`, `validate_problems`
- `dream_quality/severity`: types `Severity` (`Error`, `Warn`, `Off`)
- `dream_quality/standards`: types `ChecklistMoment` (`InPullRequest`, `AtEachCommit`), `FileException`, `Standards`; functions `add_exception`, `add_package`, `add_reporter`, `add_rule`, `create_standards`, `get_agent_document`, `get_base_branch`, `get_baseline`, `get_checklist_moment`, `get_checklist_template`, `get_document`, `get_exclude`, `get_file_exceptions`, `get_packages`, `get_paths`, `get_reporters`, `get_root`, `get_rules`, `get_shown_problems`, `get_warn_fails`, `set_agent_document`, `set_base_branch`, `set_baseline`, `set_checklist_moment`, `set_checklist_template`, `set_document`, `set_exclude`, `set_paths`, `set_root`, `set_rule`, `set_shown_problems`, `set_warn_fails`, `validate_standards`
- `dream_quality/types`: types `Constructor`, `Parameter`, `PublicAlias`, `PublicConstant`, `PublicFunction`, `PublicType`, `PublicTypes`, `Type` (`Named`, `Function`, `Tuple`, `Variable`), `TypesError` (`GleamMissing`, `ExportFailed`, `ExportUnreadable`, `UnknownForm`, `PackageFileUnreadable`, `ConfigUnparseable`, `TargetNotText`, `DependenciesNotTable`, `SampleUnwritten`, `ManifestLeft`); functions `get_aliases`, `get_constants`, `get_custom_types`, `get_function`, `get_functions`, `get_modules`, `get_package_name`, `get_target`, `has_module`, `has_public_type`, `is_prelude_type`, `walk_named_types`
- Each failure is a `dream_errors.Error(QualityError)`, with `FileUnreadable`, `SourceUnparseable` or `PlaceOutsideFile` as its cause

## Known Limits

- Dream Quality runs on Erlang only.
- The version of the property bags of the SARIF log is 4. `report FILE` reads only a log of this version.
- `Lint.NoErrorDiscard` does not report a dropped reason in a `case` on a name, because the name can keep the reason.
- `Naming.NoModulePrefix` does not report a name with `_to_`, because it cannot see whether the first argument has the type of the module.

## Testing

- 3544 tests, 0 failed, 100% line coverage of `src` (11560 of 11560 lines). Mode: the steps of `ci.yml` in order, on release/0.1.0 at 2397eb3 with dream_test at the tip of its release/3.1.0 (29e2045) and dream_errors at the tip of its release/2.0.0 (266ccad): the format check, the build with warnings as errors, the export of the interface and the check of hidden types, `gleam test` with line coverage on, Dream Quality on its own code, the check of the docs code blocks, and the docs build. Gleam 1.19.2, Erlang/OTP 29, macOS 27.2.1 on an Apple M1 Max with 64 GB
- The tests run the command line as a function, so the exit codes and the output count toward the coverage
- Dream Quality runs on its own code with the rules of its own standards, and finds no problem
- The tests compare the output in the docs with the real output
- The tests compare the list of optional rules with the rules in `src`
- The tests check each SARIF log against the schema of OASIS. The schema is in the tests, with its source and notice
- The tests also run each code block of the README, the guides and the doc comments

## Upgrading

### Migration Guide

This is the first release, so there is nothing to migrate. Add Dream Quality to a package as a dev dependency:

```sh
gleam add --dev dream_quality
```

## Documentation

- [dream_quality](https://hexdocs.pm/dream_quality) - v0.1.0
- [README](https://github.com/TrustBound/dream_quality/blob/main/README.md)
- [Start from an empty folder](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/getting-started.md)
- [All rules](https://github.com/TrustBound/dream_quality/blob/main/docs/rules.md)
- [Choose the rules of your team](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/choosing-rules.md)
- [Writing rules](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/writing-rules.md)
- [Testing rules](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/testing-rules.md)
- [Make a rule package](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/rule-packages.md)
- [Configuration and the command line](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/configuration.md)
- [Exceptions](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/exceptions.md)
- [The baseline](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/baseline.md)
- [The Git hooks](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/git-hooks.md)
- [Commit messages](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/commit-messages.md)
- [CI and pull requests](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/pull-requests.md)
- [Editors](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/editors.md)
- [Changelog](https://github.com/TrustBound/dream_quality/blob/main/CHANGELOG.md)

## Community

- [Discussions](https://github.com/TrustBound/dream/discussions)
- [Report Issues](https://github.com/TrustBound/dream_quality/issues)
- [Contributing Guide](https://github.com/TrustBound/dream_quality/blob/main/CONTRIBUTING.md)
