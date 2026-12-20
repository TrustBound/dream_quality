import dream_quality/rules/code.{max_file_lines}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Files.MaxFileLines`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(max_file_lines(max_lines: 12))
}
