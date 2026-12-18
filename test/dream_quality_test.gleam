//// The test entrypoint: every suite, the progress and BDD reporters, and
//// the coverage gate that fails the run below 100% line coverage of src.
////
//// Eight tests of a group run at the same time. Most of the time of the
//// slow tests goes to programs such as `git` and `gleam`, which wait for
//// the disk or use the other processor cores. Each test has its own
//// folder, so the tests do not share files.

import dream_quality/baseline_test
import dream_quality/branch_run_test
import dream_quality/check_test
import dream_quality/checklist_test
import dream_quality/cli_test
import dream_quality/command_test
import dream_quality/comment_lines_test
import dream_quality/discovery_test
import dream_quality/doc_examples_test
import dream_quality/doc_output_test
import dream_quality/engine_test
import dream_quality/exclude_pattern_test
import dream_quality/explain_test
import dream_quality/failure_message_test
import dream_quality/fix_command_test
import dream_quality/hook_command_test
import dream_quality/hooks_test
import dream_quality/init_test
import dream_quality/input_test
import dream_quality/markdown_test
import dream_quality/messages_test
import dream_quality/position_test
import dream_quality/reporter_test
import dream_quality/reporters_test
import dream_quality/result_test
import dream_quality/root_test
import dream_quality/rule_api_test
import dream_quality/rule_examples_test
import dream_quality/rule_fixes_test
import dream_quality/rule_package_test
import dream_quality/rules/checklist_test as checklist_rules_test
import dream_quality/rules/code_test
import dream_quality/rules/commit_body_test
import dream_quality/rules/commit_title_test
import dream_quality/rules/docs_test
import dream_quality/rules/erlang_test
import dream_quality/rules/exceptions_test
import dream_quality/rules/git_test
import dream_quality/rules/hidden_modules_test
import dream_quality/rules/imports_test
import dream_quality/rules/local_time_test
import dream_quality/rules/markdown_rules_test
import dream_quality/rules/modules_test
import dream_quality/rules/names_test
import dream_quality/rules/tests_test
import dream_quality/run_promises_test
import dream_quality/sample_parity_test
import dream_quality/sample_test
import dream_quality/sarif_test
import dream_quality/settings_test
import dream_quality/skipped_folders_test
import dream_quality/snippets_test
import dream_quality/standards_document_test
import dream_quality/standards_test
import dream_quality/text_exceptions_test
import dream_quality/text_rule_test
import dream_quality/text_span_finding_test
import dream_quality/text_span_places_test
import dream_test/coverage.{
  exclude_with_reason, json_path, minimum_percent, show_missing,
}
import dream_test/reporters/bdd
import dream_test/reporters/progress
import dream_test/runner.{
  default_timeout_ms, exit_on_failure, max_concurrency, progress_reporter,
  results_reporters, run,
}
import fixtures/packages.{keep_git_inside_build}
import team/long_function_name_test

pub fn main() {
  keep_git_inside_build()
  runner.new([
    baseline_test.tests(),
    branch_run_test.tests(),
    check_test.tests(),
    hook_command_test.tests(),
    hooks_test.tests(),
    messages_test.tests(),
    checklist_test.tests(),
    cli_test.tests(),
    command_test.tests(),
    rule_examples_test.tests(),
    rule_fixes_test.tests(),
    tests_test.tests(),
    modules_test.tests(),
    docs_test.tests(),
    erlang_test.tests(),
    names_test.tests(),
    code_test.tests(),
    discovery_test.tests(),
    doc_examples_test.tests(),
    doc_output_test.tests(),
    engine_test.tests(),
    explain_test.tests(),
    fix_command_test.tests(),
    failure_message_test.tests(),
    exclude_pattern_test.tests(),
    imports_test.tests(),
    local_time_test.tests(),
    comment_lines_test.tests(),
    skipped_folders_test.tests(),
    text_span_finding_test.tests(),
    text_span_places_test.tests(),
    init_test.tests(),
    exceptions_test.tests(),
    commit_body_test.tests(),
    commit_title_test.tests(),
    git_test.tests(),
    hidden_modules_test.tests(),
    checklist_rules_test.tests(),
    input_test.tests(),
    position_test.tests(),
    rule_api_test.tests(),
    rule_package_test.tests(),
    run_promises_test.tests(),
    sample_parity_test.tests(),
    long_function_name_test.tests(),
    sample_test.tests(),
    sarif_test.tests(),
    reporter_test.tests(),
    result_test.tests(),
    reporters_test.tests(),
    root_test.tests(),
    settings_test.tests(),
    snippets_test.tests(),
    standards_document_test.tests(),
    standards_test.tests(),
    text_rule_test.tests(),
    markdown_test.tests(),
    markdown_rules_test.tests(),
    text_exceptions_test.tests(),
  ])
  |> max_concurrency(8)
  |> default_timeout_ms(60_000)
  |> progress_reporter(progress.new())
  |> results_reporters([bdd.new()])
  |> runner.coverage(
    coverage.new()
    |> exclude_with_reason(
      pattern: "src/dream_quality_main.erl",
      reason: "the process entrypoint halts the BEAM with the run's exit code, so the test suite cannot call it",
    )
    |> show_missing()
    |> minimum_percent(100.0)
    |> json_path("build/coverage/coverage.json"),
  )
  |> exit_on_failure()
  |> run()
}
