import dream_quality.{type Rule, type RuleProblem}
import dream_quality/rules/code.{
  type ClientPlace, LastOnly, client_place, get_client_place, set_client_place,
}

/// The rule `Functions.ClientPlace` that needs the connection last.
pub fn create_last_rule() -> Rule {
  client_place(types: ["Connection"])
  |> set_client_place(LastOnly)
}

/// Ok(LastOnly) for `create_last_rule()`, and Ok(FirstOrLast) for a rule
/// that kept the default.
pub fn get_place(rule: Rule) -> Result(ClientPlace, RuleProblem) {
  get_client_place(rule)
}
