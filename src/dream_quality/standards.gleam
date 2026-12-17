//// The settings of a whole run, as Gleam values: the rules and the rule
//// packages, the root of the package, the paths to check, the files that are
//// not part of the package, whether a warning fails the run, and the
//// reporters of the team. The module of a package in
//// `dev/` makes one and gives it to `command.run_command`.

import dream_quality.{type Rule, type RulePackage, type RuleProblem, NoRuleToSet}
import dream_quality/reporter.{type Reporter}
import dream_quality/rules/exceptions
import gleam/list
import gleam/result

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
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
    rules: exceptions.get_exception_rules(),
    paths: ["."],
    exclude: [],
    warn_fails: False,
    unset_names: [],
    reporters: [],
    packages: [],
    root: ".",
  )
}

/// Adds the rule at the end of the rules of the run, and keeps every rule
/// that is there.
///
/// Returns the standards with the new rule. Use it for a new rule and for
/// each copy of a rule. A copy needs a name of its own from `set_name`: two
/// rules with one name stop the run with exit code 2.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
  Standards(..standards, rules: list.append(standards.rules, [rule]))
}

/// Replaces the rule of the run that has the same name, in its place.
///
/// Returns the standards with the rule replaced. Use it to change a rule of
/// standards that another module made, such as the shared standards of a team.
/// When the run has no rule with that name, the rule is not added: the run
/// stops with exit code 2, and says to use `add_rule`.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
  let name = dream_quality.get_name(rule)
  case list.any(standards.rules, has_name(_, name)) {
    True ->
      Standards(
        ..standards,
        rules: list.map(standards.rules, replace_rule_of_name(_, rule, name)),
      )
    False ->
      Standards(
        ..standards,
        unset_names: list.append(standards.unset_names, [name]),
      )
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  dream_quality.get_name(rule) == name
}

fn replace_rule_of_name(
  old old: Rule,
  new new: Rule,
  name name: String,
) -> Rule {
  case has_name(old, name) {
    True -> new
    False -> old
  }
}

/// Checks the rules of the run before the run reads a file.
///
/// Returns `Ok(Nil)` when the rules can run. Otherwise returns `Error` with
/// every problem: first each `set_rule` that found no rule to replace, then
/// the problems of `validate_rules`.
///
/// ### Find a rule that is not there to replace <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/check_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type RuleProblem}
/// import dream_quality/rules/code.{few_parameters, no_nested_case}
/// import dream_quality/standards.{
///   add_rule, create_standards, set_rule, validate_standards,
/// }
///
/// /// Checks standards that replace a rule that they do not have.
/// pub fn check_missing_rule() -> Result(Nil, List(RuleProblem)) {
///   create_standards()
///   |> add_rule(no_nested_case(max_depth: 1))
///   |> set_rule(few_parameters(max_unlabelled: 2))
///   |> validate_standards
/// }
/// ```
pub fn validate_standards(
  standards: Standards,
) -> Result(Nil, List(RuleProblem)) {
  let unset = list.map(standards.unset_names, NoRuleToSet)
  case unset, dream_quality.validate_rules(standards.rules) {
    [], checked -> checked
    _, checked -> Error(list.append(unset, result.unwrap_error(checked, [])))
  }
}

/// Sets the folders and files to lint when the command line names no paths.
///
/// Returns the standards with the new paths, relative to the package root.
/// Paths on the command line replace them.
///
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
/// ### Write the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/strict_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
/// Returns the rules in the order of the run.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     list.map(get_rules(standards), get_name),
///     get_paths(standards),
///     get_exclude(standards),
///     get_warn_fails(standards),
///   )
/// }
/// ```
pub fn get_rules(standards: Standards) -> List(Rule) {
  standards.rules
}

/// Gets the paths to lint when the command line names none.
///
/// Returns `["."]`, the whole package, unless `set_paths` changed them.
///
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     list.map(get_rules(standards), get_name),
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
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     list.map(get_rules(standards), get_name),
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
/// ### Read back the standards of a run <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/standards_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name}
/// import dream_quality/standards.{
///   type Standards, get_exclude, get_paths, get_rules, get_warn_fails,
/// }
/// import gleam/list
///
/// /// Reads back the settings of a run: the rule names, the paths, the
/// /// excluded files, and whether a warning fails the run.
/// pub fn get_standards_settings(
///   standards: Standards,
/// ) -> #(List(String), List(String), List(String), Bool) {
///   #(
///     list.map(get_rules(standards), get_name),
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
/// it. A second reporter with the same name, or a reporter named `terminal`
/// or `agent`, stops the run with exit code 2.
///
/// ### Add a reporter of the team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/team_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{get_name}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type Standards, add_reporter, add_rule, create_standards, get_reporters,
/// }
/// import gleam/list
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
///   list.map(get_reporters(standards), get_name)
/// }
/// ```
pub fn add_reporter(standards: Standards, reporter: Reporter) -> Standards {
  Standards(
    ..standards,
    reporters: list.append(standards.reporters, [reporter]),
  )
}

/// Gets the reporters of the team.
///
/// Returns the reporters in the order that `add_reporter` added them, or
/// `[]`. The reporters of the tool are not in the list.
///
/// ### Add a reporter of the team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/team_reporter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/reporter.{get_name}
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/standards.{
///   type Standards, add_reporter, add_rule, create_standards, get_reporters,
/// }
/// import gleam/list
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
///   list.map(get_reporters(standards), get_name)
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
/// ### Use a rule package and change it <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/team_with_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_package_name, set_severity}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{
///   type Standards, add_package, create_standards, get_packages, set_rule,
/// }
/// import gleam/list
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
///   list.map(get_packages(get_team_standards()), get_package_name)
/// }
/// ```
pub fn add_package(standards: Standards, package: RulePackage) -> Standards {
  Standards(
    ..standards,
    rules: list.append(
      standards.rules,
      dream_quality.get_package_rules(package),
    ),
    packages: list.append(standards.packages, [package]),
  )
}

/// Gets the rule packages of the standards.
///
/// Returns the packages in the order that `add_package` got them, each in
/// the form that it gave, without the changes of the team.
///
/// ### Use a rule package and change it <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/team_with_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_package_name, set_severity}
/// import dream_quality/severity.{Off, Warn}
/// import dream_quality/standards.{
///   type Standards, add_package, create_standards, get_packages, set_rule,
/// }
/// import gleam/list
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
///   list.map(get_packages(get_team_standards()), get_package_name)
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
/// ### The standards of a package in another folder <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/init/root.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_command}
/// import dream_quality/standards.{create_standards, set_exclude, set_root}
///
/// pub fn main() -> Nil {
///   create_standards()
///   |> set_root("..")
///   |> set_exclude(["standards/**"])
///   |> run_command
/// }
/// ```
pub fn set_root(standards: Standards, root: String) -> Standards {
  Standards(..standards, root: root)
}

/// Gets the root of the package that the run checks.
///
/// Returns the folder that `set_root` got, or `"."`.
///
/// ### Read the root <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/standards_root.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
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
