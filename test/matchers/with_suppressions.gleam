//// A matcher that lints a module snapshot's source the way a file on disk
//// is linted: the rules run, then the file's nolint suppressions apply.

import dream_standards.{
  type ModuleSnapshot, type Offense, type Rule, Test, run_rules_on_file_at,
}
import dream_test/types.{type MatchResult, MatchFailed, MatchOk}
import fixtures/packages.{create_directory_if_missing, save_file}
import gleam/int

const scratch_folder = "build/test-snapshots"

/// Save the snapshot's source to a file of its own, then run `rules` over it
/// through the public API with the file's nolint suppressions applied: a
/// suppression for a rule that ran is honest, one for a rule that did not
/// run is inert. The offenses carry the snapshot's path, under `test/` for a
/// test module. The chain goes on with the offenses that remain.
///
/// ## Example
///
/// ```gleam
/// snapshots.create_snapshot(lines)
/// |> should
/// |> with_suppressions(dream_standards.default_rules())
/// |> offense_messages()
/// |> be_equal([])
/// |> or_fail_with("Expected the suppressions to hold")
/// ```
pub fn with_suppressions(
  result: MatchResult(ModuleSnapshot),
  rules: List(Rule),
) -> MatchResult(List(Offense)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(snapshot) -> MatchOk(run_rules_on_snapshot(snapshot, rules))
  }
}

fn run_rules_on_snapshot(
  snapshot: ModuleSnapshot,
  rules: List(Rule),
) -> List(Offense) {
  create_directory_if_missing(scratch_folder)
  let file =
    scratch_folder <> "/" <> int.to_string(get_unique_integer()) <> ".gleam"
  save_file(file, snapshot.source)
  let assert Ok(report) =
    run_rules_on_file_at(file, get_report_path(snapshot), rules)
  report.offenses
}

fn get_report_path(snapshot: ModuleSnapshot) -> String {
  case snapshot.kind {
    Test -> "test/" <> snapshot.path
    _ -> snapshot.path
  }
}

@external(erlang, "erlang", "unique_integer")
fn get_unique_integer() -> Int
