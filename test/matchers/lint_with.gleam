//// A matcher step: runs the rules on a sample through the public API and
//// gives the problems, with the `nolint` comments of the sample applied.

import dream_quality.{
  type FileOutcome, type Problem, type Rule, SourceFile, run_rules_on_sources,
}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/snapshots.{type Sample}
import gleam/list

pub fn lint_with(
  result: MatchResult(Sample),
  rules: List(Rule),
) -> MatchResult(List(Problem)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(sample) -> MatchOk(run_rules_on_sample(sample, rules))
  }
}

/// Runs the rules on the sample in memory, at the path of the sample.
pub fn run_rules_on_sample(sample: Sample, rules: List(Rule)) -> List(Problem) {
  [SourceFile(path: sample.path, source: sample.source, skipped_rules: [])]
  |> run_rules_on_sources(rules)
  |> list.flat_map(get_outcome_problems)
}

fn get_outcome_problems(outcome: FileOutcome) -> List(Problem) {
  let assert Ok(report) = outcome.report
  report.problems
}
