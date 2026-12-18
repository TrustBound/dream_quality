import dream_quality/result.{
  type RuleFacts, EachModule, create_rule_facts, get_fact_package,
  set_fact_package,
}
import gleam/option.{type Option}

/// The facts of a rule that the rule package shop_standards gave.
pub fn create_package_facts() -> RuleFacts {
  create_rule_facts(
    name: "Shop.NoFloatTotal",
    description: "A total is never a Float.",
    input: EachModule,
  )
  |> set_fact_package("shop_standards")
}

/// Some("shop_standards") for `create_package_facts()`, and None for the
/// facts of a rule that the team wrote.
pub fn get_package(facts: RuleFacts) -> Option(String) {
  get_fact_package(facts)
}
