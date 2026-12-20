import dream_quality/rules/api.{no_hidden_type}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Api.NoHiddenType`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_hidden_type())
}
