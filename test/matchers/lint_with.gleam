//// A matcher step: runs the rules on a sample through the public API and
//// gives the offenses, with the `nolint` comments of the sample applied.

import dream_quality.{type Offense, type Rule, run_rules_on_file_at}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/packages.{create_directory_if_missing, save_file}
import fixtures/snapshots.{type Sample}
import gleam/int

const scratch_folder = "build/test-snapshots"

pub fn lint_with(
  result: MatchResult(Sample),
  rules: List(Rule),
) -> MatchResult(List(Offense)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(sample) -> MatchOk(run_rules_on_sample(sample, rules))
  }
}

/// Saves the sample in a file of its own and runs the rules on it.
pub fn run_rules_on_sample(sample: Sample, rules: List(Rule)) -> List(Offense) {
  create_directory_if_missing(scratch_folder)
  let file =
    scratch_folder <> "/" <> int.to_string(get_unique_integer()) <> ".gleam"
  save_file(file, sample.source)
  let assert Ok(report) = run_rules_on_file_at(file, sample.path, rules)
  report.offenses
}

@external(erlang, "erlang", "unique_integer")
fn get_unique_integer() -> Int
