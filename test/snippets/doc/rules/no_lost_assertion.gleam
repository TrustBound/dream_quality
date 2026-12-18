import dream_quality/rules/tests.{no_lost_assertion}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Tests.NoLostAssertion`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    no_lost_assertion(assertions: ["dream_test/matchers.or_fail_with"]),
  )
}
