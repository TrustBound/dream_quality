//// A matcher step for the nolint tests: the same run as `lint_with`, which
//// applies the `nolint` comments of the sample.

import dream_quality.{type Problem, type Rule}
import dream_test/types.{type MatchResult}
import fixtures/snapshots.{type Sample}
import matchers/lint_with.{lint_with}

pub fn with_exceptions(
  result: MatchResult(Sample),
  rules: List(Rule),
) -> MatchResult(List(Problem)) {
  lint_with(result, rules)
}
