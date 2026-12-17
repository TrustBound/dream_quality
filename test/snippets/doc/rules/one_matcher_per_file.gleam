import dream_quality/rules/tests.{one_matcher_per_file}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Tests.OneMatcherPerFile`.
pub fn get_standards() -> Standards {
  create_standards()
  |> add_rule(one_matcher_per_file(type_name: "dream_test/types.MatchResult"))
}
