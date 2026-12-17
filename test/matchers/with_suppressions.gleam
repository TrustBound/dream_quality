//// A matcher step for the nolint tests: the same run as `lint_with`, which
//// applies the `nolint` comments of the sample.

import dream_quality.{type Offense, type Rule}
import dream_test/types.{type MatchResult}
import fixtures/snapshots.{type Sample}
import matchers/lint_with.{lint_with}

pub fn with_suppressions(
  result: MatchResult(Sample),
  rules: List(Rule),
) -> MatchResult(List(Offense)) {
  lint_with(result, rules)
}
