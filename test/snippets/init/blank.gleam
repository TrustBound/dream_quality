import dream_quality/command.{run_command}
import dream_quality/standards.{
  create_standards, set_agent_document, set_document,
}

pub fn main() -> Nil {
  create_standards()
  |> set_document("STANDARDS.md")
  |> set_agent_document("AGENTS.md")
  |> run_command
}
