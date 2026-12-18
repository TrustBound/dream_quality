import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_package, create_standards, set_rule,
}
import shop_standards.{few_parameters, no_nested_case}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The file that init wrote, with two changes of the team: one rule of
/// the package is a warning, and one is off.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_package(shop_standards.create_shop_standards())
  |> set_rule(no_nested_case() |> set_severity(Warn))
  |> set_rule(few_parameters() |> set_severity(Off))
}
