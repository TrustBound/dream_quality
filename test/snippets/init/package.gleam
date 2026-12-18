import dream_quality/command.{run_command}
import dream_quality/standards.{
  add_package, create_standards, set_agent_document, set_baseline, set_document,
}
import shop_standards.{create_shop_standards}

pub fn main() -> Nil {
  create_standards()
  |> add_package(create_shop_standards())
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
  |> run_command
}
