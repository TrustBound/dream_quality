import dream_quality/rules/code.{no_assert}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoAssert`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_assert())
}
