import dream_quality.{set_severity}
import dream_quality/command.{run_command}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Warn}
import dream_quality/standards.{type Standards, add_rule, create_standards}

pub fn main() -> Nil {
  run_command(get_standards())
}

/// One rule that the team tries, as a warning. No other rule checks the
/// code. The four rules of the exceptions check the `nolint` comments.
pub fn get_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))
}
