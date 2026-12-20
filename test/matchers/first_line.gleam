//// A matcher that keeps the first line of a text.

import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import gleam/string.{split_once}

/// Pass on the text up to its first line break, or the whole text when it
/// has none.
///
/// ## Example
///
/// ```gleam
/// ["explain", "Lint.NoNestedCase", root]
/// |> should
/// |> run_cli()
/// |> output()
/// |> first_line()
/// |> be_equal("Lint.NoNestedCase: warn in this package, error by default")
/// |> or_fail_with("Expected the configured severity")
/// ```
pub fn first_line(result: MatchResult(String)) -> MatchResult(String) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(text) -> MatchOk(get_first_line(text))
  }
}

fn get_first_line(text: String) -> String {
  case split_once(text, "\n") {
    Ok(#(line, _rest)) -> line
    Error(Nil) -> text
  }
}
