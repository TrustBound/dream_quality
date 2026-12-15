//// The test entrypoint: every suite, the progress and BDD reporters, and
//// the coverage gate that fails the run below 100% line coverage of src.

import dream_standards/cli_test
import dream_standards/config_fs_test
import dream_standards/config_test
import dream_standards/corpus_test
import dream_standards/engine_test
import dream_standards/glob_test
import dream_standards/no_error_discard_test
import dream_standards/no_module_prefix_test
import dream_standards/no_nested_case_test
import dream_standards/nolint_test
import dream_standards/position_test
import dream_test/coverage.{
  exclude_with_reason, json_path, minimum_percent, show_missing,
}
import dream_test/reporters/bdd
import dream_test/reporters/progress
import dream_test/runner.{exit_on_failure, progress_reporter, results_reporters}

pub fn main() {
  runner.new([
    config_fs_test.tests(),
    corpus_test.tests(),
    cli_test.tests(),
    config_test.tests(),
    engine_test.tests(),
    glob_test.tests(),
    no_error_discard_test.tests(),
    no_module_prefix_test.tests(),
    nolint_test.tests(),
    no_nested_case_test.tests(),
    position_test.tests(),
  ])
  |> progress_reporter(progress.new())
  |> results_reporters([bdd.new()])
  |> runner.coverage(
    coverage.new()
    |> exclude_with_reason(
      pattern: "src/dream_standards_main.erl",
      reason: "the process entrypoint halts the BEAM with the run's exit code, so the test suite cannot call it",
    )
    |> show_missing()
    |> minimum_percent(100.0)
    |> json_path("build/coverage/coverage.json"),
  )
  |> exit_on_failure()
  |> runner.run()
}
