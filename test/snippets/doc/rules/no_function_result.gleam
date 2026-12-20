import dream_quality/rules/api.{no_function_result}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Api.NoFunctionResult`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_function_result())
}
