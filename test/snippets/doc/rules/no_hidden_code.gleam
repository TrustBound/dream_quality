import dream_quality/rules/tests.{no_hidden_code}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team whose tests use only the public API.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_hidden_code())
}
