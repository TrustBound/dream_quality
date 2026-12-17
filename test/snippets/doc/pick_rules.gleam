import dream_quality.{type Rule}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/names.{no_module_prefix}

/// What one team picked, with its own numbers. Leave out each rule that
/// your team does not want.
pub fn get_rules() -> List(Rule) {
  [
    no_nested_case(max_depth: 2),
    no_error_discard(),
    no_module_prefix(),
    few_parameters(max_unlabelled: 3),
  ]
}
