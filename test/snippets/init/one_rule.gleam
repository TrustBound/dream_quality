import dream_quality.{set_severity}
import dream_quality/command.{run_command}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  add_rule, create_standards, set_agent_document, set_baseline, set_document,
}

pub fn main() -> Nil {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
  |> run_command
}
