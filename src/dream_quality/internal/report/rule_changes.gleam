//// What the standards changed in the rules of their rule packages.

import dream_quality.{
  type Rule, type RulePackage, type SettingChange, ValueChange, get_name,
  get_package_name, get_package_rules, get_setting_changes,
}
import dream_quality/result.{type RuleChange, RuleChange} as _run_result
import dream_quality/standards.{type Standards}
import gleam/list.{filter, filter_map, find, flat_map}
import gleam/result.{try}

/// Each rule of a rule package that is not the same in the standards, in
/// the order of the packages and their rules. A rule that only became `Off`
/// is not a change: the run lists it with the rules that are off.
pub fn get_rule_changes(standards: Standards) -> List(RuleChange) {
  standards.get_packages(standards)
  |> flat_map(get_package_changes(_, standards.get_rules(standards)))
}

fn get_package_changes(
  package: RulePackage,
  rules: List(Rule),
) -> List(RuleChange) {
  get_package_rules(package)
  |> filter_map(get_rule_change(
    first: _,
    package: get_package_name(package),
    rules: rules,
  ))
}

fn get_rule_change(
  first first: Rule,
  package package: String,
  rules rules: List(Rule),
) -> Result(RuleChange, Nil) {
  let name = get_name(first)
  use rule <- try(find(rules, has_name(_, name)))
  case
    get_setting_changes(rule, from: first)
    |> filter(is_shown)
  {
    [] -> Error(Nil)
    changes -> Ok(RuleChange(rule: name, package:, changes:))
  }
}

fn has_name(rule: Rule, name: String) -> Bool {
  get_name(rule) == name
}

/// A change that the line of changes shows: each change except a severity
/// that became `off`.
fn is_shown(change: SettingChange) -> Bool {
  case change {
    ValueChange(part: "severity", after: "off", ..) -> False
    _ -> True
  }
}
