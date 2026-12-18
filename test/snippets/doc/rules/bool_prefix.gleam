import dream_quality/rules/code.{bool_prefix}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Functions.BoolPrefix`.
pub fn get_standards() -> Standards {
  create_standards()
  |> add_rule(bool_prefix(prefixes: ["is_", "has_"]))
}
