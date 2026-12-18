import dream_quality.{type Rule, is_exceptions_allowed, set_exceptions_allowed}
import dream_quality/rules/code.{no_error_discard}

/// The rule for dropped reasons, with no exception: a `nolint` comment for
/// it is a problem of the rule, and it hides nothing.
pub fn get_strict_discard_rule() -> Rule {
  no_error_discard()
  |> set_exceptions_allowed(False)
}

/// Checks whether a team can write an exception for the rule.
pub fn can_have_exceptions(rule: Rule) -> Bool {
  is_exceptions_allowed(rule)
}
