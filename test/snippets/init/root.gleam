import dream_quality/command.{run_command}
import dream_quality/standards.{
  create_standards, set_agent_document, set_baseline, set_document, set_exclude,
  set_root,
}

pub fn main() -> Nil {
  create_standards()
  |> set_root("..")
  |> set_exclude(["standards/**"])
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
  |> run_command
}
