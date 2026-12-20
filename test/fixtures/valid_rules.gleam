//// Rules that a test runs, checked as every run needs them.

import dream_quality.{type Rule, type ValidRules, validate_rules}

/// The rules, checked by `validate_rules`. The test stops when they have
/// a problem, because a test of a run needs rules that can run.
pub fn create_valid_rules(rules: List(Rule)) -> ValidRules {
  let assert Ok(valid) = validate_rules(rules)
  valid
}
