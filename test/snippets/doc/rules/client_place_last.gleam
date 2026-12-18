import dream_quality.{type Rule}
import dream_quality/rules/code.{
  type ClientPlace, LastOnly, client_place, get_client_place, set_client_place,
}

/// The rule `Functions.ClientPlace` that needs the connection last.
pub fn create_last_rule() -> Rule {
  client_place(types: ["Connection"])
  |> set_client_place(LastOnly)
}

/// LastOnly for `create_last_rule()`, and FirstOrLast for a rule that
/// kept the default.
pub fn get_place(rule: Rule) -> ClientPlace {
  get_client_place(rule)
}
