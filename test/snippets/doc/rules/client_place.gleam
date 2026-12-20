import dream_quality/rules/code.{client_place}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.ClientPlace`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(client_place(types: ["Connection"]))
}
