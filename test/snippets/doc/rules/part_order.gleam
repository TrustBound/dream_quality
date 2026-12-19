import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types, part_order,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Modules.PartOrder`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    part_order(order: [Imports, Types, PublicFunctions, PrivateFunctions]),
  )
}
