import dream_quality.{type Rule}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type Standards, add_exception, add_rule, create_standards,
}

/// The rule of the rule set of the shop for nested cases. A rule set gives
/// each of its rules as a function, so a team can name the rule again.
pub fn nested_case() -> Rule {
  no_nested_case(max_depth: 1)
}

/// The ready rule set of the shop.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(nested_case())
}

/// The rule set of the shop, with an exception for a file that a tool
/// writes.
pub fn get_parser_standards() -> Standards {
  create_shop_standards()
  |> add_exception(
    nested_case(),
    file: "src/shop/generated/parser.gleam",
    reason: "a tool writes this file from the grammar",
  )
}
