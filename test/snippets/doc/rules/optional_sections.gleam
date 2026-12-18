import dream_quality.{type Rule}
import dream_quality/rules/tests.{
  arrange_act_assert, get_optional_sections, set_optional_sections,
}

/// The rule `Tests.ArrangeActAssert` with `// Arrange` optional.
pub fn create_optional_rule() -> Rule {
  arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
    "Arrange", "Act", "Assert",
  ])
  |> set_optional_sections(["Arrange"])
}

/// `["Arrange"]` for `create_optional_rule()`.
pub fn get_optional(rule: Rule) -> List(String) {
  get_optional_sections(rule)
}
