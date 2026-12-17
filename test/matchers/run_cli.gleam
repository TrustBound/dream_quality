//// A matcher step: runs the command line with the core rules of the tests.

import dream_quality/internal/cli.{type CliOutcome, run_with}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/rule_sets.{create_standards_with, get_core_rules}

pub fn run_cli(result: MatchResult(List(String))) -> MatchResult(CliOutcome) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(args) ->
      MatchOk(run_with(args, create_standards_with(get_core_rules())))
  }
}
