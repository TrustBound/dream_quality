import dream_quality.{
  type Rule, few_parameters, no_error_discard, no_module_prefix, no_nested_case,
}

/// The built-in rules, with one `case` allowed inside another, and at most
/// three parameters without a label.
pub fn get_rules() -> List(Rule) {
  [
    no_nested_case(max_depth: 2),
    no_error_discard(),
    no_module_prefix(),
    few_parameters(max_unlabelled: 3),
  ]
}
