//// What the standards changed in the rules of their rule packages, and
//// which package gave each rule.

import dream_quality.{
  type Rule, type RulePackage, type SettingChange, ValueChange, get_name,
  get_package_name, get_package_rules, get_setting_changes,
}
import dream_quality/result.{
  type RuleChange, type RuleResult, RuleChange, RuleResult, get_fact_name,
  set_fact_package,
} as _run_result
import dream_quality/standards.{type Standards}
import gleam/list.{any, filter, filter_map, find, flat_map}
import gleam/result.{try}

/// Each rule of a rule package that is not the same in the standards, in
/// the order of the packages and their rules. A rule that only became `Off`
/// is not a change: the run lists it with the rules that are off.
pub fn get_rule_changes(standards: Standards) -> List(RuleChange) {
  standards.get_packages(standards)
  |> flat_map(get_package_changes(_, standards.get_rules(standards)))
}

/// The result of a rule, with the name of the first rule package that has
/// a rule of its name. A rule that the team wrote stays as it is.
pub fn add_rule_package(ran: RuleResult, standards: Standards) -> RuleResult {
  case find_package_name(standards, get_fact_name(ran.facts)) {
    Ok(package) ->
      RuleResult(..ran, facts: set_fact_package(ran.facts, package))
    Error(Nil) -> ran
  }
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

fn find_package_name(
  standards: Standards,
  rule_name: String,
) -> Result(String, Nil) {
  standards.get_packages(standards)
  |> find(has_package_rule(_, rule_name))
  |> result.map(get_package_name)
}

fn has_package_rule(package: RulePackage, rule_name: String) -> Bool {
  any(get_package_rules(package), has_name(_, rule_name))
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
