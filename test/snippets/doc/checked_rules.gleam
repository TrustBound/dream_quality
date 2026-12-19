import dream_quality.{
  type Rule, type RuleProblem, get_name, get_valid_rules, set_rules_off,
  validate_rules,
}
import dream_quality/rules/code.{few_parameters, no_nested_case}
import gleam/list.{map}
import gleam/result

/// ["Functions.FewParameters", "Lint.NoNestedCase"]: the names of the rules
/// that validation checked, in their order.
pub fn get_checked_names() -> Result(List(String), List(RuleProblem)) {
  validate_rules([
    few_parameters(max_unlabelled: 2),
    no_nested_case(max_depth: 1),
  ])
  |> result.map(get_valid_rules)
  |> result.map(map(_, get_name))
}

/// The rules with the rule of nested cases off, still checked: a run skips
/// it, as `--only Functions.FewParameters` does.
pub fn get_rules_without_nesting() -> Result(List(Rule), List(RuleProblem)) {
  validate_rules([
    few_parameters(max_unlabelled: 2),
    no_nested_case(max_depth: 1),
  ])
  |> result.map(set_rules_off(_, where: is_nesting_rule))
  |> result.map(get_valid_rules)
}

fn is_nesting_rule(rule: Rule) -> Bool {
  get_name(rule) == "Lint.NoNestedCase"
}
