import dream_quality.{type RuleProblem, type ValidRules}
import dream_quality/rules/code.{few_parameters, no_nested_case}
import dream_quality/standards.{
  add_rule, create_standards, set_rule, validate_standards,
}

/// Checks standards that replace a rule that they do not have.
pub fn check_missing_rule() -> Result(ValidRules, List(RuleProblem)) {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> set_rule(few_parameters(max_unlabelled: 2))
  |> validate_standards
}
