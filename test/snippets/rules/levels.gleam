import dream_quality/command.{run_command_line}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

pub fn main() -> Nil {
  run_command_line(get_shop_standards())
}

/// The packages of a shop, from the lowest level. A package depends
/// only on packages at a lower level. The money package must not use the
/// checks of the shop for its own tests.
pub fn get_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    dependency_levels(from_lowest: [
      ["shop_money"],
      ["shop_cart", "shop_tax"],
      ["shop_web"],
    ]),
  )
  |> add_rule(
    forbidden_development_dependencies(for_packages: [
      #("shop_money", ["shop_checks"]),
    ]),
  )
}
