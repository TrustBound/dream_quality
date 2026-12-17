//// Rule lists for the tests. The tool has no default list, so the tests
//// name the rules that they run.

import dream_quality.{type Rule}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/standards.{type Standards, add_rule, create_standards}
import gleam/list

/// No nested case, no dropped error reason, and no module name in a
/// function name, each with the settings that most tests use.
pub fn get_core_rules() -> List(Rule) {
  [no_nested_case(max_depth: 1), no_error_discard(), no_module_prefix()]
}

/// Standards that hold these rules, in this order.
pub fn create_standards_with(rules: List(Rule)) -> Standards {
  list.fold(rules, create_standards(), add_rule)
}
