import dream_quality/rules/hidden_modules.{no_hidden_outside_internal}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team that keeps hidden code under internal/.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_hidden_outside_internal())
}
