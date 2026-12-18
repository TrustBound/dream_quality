import dream_quality/rules/docs.{function_example}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Docs.FunctionExample`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(function_example())
}
