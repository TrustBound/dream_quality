import dream_quality/rules/code.{function_lines}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.MaxLines`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(function_lines(max_lines: 5))
}
