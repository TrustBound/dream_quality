import dream_quality/rules/names.{listed_verb}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Naming.ListedVerb`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    listed_verb(verbs: ["create_*", "get_*", "set_*", "*_to_*"], named_types: [
      "Rule",
    ]),
  )
}
