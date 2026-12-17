# Dream Quality 0.1.0 Release Notes

**Release Date:** Unreleased

This is the first release of Dream Quality. It checks Gleam code against the coding standards of a team. It holds no rule set of its own: no rule that checks the code is on until a team adds it. Only the four rules that check the `nolint` comments are on from the start. A team writes its own rules, turns on some of the optional rules that come with the tool, or does both. It reports the problems in groups by rule, with the severity of each group, and each problem with its file, line, column and rule.

## Key Highlights

- **Optional rules, all off until you add them**: nested `case` (`Lint.NoNestedCase`), dropped error reasons (`Lint.NoErrorDiscard`), module names in function names (`Naming.NoModulePrefix`), and parameters without labels (`Functions.FewParameters`)
- **Only certain reports**: a rule claims less when correct code could get a report
- **Rules as Gleam values**: a rule of your own runs with the same engine as the optional rules
- **A test kit for rules**: `dream_quality/sample` runs one rule on sample code in memory, the same way as the command, and a test states the exact problems by the code where each one starts. A rule that did not run fails the test. The guide "Testing rules" shows it with real output.
- **Examples that are checked**: a rule carries a bad and a good source, and each run first checks that the rule gets both right
- **No empty run**: a run with no rule that checks the code stops with exit code 2. So does a run with no Gleam file to check, or with a rule that covers no file
- **Each file, or all files together**: the scope of a rule says whether its check gets one file at a time or every file of the package
- **Your standards in `dev/`**: `run_command(standards)` gives your own module the whole command
- **Settings in Gleam**: the settings of a rule are the labelled arguments of its function, such as `no_nested_case(max_depth: 2)`, so a typo does not compile
- **Exceptions with a reason**: `// nolint:Rule -- reason`. Four rules check them: `Exceptions.Unused`, `Exceptions.UnknownRule`, `Exceptions.NoReason` and `Exceptions.Repeated`. They are rules like all others: on in each new standards, and a team can change or turn off each one.
- **Exceptions that are counted**: each run counts the problems that a `nolint` comment covers. `--exceptions` lists them with their reasons
- **Reporters**: problems in groups by rule with the why one time, a short form for a coding agent, and reporters of your team as Gleam functions
- **SARIF for other tools**: `--reporter=sarif` prints one SARIF 2.1.0 log. SARIF is the OASIS standard. The tests check each log against its schema
- **One rule at a time**: `--only=RULE` runs one rule with the rules of the exceptions and names the rules that did not run, `--quiet` leaves out the why, and `--times` shows the time of each rule
- **Exit codes for CI**: 0 when each rule of the run ran and found nothing new, 1 for a problem, and 2 when something did not run
- **`explain RULE`**: what a rule checks, and its settings in your run

## What's New

### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_quality.{type Problem, type QualityError, run_rules_on_file}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// Runs two rules over one file and returns the rule of each problem, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
) -> Result(List(String), Error(QualityError)) {
  let rules = [no_nested_case(max_depth: 1), no_error_discard()]
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.problems, get_rule)
}

fn get_rule(problem: Problem) -> String {
  problem.rule
}
```

`run_rules_on_file` reads the file, parses it, runs the rules that you give it, and applies the `nolint` comments. `run_rules_on_file_at` reads one path and reports another.

### The library

- `dream_quality`: the opaque `Rule` with `create_rule`, `set_severity`, `set_scope`, `set_allowed_scopes`, `set_include`, `set_exclude`, `set_name`, `set_int`, `set_link`, `set_why`, `set_examples` and the `get_` functions
- `dream_quality`: `Check` (`OnModules`), `Files`, `File` with `get_path`, `get_module_name`, `get_kind`, `get_source` and `get_syntax`, and `get_files`
- `dream_quality`: the opaque `Finding` with `create_finding` and `create_line_finding`, and `Problem` with its place and line of code
- `dream_quality`: `Example` and `create_example`, `RuleProblem` and `validate_rules`
- `dream_quality`: `IntSetting`, `create_int_setting`, `Settings`, `get_int` and `SettingValue`
- `dream_quality`: `Scope` (`EachFile` or `AllFiles`) and `ModuleKind` (`Source`, `Test` or `Dev`)
- `dream_quality`: `LintReport` with its `Exception`s, `run_rules_on_file`, `run_rules_on_file_at`, `run_rules_on_package` with `PackageFile`, `PackageOutcome`, `FileOutcome` and `RuleRun`, and `byte_to_position`
- `dream_quality/result`: `RunResult` with `create_run_result`, its `set_` and `get_` functions, `is_quiet`, `is_timed`, `is_exceptions_listed`, `is_checked` and `get_exit_code`, and `Diagnostic`, `Place` and `RuleResult`
- `dream_quality`: `SourceFile` and `run_rules_on_sources`, for code in memory
- `dream_quality/sample`: the test kit, with `Sample`, `create_sample`, `add_file`, `run_rule`, `SampleRun`, `get_problems`, `SampleError`, `ExpectedProblem`, `create_expected_problem`, `set_path`, `validate_problems`, `Mismatch`, `TextPlace`, `format_mismatch` and `format_problems`
- `dream_quality/reporter`: `Reporter`, `create_reporter`, `get_name` and `format_result`
- `dream_quality/rules/code`: `no_nested_case`, `no_error_discard` and `few_parameters`
- `dream_quality/rules/names`: `no_module_prefix`
- `dream_quality/rules/exceptions`: `no_reason`, `unknown_rule`, `repeated`, `unused` and `get_exception_rules`, on in each new standards
- `dream_quality/standards`: `Standards`, `create_standards`, `add_rule`, `set_rule`, `set_paths`, `set_exclude`, `set_warn_fails`, `add_reporter`, `validate_standards` and the `get_` functions
- `dream_quality/command`: `run_command`, the whole command for your own module
- `dream_quality/severity`: `Error`, `Warn` and `Off`
- Each failure is a `dream_errors.Error(QualityError)`, with `FileUnreadable`, `SourceUnparseable` or `PlaceOutsideFile` as its cause

## Known Limits

- Dream Quality runs on Erlang only.
- The SARIF log does not hold the exceptions yet. A later release adds a saved log file, the `report` command and the GitHub reporter.
- `Lint.NoErrorDiscard` does not report a dropped reason in a `case` on a name, because the name can keep the reason.
- `Naming.NoModulePrefix` does not report a name with `_to_`, because it cannot see whether the first argument has the type of the module.

## Testing

- 540 tests, 0 failed, 100% line coverage of `src` (1174 of 1174 lines). Mode: one `gleam test` with line coverage on. Gleam 1.19.2, Erlang/OTP 29, macOS 27.2.1 on an Apple M1 Max with 64 GB
- The tests run the command line as a function, so the exit codes and the output count toward the coverage
- Dream Quality runs on its own code with every rule on, and finds no problem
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
- [All rules](https://github.com/TrustBound/dream_quality/blob/main/docs/rules.md)
- [Choose the rules of your team](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/choosing-rules.md)
- [Writing rules](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/writing-rules.md)
- [Testing rules](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/testing-rules.md)
- [Configuration and the command line](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/configuration.md)
- [Exceptions](https://github.com/TrustBound/dream_quality/blob/main/docs/guides/exceptions.md)
- [Changelog](https://github.com/TrustBound/dream_quality/blob/main/CHANGELOG.md)

## Community

- [Discussions](https://github.com/TrustBound/dream/discussions)
- [Report Issues](https://github.com/TrustBound/dream_quality/issues)
- [Contributing Guide](https://github.com/TrustBound/dream_quality/blob/main/CONTRIBUTING.md)
