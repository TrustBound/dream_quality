//// Runs of the engine over sources in memory, and their problems.

import dream_quality.{
  type FileOutcome, type Problem, type Rule, type SourceFile, SourceFile,
  run_rules_on_sources,
}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{flat_map}

/// A source file at test.gleam with this source.
pub fn create_one_source(source: String) -> SourceFile {
  SourceFile(path: "test.gleam", source:, skipped_rules: [])
}

/// The problems of each file that was read and parsed.
pub fn get_source_problems(
  files: List(SourceFile),
  rules: List(Rule),
) -> List(Problem) {
  run_rules_on_sources(files, create_valid_rules(rules))
  |> flat_map(get_outcome_problems)
}

/// The problems of a file that was read and parsed. The test stops on a file
/// that was not.
pub fn get_outcome_problems(outcome: FileOutcome) -> List(Problem) {
  let assert Ok(report) = outcome.report
  report.problems
}
