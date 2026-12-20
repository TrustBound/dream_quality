import dream_quality/command.{run_command_line}
import dream_quality/standards.{create_standards}

pub fn main() -> Nil {
  create_standards()
  |> run_command_line
}
