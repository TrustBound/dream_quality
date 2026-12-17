import dream_quality.{type RuleProblem, few_parameters, no_nested_case}
import dream_quality/standards.{create_standards, set_rule, validate_standards}

/// Checks standards that replace a rule that they do not have.
pub fn check_missing_rule() -> Result(Nil, List(RuleProblem)) {
  create_standards([no_nested_case(max_depth: 1)])
  |> set_rule(few_parameters(max_unlabelled: 2))
  |> validate_standards
}
