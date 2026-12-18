import dream_quality.{type Rule}
import dream_quality/rules/tests.{
  arrange_act_assert, get_joined_sections, set_joined_sections,
}

/// The rule `Tests.ArrangeActAssert` that allows `// Act and Assert`.
pub fn create_joined_rule() -> Rule {
  arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
    "Arrange", "Act", "Assert",
  ])
  |> set_joined_sections(["Act", "Assert"])
}

/// `["Act", "Assert"]` for `create_joined_rule()`.
pub fn get_joined(rule: Rule) -> List(String) {
  get_joined_sections(rule)
}
