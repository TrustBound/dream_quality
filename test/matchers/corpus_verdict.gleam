//// A matcher that runs a corpus example's rule and returns the offenses the
//// example produced, never a Bool: the verdict the docs promise is judged
//// by the offenses the chain carries.

import dream_standards.{type Offense}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/corpus
import fixtures/corpus_manifest.{type Example}

/// Run the row's rule over its vendored snippet and pass on the offenses
/// whose span starts inside the row's line range. A clean row carries none;
/// an offending row carries the findings the docs name.
///
/// ## Example
///
/// ```gleam
/// corpus.load_example("naming_user.gleam", "18-20")
/// |> should
/// |> corpus_verdict()
/// |> offense_rules()
/// |> be_equal(["Naming.NoModulePrefix"])
/// |> or_fail_with("Expected user_find to offend in module user")
/// ```
pub fn corpus_verdict(
  result: MatchResult(Example),
) -> MatchResult(List(Offense)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(example) -> MatchOk(corpus.get_offenses_in_range(example))
  }
}
