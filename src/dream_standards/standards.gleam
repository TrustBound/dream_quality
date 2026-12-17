//// The settings of a whole run, as Gleam values: the rules, the paths to
//// lint, the files that are not part of the package, and whether a warning
//// fails the run. A package's own `main` makes one and gives it to
//// `cli.run_command`.

import dream_standards.{type Rule, type RuleProblem, NoRuleToSet}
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
  )
}

/// A run of the rules over the whole package, with no excluded files, where
/// only an error fails the run.
pub fn create_standards(rules: List(Rule)) -> Standards {
  Standards(
    rules: rules,
    paths: ["."],
    exclude: [],
    warn_fails: False,
    unset_names: [],
  )
}

/// Adds the rule at the end of the run's rules, and keeps every rule that
/// is there. Use it for a new rule and for each copy of a rule. A copy
/// needs a name of its own from `set_name`: two rules with one name stop
/// the run with exit code 2.
pub fn add_rule(standards: Standards, rule: Rule) -> Standards {
  Standards(..standards, rules: list.append(standards.rules, [rule]))
}

/// Replaces the run's rule that has the same name, in its place. Use it to
/// change a rule of `default_rules()`. When the run has no rule with that
/// name, the rule is not added: the run stops with exit code 2 and says to
/// use `add_rule`.
pub fn set_rule(standards: Standards, rule: Rule) -> Standards {
  let name = dream_standards.get_name(rule)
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
  dream_standards.get_name(rule) == name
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

/// Checks the run's rules before the run reads a file: `Ok(Nil)`, or every
/// problem. A `set_rule` that found nothing to replace comes first, then
/// the problems of `validate_rules`.
pub fn validate_standards(
  standards: Standards,
) -> Result(Nil, List(RuleProblem)) {
  let unset = list.map(standards.unset_names, NoRuleToSet)
  case unset, dream_standards.validate_rules(standards.rules) {
    [], checked -> checked
    _, checked -> Error(list.append(unset, result.unwrap_error(checked, [])))
  }
}

/// Sets the folders and files to lint when the command line names no
/// paths, relative to the package root. Command line paths replace them.
pub fn set_paths(standards: Standards, paths: List(String)) -> Standards {
  Standards(..standards, paths: paths)
}

/// Sets the path patterns of the files that are not part of the package,
/// relative to the package root: no rule reads them, not even a rule with
/// the scope `AllFiles`. Use it for files such as fixtures that do not
/// parse. A run reports a pattern that matches no file, with exit code 2.
pub fn set_exclude(standards: Standards, patterns: List(String)) -> Standards {
  Standards(..standards, exclude: patterns)
}

/// Sets whether a warning fails the run with exit code 1.
pub fn set_warn_fails(standards: Standards, warn_fails: Bool) -> Standards {
  Standards(..standards, warn_fails: warn_fails)
}

/// The rules of the run.
pub fn get_rules(standards: Standards) -> List(Rule) {
  standards.rules
}

/// The paths to lint when the command line names none.
pub fn get_paths(standards: Standards) -> List(String) {
  standards.paths
}

/// The path patterns of the files that are not part of the package.
pub fn get_exclude(standards: Standards) -> List(String) {
  standards.exclude
}

/// Whether a warning fails the run.
pub fn get_warn_fails(standards: Standards) -> Bool {
  standards.warn_fails
}
