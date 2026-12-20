import dream_quality/rules/api.{no_text_error}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Api.NoTextError`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_text_error())
}
