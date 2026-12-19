import dream_quality.{type RuleProblem, type ValidRules, validate_rules}
import dream_quality/rules/code.{no_nested_case}

/// Checks two copies of one rule that have the same name.
pub fn check_twin_rules() -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([no_nested_case(max_depth: 1), no_nested_case(max_depth: 2)])
}
