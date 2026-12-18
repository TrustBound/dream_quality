import dream_quality/rules/errors.{no_dropped_error}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoDroppedError`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_dropped_error())
}
