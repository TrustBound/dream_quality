import dream_quality/command.{run_command}
import dream_quality/standards.{add_package, create_standards, set_document}
import shop_standards.{create_shop_standards}

pub fn main() -> Nil {
  create_standards()
  |> add_package(create_shop_standards())
  |> set_document("STANDARDS.md")
  |> run_command
}
