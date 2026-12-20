import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_agent_document, set_baseline,
  set_document,
}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The standards of the package, for `main`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
