//// The settings of a whole run, as Gleam values: the rules and the rule
//// packages, the root of the package, the paths to check, the files that are
//// not part of the package, whether a warning fails the run, and the
//// reporters of the team. The module of a package in
//// `dev/` makes one and gives it to `command.run_command_line`.

import dream_quality.{
  type Rule, type RulePackage, type RuleProblem, type ValidRules,
  ExceptionForUnknownRule, ExceptionNotAllowed, ExceptionWithoutReason,
  InvalidExceptionPath, NoRuleToSet, RepeatedException, get_description,
  get_name, get_package_rules, is_exceptions_allowed, validate_rules,
}
import dream_quality/internal/checklist/checklist_text.{get_items}
import dream_quality/reporter.{type Reporter}
import dream_quality/result.{type ShownProblems, NewProblems} as _
import dream_quality/rules/checklist.{missing_box, open_box}
import dream_quality/rules/exceptions.{get_exception_rules}
import gleam/list.{any, append, find, flatten, map}
import gleam/option.{type Option, None, Some}
import gleam/string.{split, trim}

/// The rules and the settings of a run.
pub opaque type Standards {
  Standards(
    rules: List(Rule),
    paths: List(String),
    exclude: List(String),
    warn_fails: Bool,
    unset_names: List(String),
    reporters: List(Reporter),
    packages: List(RulePackage),
    root: String,
    file_exceptions: List(FileException),
    document: Option(String),
    agent_document: Option(String),
    baseline: Option(String),
    base_branch: String,
    checklist_moment: ChecklistMoment,
    checklist_template: String,
    shown_problems: ShownProblems,
  )
}

/// When the author does the checklist: the items of the rules that a
/// reader checks.
pub type ChecklistMoment {
  /// In the pull request: a full run writes the checklist into the template
  /// of the pull request, and the rules `Checklist.MissingBox` and
  /// `Checklist.OpenBox` fail a box that is missing or open. This is the
  /// default.
  InPullRequest
  /// At each commit: the `commit-msg` hook shows the items that fit the
  /// staged files, and the message needs the line `Checklist: done`.
  AtEachCommit
}

/// An exception for a whole file, in the standards. It is for a file that
/// cannot hold a `nolint` comment, such as a file in a format with no
/// comments, or a file that a tool writes again.
pub type FileException {
  /// One exception.
  FileException(
    /// The name of the rule that the exception covers.
    rule: String,
    /// The path of the file, relative to the root of the package.
    path: String,
    /// Why the rule does not hold in the file.
    reason: String,
  )
}

/// Makes the standards of a run, with the four rules of the exceptions from
/// `dream_quality/rules/exceptions`, and no rule that checks the code.
///
/// Returns standards that check the whole package, exclude no file, and fail
/// only on a problem at error severity. Add each rule with `add_rule`, and
/// change a rule of the exceptions with `set_rule`. A run with no rule that
/// checks the code stops with exit code 2, so an empty run never looks
/// clean.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn create_standards() -> Standards {
  Standards(
    rules: get_exception_rules(),
    paths: ["."],
    exclude: [],
    warn_fails: False,
    unset_names: [],
    reporters: [],
    packages: [],
    root: ".",
    file_exceptions: [],
    document: None,
    agent_document: None,
    baseline: None,
    base_branch: "main",
    checklist_moment: InPullRequest,
    checklist_template: ".github/pull_request_template.md",
    shown_problems: NewProblems,
  )
}

/// Adds the rule at the end of the rules of the run, and keeps every rule
/// that is there.
///
/// Returns the standards with the new rule. Use it for a new rule and for
/// each copy of a rule. A copy needs a name of its own from `set_name`: two
/// rules with one name stop the run with exit code 2.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn add_rule(standards: Standards, rule: Rule) -> Standards {
  Standards(..standards, rules: append(standards.rules, [rule]))
}

/// Replaces the rule of the run that has the same name, in its place.
///
/// Returns the standards with the rule replaced. Use it to change a rule of
/// standards that another module made, such as the shared standards of a team.
/// When the run has no rule with that name, the rule is not added: the run
/// stops with exit code 2, and says to use `add_rule`.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn set_rule(standards: Standards, rule: Rule) -> Standards {
  let name = get_name(rule)
  case any(standards.rules, has_name(_, name)) {
    True ->
      Standards(
        ..standards,
        rules: map(standards.rules, set_named_rule(_, rule, name)),
      )
    False ->
      Standards(..standards, unset_names: append(standards.unset_names, [name]))
  }
}

/// Checks the rules of the run before the run reads a file.
///
/// Returns the rules of the run, as `get_rules` gives them, as `ValidRules`
/// when they can run, for the functions that run rules. Otherwise returns `Error` with every problem: first each
/// `set_rule` that found no rule to replace, then the problems of
/// `validate_rules`.
///
/// ### Find a rule that is not there to replace <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/check_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type RuleProblem, type ValidRules}
/// import dream_quality/rules/code.{few_parameters, no_nested_case}
/// import dream_quality/standards.{
///   add_rule, create_standards, set_rule, validate_standards,
/// }
///
/// /// Checks standards that replace a rule that they do not have.
/// pub fn check_missing_rule() -> Result(ValidRules, List(RuleProblem)) {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> set_rule(few_parameters(max_unlabelled: 2))
///   |> validate_standards
/// }
/// ```
pub fn validate_standards(
  standards: Standards,
) -> Result(ValidRules, List(RuleProblem)) {
  let unset =
    append(
      map(standards.unset_names, NoRuleToSet),
      validate_file_exceptions(standards.file_exceptions, standards.rules),
    )
  join_problems(unset, validate_rules(get_rules(standards)))
}

/// Sets the folders and files to lint when the command line names no paths.
///
/// Returns the standards with the new paths, relative to the package root.
/// Paths on the command line replace them.
///
/// The tool never reads the folders of outputs and dependencies: `build`,
/// `_build`, `ebin`, `gen`, `deps`, `node_modules` and `.git`, except under
/// the folders `src`, `test` and `dev` beside a `gleam.toml`. A path that
/// you give here is read, also inside such a folder, but the walk below it
/// skips them again.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn set_paths(standards: Standards, paths: List(String)) -> Standards {
  Standards(..standards, paths: paths)
}

/// Sets the files that are not part of the package, as path patterns
/// relative to the package root.
///
/// Returns the standards with the new patterns. No rule reads these files,
/// also not a rule with the input `AllFiles`. Use it for files such as
/// fixtures that do not parse. A run reports a pattern that matches no file,
/// with exit code 2.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn set_exclude(standards: Standards, patterns: List(String)) -> Standards {
  Standards(..standards, exclude: patterns)
}

/// Sets whether a warning fails the run.
///
/// Returns the standards with the new value. With `True`, a warning gives
/// exit code 1.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/standards.{
///   type Standards, add_rule, create_standards, set_exclude, set_paths, set_rule,
///   set_warn_fails,
/// }
///
/// /// The standards that the team shares.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_rule(no_error_discard())
/// }
///
/// /// The standards of the team, with one `case` allowed inside another, the
/// /// parameter rule, only `src`, no fixtures, and a failure on a warning.
/// pub fn get_strict_standards() -> Standards {
///   get_team_standards()
///   |> set_rule(no_nested_case(max_depth: 2))
///   |> add_rule(few_parameters(max_unlabelled: 2))
///   |> set_paths(["src"])
///   |> set_exclude(["test/fixtures/**"])
///   |> set_warn_fails(True)
/// }
/// ```
pub fn set_warn_fails(standards: Standards, warn_fails: Bool) -> Standards {
  Standards(..standards, warn_fails: warn_fails)
}

/// Gets the rules of the run.
///
/// Returns the rules in the order of the run. When a rule that is on is
/// checked by a reader, and the checklist is in the pull request, the two
/// rules of its boxes from `dream_quality/rules/checklist` come at the end.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list.{map}
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     map(get_rules(standards), get_name),
///     get_paths(standards),
///     get_exclude(standards),
///     get_warn_fails(standards),
///   )
/// }
/// ```
pub fn get_rules(standards: Standards) -> List(Rule) {
  append(standards.rules, get_box_rules(standards))
}

/// Gets the paths to lint when the command line names none.
///
/// Returns `["."]`, the whole package, unless `set_paths` changed them.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list.{map}
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     map(get_rules(standards), get_name),
///     get_paths(standards),
///     get_exclude(standards),
///     get_warn_fails(standards),
///   )
/// }
/// ```
pub fn get_paths(standards: Standards) -> List(String) {
  standards.paths
}

/// Gets the path patterns of the files that are not part of the package.
///
/// Returns an empty list, unless `set_exclude` changed it.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list.{map}
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     map(get_rules(standards), get_name),
///     get_paths(standards),
///     get_exclude(standards),
///     get_warn_fails(standards),
///   )
/// }
/// ```
pub fn get_exclude(standards: Standards) -> List(String) {
  standards.exclude
}

/// Gets whether a warning fails the run.
///
/// Returns `False`, unless `set_warn_fails` changed it.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list.{map}
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     map(get_rules(standards), get_name),
///     get_paths(standards),
///     get_exclude(standards),
///     get_warn_fails(standards),
///   )
/// }
/// ```
pub fn get_warn_fails(standards: Standards) -> Bool {
  standards.warn_fails
}

/// Adds a reporter of the team to the run, next to the reporters of the
/// tool.
///
/// Returns the standards with the new reporter. `--reporter=<name>` chooses
/// it. A name that a reporter of the run already has stops the run with
/// exit code 2: `terminal`, `agent`, `sarif` and `github` are the names of
/// the reporters of the tool, and each of them has a reporter of its own in
/// `dream_quality/reporter`.
///
/// ### Add a reporter of the team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/team_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{get_name}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type Standards, add_reporter, add_rule, create_standards, get_reporters,
/// }
/// import gleam/list.{map}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// The standards of a team with a reporter of its own, which
/// /// `--reporter=count` chooses.
/// pub fn get_counted_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_reporter(count_reporter())
/// }
///
/// /// Gets the names of the reporters of the team.
/// pub fn get_team_reporter_names(standards: Standards) -> List(String) {
///   map(get_reporters(standards), get_name)
/// }
/// ```
pub fn add_reporter(standards: Standards, reporter: Reporter) -> Standards {
  Standards(..standards, reporters: append(standards.reporters, [reporter]))
}

/// Gets the reporters of the team.
///
/// Returns the reporters in the order that `add_reporter` added them, or
/// `[]`. The reporters of the tool are not in the list.
///
/// ### Add a reporter of the team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/team_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{get_name}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type Standards, add_reporter, add_rule, create_standards, get_reporters,
/// }
/// import gleam/list.{map}
/// import snippets/doc/count_reporter.{count_reporter}
///
/// /// The standards of a team with a reporter of its own, which
/// /// `--reporter=count` chooses.
/// pub fn get_counted_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> add_reporter(count_reporter())
/// }
///
/// /// Gets the names of the reporters of the team.
/// pub fn get_team_reporter_names(standards: Standards) -> List(String) {
///   map(get_reporters(standards), get_name)
/// }
/// ```
pub fn get_reporters(standards: Standards) -> List(Reporter) {
  standards.reporters
}

/// Adds each rule of a rule package to the standards, after the rules that
/// they have.
///
/// Returns the standards with the rules of the package. The standards keep
/// the package too, so each run compares each of its rules with the form
/// that the package gave, and shows what the team changed. Change a rule of
/// the package with `set_rule`, and turn it off with `set_severity(Off)`. A
/// rule of the package with the name of another rule stops the run with
/// exit code 2, as `add_rule` does.
///
/// ### Use a rule package and change it <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/team_with_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_package_name, set_severity}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{
///   type Standards, add_package, create_standards, get_packages, set_rule,
/// }
/// import gleam/list.{map}
/// import shop_standards.{create_shop_standards, few_parameters, no_nested_case}
///
/// /// The standards of a team that uses the rule package of the shop. The
/// /// team makes one rule a warning, and turns off another. Each run shows
/// /// both changes.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_package(create_shop_standards())
///   |> set_rule(no_nested_case() |> set_severity(Warn))
///   |> set_rule(few_parameters() |> set_severity(Off))
/// }
///
/// /// The names of the packages of the standards: ["shop_standards"].
/// pub fn get_package_names() -> List(String) {
///   map(get_packages(get_team_standards()), get_package_name)
/// }
/// ```
pub fn add_package(standards: Standards, package: RulePackage) -> Standards {
  Standards(
    ..standards,
    rules: append(standards.rules, get_package_rules(package)),
    packages: append(standards.packages, [package]),
  )
}

/// Gets the rule packages of the standards.
///
/// Returns the packages in the order that `add_package` got them, each in
/// the form that it gave, without the changes of the team.
///
/// ### Use a rule package and change it <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/team_with_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_package_name, set_severity}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{
///   type Standards, add_package, create_standards, get_packages, set_rule,
/// }
/// import gleam/list.{map}
/// import shop_standards.{create_shop_standards, few_parameters, no_nested_case}
///
/// /// The standards of a team that uses the rule package of the shop. The
/// /// team makes one rule a warning, and turns off another. Each run shows
/// /// both changes.
/// pub fn get_team_standards() -> Standards {
///   create_standards()
///   |> add_package(create_shop_standards())
///   |> set_rule(no_nested_case() |> set_severity(Warn))
///   |> set_rule(few_parameters() |> set_severity(Off))
/// }
///
/// /// The names of the packages of the standards: ["shop_standards"].
/// pub fn get_package_names() -> List(String) {
///   map(get_packages(get_team_standards()), get_package_name)
/// }
/// ```
pub fn get_packages(standards: Standards) -> List(RulePackage) {
  standards.packages
}

/// Sets the folder of the package that the run checks, relative to the
/// folder where the command runs.
///
/// Returns the standards with the root. Use it when the standards are in a
/// project of their own, such as a folder `standards/` in the package, with
/// `set_root("..")`. Each path of the run is then relative to that folder:
/// the paths of the standards, the paths of the command line, and each
/// pattern. The folder must hold a `gleam.toml`, or the run stops with exit
/// code 2. The default is `"."`, the folder where the command runs.
///
/// ### The standards of a package in another folder <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/init/root.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_command_line}
/// import dream_quality/standards.{
///   type Standards, create_standards, set_agent_document, set_baseline,
///   set_document, set_exclude, set_root,
/// }
///
/// pub fn main() -> Nil {
///   run_command_line(create_standards_standards())
/// }
///
/// /// The standards of the package, for `main`.
/// pub fn create_standards_standards() -> Standards {
///   create_standards()
///   |> set_root("..")
///   |> set_exclude(["standards/**"])
///   |> set_document("STANDARDS.md")
///   |> set_baseline("standards_baseline")
///   |> set_agent_document("AGENTS.md")
/// }
/// ```
pub fn set_root(standards: Standards, root: String) -> Standards {
  Standards(..standards, root: root)
}

/// Gets the root of the package that the run checks.
///
/// Returns the folder that `set_root` got, or `"."`.
///
/// ### Read the root <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_root.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{create_standards, get_root, set_root}
///
/// /// The folder of the package that the standards check: "..".
/// pub fn get_checked_folder() -> String {
///   create_standards()
///   |> set_root("..")
///   |> get_root
/// }
/// ```
pub fn get_root(standards: Standards) -> String {
  standards.root
}

/// Sets the file that a full run writes from the rules, such as
/// `STANDARDS.md`. The path is relative to the root of the package.
///
/// Returns the standards with the file. The run writes only the part
/// between the lines `<!-- dream_quality:start -->` and
/// `<!-- dream_quality:end -->`, so the text of the team around them stays.
/// A file with no markers stops the run with exit code 2, and the run says
/// which two lines to add. The part has a section for each rule that is on:
/// its description, its why, its examples, its settings and its files. A run
/// with `--only`, `fix`, a diagnostic or `run_standards` writes nothing.
///
/// ### Name the files of the standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_documents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_agent_document, get_document, set_agent_document,
///   set_document,
/// }
/// import gleam/option.{type Option}
///
/// /// The files that a full run keeps up to date from the rules: the full text
/// /// for people, and the file with the section for agents, as
/// /// `#(Some("STANDARDS.md"), Some("AGENTS.md"))`.
/// pub fn get_document_files() -> #(Option(String), Option(String)) {
///   let standards =
///     create_standards()
///     |> set_document("STANDARDS.md")
///     |> set_agent_document("AGENTS.md")
///   #(get_document(standards), get_agent_document(standards))
/// }
/// ```
pub fn set_document(standards: Standards, path: String) -> Standards {
  Standards(..standards, document: Some(path))
}

/// Gets the file that a full run writes from the rules.
///
/// Returns the path that `set_document` got, or `None`.
///
/// ### Name the files of the standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_documents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_agent_document, get_document, set_agent_document,
///   set_document,
/// }
/// import gleam/option.{type Option}
///
/// /// The files that a full run keeps up to date from the rules: the full text
/// /// for people, and the file with the section for agents, as
/// /// `#(Some("STANDARDS.md"), Some("AGENTS.md"))`.
/// pub fn get_document_files() -> #(Option(String), Option(String)) {
///   let standards =
///     create_standards()
///     |> set_document("STANDARDS.md")
///     |> set_agent_document("AGENTS.md")
///   #(get_document(standards), get_agent_document(standards))
/// }
/// ```
pub fn get_document(standards: Standards) -> Option(String) {
  standards.document
}

/// Sets the file that holds the section for agents, such as `AGENTS.md`.
/// A full run keeps the section up to date between the lines
/// `<!-- dream_quality:agents:start -->` and
/// `<!-- dream_quality:agents:end -->`: one line for each rule that the tool
/// checks, and each rule that a reader checks, with its steps, what is good
/// and what to do if not. All that an agent must follow is in the section,
/// so the section names no other file.
///
/// Returns the standards with the file. The text of the file outside the
/// markers stays the same, byte for byte. A file with no markers is not
/// changed: the run stops with exit code 2 and says which two lines to add.
/// A file that does not exist is made with the markers. `check` fails when
/// the section is not up to date.
///
/// ### Name the files of the standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_documents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_agent_document, get_document, set_agent_document,
///   set_document,
/// }
/// import gleam/option.{type Option}
///
/// /// The files that a full run keeps up to date from the rules: the full text
/// /// for people, and the file with the section for agents, as
/// /// `#(Some("STANDARDS.md"), Some("AGENTS.md"))`.
/// pub fn get_document_files() -> #(Option(String), Option(String)) {
///   let standards =
///     create_standards()
///     |> set_document("STANDARDS.md")
///     |> set_agent_document("AGENTS.md")
///   #(get_document(standards), get_agent_document(standards))
/// }
/// ```
pub fn set_agent_document(standards: Standards, path: String) -> Standards {
  Standards(..standards, agent_document: Some(path))
}

/// Gets the file that holds the section for agents.
///
/// Returns the path that `set_agent_document` got, or `None`.
///
/// ### Name the files of the standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/standards_documents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_agent_document, get_document, set_agent_document,
///   set_document,
/// }
/// import gleam/option.{type Option}
///
/// /// The files that a full run keeps up to date from the rules: the full text
/// /// for people, and the file with the section for agents, as
/// /// `#(Some("STANDARDS.md"), Some("AGENTS.md"))`.
/// pub fn get_document_files() -> #(Option(String), Option(String)) {
///   let standards =
///     create_standards()
///     |> set_document("STANDARDS.md")
///     |> set_agent_document("AGENTS.md")
///   #(get_document(standards), get_agent_document(standards))
/// }
/// ```
pub fn get_agent_document(standards: Standards) -> Option(String) {
  standards.agent_document
}

/// Sets the folder of the baseline, such as `standards_baseline`, from the
/// root of the package. The baseline holds the problems that the team
/// accepted, so that only a new or worse problem fails a run. A full run
/// writes it, and `check` compares with it.
///
/// Returns the standards with the folder.
///
/// ### Keep a baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/baseline_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_base_branch, get_baseline, set_base_branch, set_baseline,
/// }
/// import gleam/option.{type Option}
///
/// /// The folder of the baseline and the branch that `check` compares with,
/// /// as `#(Some("standards_baseline"), "develop")`.
/// pub fn get_baseline_settings() -> #(Option(String), String) {
///   let standards =
///     create_standards()
///     |> set_baseline("standards_baseline")
///     |> set_base_branch("develop")
///   #(get_baseline(standards), get_base_branch(standards))
/// }
/// ```
pub fn set_baseline(standards: Standards, folder: String) -> Standards {
  Standards(..standards, baseline: Some(folder))
}

/// Gets the folder of the baseline.
///
/// Returns `Some(folder)` after `set_baseline`, or `None` when each problem
/// fails the run.
///
/// ### Keep a baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/baseline_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_base_branch, get_baseline, set_base_branch, set_baseline,
/// }
/// import gleam/option.{type Option}
///
/// /// The folder of the baseline and the branch that `check` compares with,
/// /// as `#(Some("standards_baseline"), "develop")`.
/// pub fn get_baseline_settings() -> #(Option(String), String) {
///   let standards =
///     create_standards()
///     |> set_baseline("standards_baseline")
///     |> set_base_branch("develop")
///   #(get_baseline(standards), get_base_branch(standards))
/// }
/// ```
pub fn get_baseline(standards: Standards) -> Option(String) {
  standards.baseline
}

/// Sets the branch that `check` compares with, such as `develop`. The
/// default is `main`. `check` finds the commit where the branch of the
/// run began, from the branch with this name, or else from the branch of
/// this name on `origin`.
///
/// Returns the standards with the branch.
///
/// ### Keep a baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/baseline_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_base_branch, get_baseline, set_base_branch, set_baseline,
/// }
/// import gleam/option.{type Option}
///
/// /// The folder of the baseline and the branch that `check` compares with,
/// /// as `#(Some("standards_baseline"), "develop")`.
/// pub fn get_baseline_settings() -> #(Option(String), String) {
///   let standards =
///     create_standards()
///     |> set_baseline("standards_baseline")
///     |> set_base_branch("develop")
///   #(get_baseline(standards), get_base_branch(standards))
/// }
/// ```
pub fn set_base_branch(standards: Standards, branch: String) -> Standards {
  Standards(..standards, base_branch: branch)
}

/// Gets the branch that `check` compares with.
///
/// Returns the branch of `set_base_branch`, or `main`.
///
/// ### Keep a baseline <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/baseline_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/standards.{
///   create_standards, get_base_branch, get_baseline, set_base_branch, set_baseline,
/// }
/// import gleam/option.{type Option}
///
/// /// The folder of the baseline and the branch that `check` compares with,
/// /// as `#(Some("standards_baseline"), "develop")`.
/// pub fn get_baseline_settings() -> #(Option(String), String) {
///   let standards =
///     create_standards()
///     |> set_baseline("standards_baseline")
///     |> set_base_branch("develop")
///   #(get_baseline(standards), get_base_branch(standards))
/// }
/// ```
pub fn get_base_branch(standards: Standards) -> String {
  standards.base_branch
}

/// Sets which problems the report of a pull request shows: `NewProblems`,
/// the default, or `AllProblems`. With `AllProblems` the report also lists
/// the problems that the baseline holds, and says for each one that it
/// does not fail the branch.
///
/// Returns the standards with the choice.
///
/// ### Show each problem in a pull request <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/shown_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{type ShownProblems, AllProblems}
/// import dream_quality/standards.{
///   type Standards, create_standards, get_shown_problems, set_shown_problems,
/// }
///
/// /// The team wants each problem in the report of a pull request: also the
/// /// problems that the baseline holds, which do not fail the branch.
/// pub fn show_all_problems() -> Standards {
///   create_standards()
///   |> set_shown_problems(AllProblems)
/// }
///
/// /// What the report of a pull request shows for `show_all_problems()`:
/// /// AllProblems.
/// pub fn get_shown() -> ShownProblems {
///   get_shown_problems(show_all_problems())
/// }
/// ```
pub fn set_shown_problems(
  standards: Standards,
  shown: ShownProblems,
) -> Standards {
  Standards(..standards, shown_problems: shown)
}

/// Gets which problems the report of a pull request shows.
///
/// Returns `NewProblems`, unless `set_shown_problems` changed it.
///
/// ### Show each problem in a pull request <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/shown_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/result.{type ShownProblems, AllProblems}
/// import dream_quality/standards.{
///   type Standards, create_standards, get_shown_problems, set_shown_problems,
/// }
///
/// /// The team wants each problem in the report of a pull request: also the
/// /// problems that the baseline holds, which do not fail the branch.
/// pub fn show_all_problems() -> Standards {
///   create_standards()
///   |> set_shown_problems(AllProblems)
/// }
///
/// /// What the report of a pull request shows for `show_all_problems()`:
/// /// AllProblems.
/// pub fn get_shown() -> ShownProblems {
///   get_shown_problems(show_all_problems())
/// }
/// ```
pub fn get_shown_problems(standards: Standards) -> ShownProblems {
  standards.shown_problems
}

/// Sets when the author does the checklist: `InPullRequest`, the default,
/// or `AtEachCommit`.
///
/// Returns the standards with the moment.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn set_checklist_moment(
  standards: Standards,
  moment: ChecklistMoment,
) -> Standards {
  Standards(..standards, checklist_moment: moment)
}

/// Gets when the author does the checklist.
///
/// Returns `InPullRequest` unless `set_checklist_moment` changed it.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn get_checklist_moment(standards: Standards) -> ChecklistMoment {
  standards.checklist_moment
}

/// Sets the template of a pull request, from the root of the package. When
/// the checklist is in the pull request, a full run writes it there between
/// the markers of the tool, as in the file of `set_document`.
///
/// Returns the standards with the path.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn set_checklist_template(standards: Standards, path: String) -> Standards {
  Standards(..standards, checklist_template: path)
}

/// Gets the template of a pull request that holds the checklist.
///
/// Returns `.github/pull_request_template.md`, the place where GitHub reads
/// it, unless `set_checklist_template` changed it.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn get_checklist_template(standards: Standards) -> String {
  standards.checklist_template
}

/// Adds an exception for a whole file, for a file that cannot hold a
/// `nolint` comment.
///
/// Returns the standards with the exception. `rule` is the rule value, the
/// same value that `add_rule` takes, so a misspelt rule does not compile.
/// The exception covers each problem of the rule in the file at `file`,
/// relative to the root of the package, and the run lists each covered
/// problem with the reason, as it does for a comment. When the rule runs on
/// the file and finds nothing, the exception is a problem of
/// `Exceptions.Unused` on line 1 of the file.
///
/// `validate_standards` refuses an exception for a rule that the standards
/// do not have, with `ExceptionForUnknownRule`: the compiler cannot see
/// that the rule was added. It also refuses a rule that allows no
/// exception, an empty reason, a path that is not relative to the root,
/// and a second exception for the same rule and file.
///
/// ### An exception for a file that a tool writes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/file_exception.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type FileException, type Standards, add_exception, add_rule, create_standards,
///   get_file_exceptions,
/// }
///
/// /// Standards with an exception for a file that a tool writes again from a
/// /// grammar, so a comment in it does not stay. The rule is made one time,
/// /// and the same value is added and excepted.
/// pub fn get_generated_standards() -> Standards {
///   let nested_case = no_nested_case(max_depth: 1)
///   create_standards()
///   |> add_rule(nested_case)
///   |> add_exception(
///     nested_case,
///     file: "src/shop/generated/parser.gleam",
///     reason: "a tool writes this file from the grammar",
///   )
/// }
///
/// /// The exceptions of the standards, for a report of the team.
/// pub fn get_generated_exceptions() -> List(FileException) {
///   get_file_exceptions(get_generated_standards())
/// }
/// ```
///
/// ### An exception in a ready rule set <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/file_exception_rule_set.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type Standards, add_exception, add_rule, create_standards,
/// }
///
/// /// The rule of the rule set of the shop for nested cases. A rule set gives
/// /// each of its rules as a function, so a team can name the rule again.
/// pub fn nested_case() -> Rule {
///   no_nested_case(max_depth: 1)
/// }
///
/// /// The ready rule set of the shop.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(nested_case())
/// }
///
/// /// The rule set of the shop, with an exception for a file that a tool
/// /// writes.
/// pub fn get_parser_standards() -> Standards {
///   create_shop_standards()
///   |> add_exception(
///     nested_case(),
///     file: "src/shop/generated/parser.gleam",
///     reason: "a tool writes this file from the grammar",
///   )
/// }
/// ```
pub fn add_exception(
  standards: Standards,
  rule: Rule,
  file path: String,
  reason reason: String,
) -> Standards {
  Standards(
    ..standards,
    file_exceptions: append(standards.file_exceptions, [
      FileException(rule: get_name(rule), path:, reason:),
    ]),
  )
}

/// Gets the exceptions for whole files that `add_exception` added.
///
/// Returns them in the order in which they were added, or an empty list.
///
/// ### An exception for a file that a tool writes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/file_exception.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type FileException, type Standards, add_exception, add_rule, create_standards,
///   get_file_exceptions,
/// }
///
/// /// Standards with an exception for a file that a tool writes again from a
/// /// grammar, so a comment in it does not stay. The rule is made one time,
/// /// and the same value is added and excepted.
/// pub fn get_generated_standards() -> Standards {
///   let nested_case = no_nested_case(max_depth: 1)
///   create_standards()
///   |> add_rule(nested_case)
///   |> add_exception(
///     nested_case,
///     file: "src/shop/generated/parser.gleam",
///     reason: "a tool writes this file from the grammar",
///   )
/// }
///
/// /// The exceptions of the standards, for a report of the team.
/// pub fn get_generated_exceptions() -> List(FileException) {
///   get_file_exceptions(get_generated_standards())
/// }
/// ```
pub fn get_file_exceptions(standards: Standards) -> List(FileException) {
  standards.file_exceptions
}

fn has_name(rule: Rule, name: String) -> Bool {
  get_name(rule) == name
}

fn set_named_rule(old old: Rule, new new: Rule, name name: String) -> Rule {
  case has_name(old, name) {
    True -> new
    False -> old
  }
}

/// The problems of the exceptions in the standards, each exception
/// checked against the rules and the exceptions before it.
fn validate_file_exceptions(
  exceptions: List(FileException),
  rules: List(Rule),
) -> List(RuleProblem) {
  validate_each_exception(exceptions, [], rules)
}

fn validate_each_exception(
  exceptions: List(FileException),
  earlier earlier: List(FileException),
  rules rules: List(Rule),
) -> List(RuleProblem) {
  case exceptions {
    [] -> []
    [exception, ..rest] ->
      append(
        validate_file_exception(exception, earlier:, rules:),
        validate_each_exception(rest, [exception, ..earlier], rules),
      )
  }
}

/// The problems of one exception: its rule, its reason, its path, and an
/// earlier exception for the same rule and file.
fn validate_file_exception(
  exception: FileException,
  earlier earlier: List(FileException),
  rules rules: List(Rule),
) -> List(RuleProblem) {
  let FileException(rule:, path:, reason:) = exception
  flatten([
    validate_exception_rule(rule, path:, rules:),
    get_problem_if(trim(reason) == "", ExceptionWithoutReason(rule:, path:)),
    get_problem_if(!is_package_path(path), InvalidExceptionPath(rule:, path:)),
    get_problem_if(
      any(earlier, is_same_place(_, exception)),
      RepeatedException(rule:, path:),
    ),
  ])
}

/// An exception names a rule of the standards that allows exceptions.
fn validate_exception_rule(
  rule: String,
  path path: String,
  rules rules: List(Rule),
) -> List(RuleProblem) {
  case find(rules, has_name(_, rule)) {
    Ok(found) ->
      get_problem_if(
        !is_exceptions_allowed(found),
        ExceptionNotAllowed(rule:, path:),
      )
    Error(Nil) -> [ExceptionForUnknownRule(rule:, path:)]
  }
}

fn get_problem_if(condition: Bool, problem: RuleProblem) -> List(RuleProblem) {
  case condition {
    True -> [problem]
    False -> []
  }
}

fn is_same_place(earlier: FileException, exception: FileException) -> Bool {
  earlier.rule == exception.rule && earlier.path == exception.path
}

/// A path relative to the root of the package: not empty, not from the
/// root of the file system, and with no empty, `.` or `..` part.
fn is_package_path(path: String) -> Bool {
  case path {
    "" -> False
    "/" <> _ -> False
    _ -> has_good_parts(path)
  }
}

fn has_good_parts(path: String) -> Bool {
  !any(split(path, "/"), is_bad_part)
}

fn is_bad_part(part: String) -> Bool {
  case part {
    "" | "." | ".." -> True
    _ -> False
  }
}

/// The rules of the boxes, with the title of each item, when the checklist
/// is in the pull request and has an item.
fn get_box_rules(standards: Standards) -> List(Rule) {
  let items = map(get_items(standards.rules), get_description)
  case standards.checklist_moment, items {
    InPullRequest, [_, ..] -> [missing_box(items:), open_box(items:)]
    InPullRequest, [] | AtEachCommit, _ -> []
  }
}

/// The rules when nothing is wrong, or the problems of the standards
/// first, then the problems of the rules.
fn join_problems(
  unset: List(RuleProblem),
  checked: Result(ValidRules, List(RuleProblem)),
) -> Result(ValidRules, List(RuleProblem)) {
  case unset, checked {
    [], _ -> checked
    _, Ok(_) -> Error(unset)
    _, Error(problems) -> Error(append(unset, problems))
  }
}
