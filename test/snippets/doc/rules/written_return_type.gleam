import dream_quality/rules/code.{written_return_type}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.WrittenReturnType`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(written_return_type())
}
