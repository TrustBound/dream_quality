import dream_quality/rules/code.{max_function_lines}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.MaxFunctionLines`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(max_function_lines(max_lines: 5))
}
