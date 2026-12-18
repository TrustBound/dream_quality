import dream_quality/rules/code.{no_anonymous_logic}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoAnonymousLogic`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_anonymous_logic())
}
