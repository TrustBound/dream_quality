import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types, order_in_file,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Modules.Order`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    order_in_file(order: [Imports, Types, PublicFunctions, PrivateFunctions]),
  )
}
