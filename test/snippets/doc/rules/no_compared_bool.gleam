import dream_quality/rules/tests.{no_compared_bool}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Tests.NoComparedBool`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    no_compared_bool(matchers: ["dream_test/matchers.be_true"], steps: [
      "dream_test/matchers.should",
    ]),
  )
}
