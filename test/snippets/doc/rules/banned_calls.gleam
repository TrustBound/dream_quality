import dream_quality/rules/code.{banned_calls}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.BannedCalls`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(banned_calls(calls: ["gleam/io", "gleam/string.inspect"]))
}
