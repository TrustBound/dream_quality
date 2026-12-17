//// The rule package of a shop team: a small rule package, as a team would
//// publish it on Hex. It gives names, limits, whys and links to the general
//// rules of Dream Quality. The links are placeholders.

import dream_quality.{
  type Rule, type RulePackage, create_package, set_exclude, set_link, set_why,
}
import dream_quality/rules/code
import dream_quality/rules/imports.{dependency_levels}

/// All rules of the shop team. A team that adds the package gets each one.
pub fn create_shop_standards() -> RulePackage {
  create_package(name: "shop_standards", rules: [
    no_nested_case(),
    no_error_discard(),
    few_parameters(),
    dependencies_point_down(),
  ])
}

/// No `case` inside a `case`.
pub fn no_nested_case() -> Rule {
  code.no_nested_case(max_depth: 1)
  |> set_why("A named function says what the inner choice is about.")
  |> set_link("https://example.com/shop-standards#nested-case")
}

/// A `case` on a call names the reason of each error.
pub fn no_error_discard() -> Rule {
  code.no_error_discard()
  |> set_why("The reason of an error is what a person needs to fix it.")
  |> set_link("https://example.com/shop-standards#error-reason")
}

/// At most two parameters without a label, except in the tests.
pub fn few_parameters() -> Rule {
  code.few_parameters(max_unlabelled: 2)
  |> set_exclude(["test/**"])
  |> set_why("A label says which value goes where.")
  |> set_link("https://example.com/shop-standards#labels")
}

/// The packages of the shop ship only with packages at a lower level.
pub fn dependencies_point_down() -> Rule {
  dependency_levels(from_lowest: [
    ["shop_money"],
    ["shop_cart", "shop_tax"],
    ["shop_web"],
  ])
  |> set_why("If two packages need each other, nobody can release one alone.")
  |> set_link("https://example.com/shop-standards#levels")
}
