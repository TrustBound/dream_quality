import dream_quality/rules/code.{bool_fields}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Types.MaxBoolFields`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(bool_fields(max_fields: 2))
}
