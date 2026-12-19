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

- `dream_quality`: the opaque `Rule` with `create_rule`, `set_severity`, `set_input`, `set_allowed_inputs`, `set_include`, `set_exclude`, `set_name`, `set_int`, `set_link`, `set_why`, `set_examples` and the `get_` functions
- `dream_quality`: `Check` (`OnModules`), `Files`, `File` with `get_path`, `get_module_name`, `get_kind`, `get_source` and `get_syntax`, and `get_files`
- `dream_quality`: the opaque `Finding` with `create_finding` and `create_line_finding`, and `Problem` with its place and line of code
- `dream_quality`: `Example` and `create_example`, `RuleProblem` and `validate_rules`
- `dream_quality`: `IntSetting`, `create_int_setting`, `Settings`, `get_int` and `SettingValue`
- `dream_quality`: `Input` (`EachFile` or `AllFiles`) and `ModuleKind` (`Source`, `Test` or `Dev`)
- `dream_quality`: `LintReport` with its `Exception`s, `run_rules_on_file`, `run_rules_on_file_at`, `run_rules_on_package` with `PackageFile`, `PackageOutcome`, `FileOutcome` and `RuleRun`, and `byte_to_position`
- `dream_quality/result`: `RunResult` with `create_run_result`, its `set_` and `get_` functions, `is_quiet`, `is_timed`, `is_exceptions_listed`, `is_checked` and `get_exit_code`, and `Diagnostic`, `Place` and `RuleResult`
- `dream_quality`: `SourceFile` and `run_rules_on_sources`, for code in memory
- `dream_quality/sample`: the test kit, with `Sample`, `create_sample`, `add_file`, `run_rule`, `SampleRun`, `get_problems`, `SampleError`, `ExpectedProblem`, `create_expected_problem`, `set_path`, `validate_problems`, `Mismatch`, `TextPlace`, `format_mismatch` and `format_problems`
- `dream_quality/reporter`: `Reporter`, `create_reporter`, `get_name` and `format_result`
- `dream_quality/rules/code`: `no_nested_case`, `no_error_discard`, `few_parameters`, `no_panic`, `no_todo`, `no_echo`, `no_let_assert`, `no_assert`, `no_anonymous_logic`, `no_kept_capture`, `no_hidden_unused_parameter`, `few_paths`, `max_function_lines`, `max_file_lines`, `banned_calls`, `no_copied_function`, `max_bool_fields`, `no_paired_options`, `no_fixed_option`, `no_fixed_text` and `client_place`
- `dream_quality/rules/names`: `no_module_prefix`, `no_property_without_get`, `banned_words`, `banned_first_words`, `no_get_from_storage`, `max_name_words` and `listed_verb`
- `dream_quality/rules/docs`: `module_doc`, `function_doc`, `type_doc`, `constructor_doc`, `constant_doc` and `function_example`
- `dream_quality/rules/modules`: `FilePart`, `part_order`, `no_module_and_folder`, `internal_folders`, `no_needless_qualification` and `forbidden_imports`
- `dream_quality/rules/tests`: `no_lost_assertion`, `no_compared_bool`, `one_matcher_per_file` and `test_file_for_module`
- `dream_quality/rules/exceptions`: `no_reason`, `unknown_rule`, `repeated`, `unused` and `get_exception_rules`, on in each new standards
- `dream_quality/standards`: `Standards`, `create_standards`, `add_rule`, `set_rule`, `set_paths`, `set_exclude`, `set_warn_fails`, `add_reporter`, `validate_standards` and the `get_` functions
- `dream_quality/command`: `run_command_line`, the whole command for your own module
- `dream_quality/severity`: `Error`, `Warn` and `Off`
- `dream_quality`: `RulePackage` with `create_package`, `get_package_name` and `get_package_rules`, and `SettingChange` with `get_setting_changes`
- `dream_quality`: `OnTexts`, `TextFile` with `get_text_path` and `get_text`, `create_text_finding` and `get_text_paths`
- `dream_quality`: `TextsSetting` with `create_texts_setting`, `set_texts` and `get_texts`
- `dream_quality`: `create_choice_setting` and `SettingValueUnknown`
- `dream_quality/standards`: `add_package`, `get_packages`, `set_root` and `get_root`
- `dream_quality/result`: `RuleChange`, `set_rule_changes` and `get_rule_changes`
- `dream_quality/rules/imports`: `dependency_levels` and `forbidden_development_dependencies`
- `dream_quality`: `OnTypes`, `OnMessages`, `OnRepository` and `ByReader`, `run_rules_on_messages` and `run_rules_on_repository`
- `dream_quality/types`: the types of the public API of a package, for a rule with `OnTypes`
- `dream_quality/rules/api`, `dream_quality/rules/errors`, `dream_quality/rules/git`, `dream_quality/rules/checklist`, `dream_quality/rules/erlang` and `dream_quality/rules/hidden_modules`: more optional rules. docs/rules.md lists each rule, with its settings
- `dream_quality/rules/code`: `bool_prefix` and `written_return_type`, and `set_client_place` with `FirstOrLast`, `FirstOnly` and `LastOnly` for `Functions.ClientPlace`
- `dream_quality/rules/code`: `no_copied_function(min_body_nodes:)`
- `dream_quality/result`: `set_shown_problems` with `AllProblems`, `set_settings_listed`, `set_fact_package` and `get_fact_package`, and the baseline, the numbers and the states of the files of the standards
- `dream_quality/markdown`: `parse_markdown`, for rules that read Markdown
- Each failure is a `dream_errors.Error(QualityError)`, with `FileUnreadable`, `SourceUnparseable` or `PlaceOutsideFile` as its cause

## Known Limits

- Dream Quality runs on Erlang only.
- The version of the property bags of the SARIF log is 4. `report FILE` reads only a log of this version.
- `Lint.NoErrorDiscard` does not report a dropped reason in a `case` on a name, because the name can keep the reason.
- `Naming.NoModulePrefix` does not report a name with `_to_`, because it cannot see whether the first argument has the type of the module.

## Testing

- 3119 tests, 0 failed, 100% line coverage of `src` (10241 of 10241 lines). Mode: one `make check` in a fresh clone of release/0.1.0 at e828527: the format check, the build with warnings as errors, `gleam test` with line coverage on, Dream Quality on its own code, the check of the docs code blocks, and the docs build. Gleam 1.19.2, Erlang/OTP 29, macOS 27.2.1 on an Apple M1 Max with 64 GB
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
