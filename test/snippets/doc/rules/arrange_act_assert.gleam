import dream_quality/rules/tests.{arrange_act_assert, set_optional_sections}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Tests.ArrangeActAssert`. A
/// test with nothing to set up leaves out `// Arrange`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
      "Arrange",
      "Act",
      "Assert",
    ])
    |> set_optional_sections(["Arrange"]),
  )
}
