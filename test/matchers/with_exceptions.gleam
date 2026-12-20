//// A matcher step for the nolint tests: runs several rules on a sample in
//// memory, with the `nolint` comments of the sample applied. The test kit
//// runs one rule; these tests need comments for several rules at once.

import dream_quality.{type Problem, type Rule, SourceFile, run_rules_on_sources}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/snapshots.{type Sample}
import fixtures/source_runs.{get_outcome_problems}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{flat_map}

pub fn with_exceptions(
  result: MatchResult(Sample),
  rules: List(Rule),
) -> MatchResult(List(Problem)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(sample) -> MatchOk(run_rules_on_sample(sample, rules))
  }
}

fn run_rules_on_sample(sample: Sample, rules: List(Rule)) -> List(Problem) {
  [SourceFile(path: sample.path, source: sample.source, skipped_rules: [])]
  |> run_rules_on_sources(create_valid_rules(rules))
  |> flat_map(get_outcome_problems)
}
