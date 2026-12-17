import dream_quality.{get_package_name, set_severity}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_package, create_standards, get_packages, set_rule,
}
import gleam/list.{map}
import shop_standards.{create_shop_standards, few_parameters, no_nested_case}

/// The standards of a team that uses the rule package of the shop. The
/// team makes one rule a warning, and turns off another. Each run shows
/// both changes.
pub fn get_team_standards() -> Standards {
  create_standards()
  |> add_package(create_shop_standards())
  |> set_rule(no_nested_case() |> set_severity(Warn))
  |> set_rule(few_parameters() |> set_severity(Off))
}

/// The names of the packages of the standards: ["shop_standards"].
pub fn get_package_names() -> List(String) {
  map(get_packages(get_team_standards()), get_package_name)
}
