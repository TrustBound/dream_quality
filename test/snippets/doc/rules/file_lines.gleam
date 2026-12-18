import dream_quality/rules/code.{file_lines}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Files.MaxLines`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(file_lines(max_lines: 12))
}
