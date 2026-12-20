//// The test entrypoint: every suite, the progress and BDD reporters, and
//// the coverage gate that fails the run below 100% line coverage of src.
////
//// Eight tests of a group run at the same time. Most of the time of the
//// slow tests goes to programs such as `git` and `gleam`, which wait for
//// the disk or use the other processor cores. Each test has its own
//// folder, so the tests do not share files.

import dream_quality/all_flag_test
import dream_quality/baseline_test
import dream_quality/branch_run_test
import dream_quality/changed_command_test
import dream_quality/check_test
import dream_quality/checklist_test
import dream_quality/cli_test
import dream_quality/command_test
import dream_quality/comment_lines_test
import dream_quality/commit_guide_test
import dream_quality/commit_rule_commits_test
import dream_quality/config_flag_test
import dream_quality/discovery_test
import dream_quality/doc_examples_test
import dream_quality/doc_output_test
import dream_quality/echo_fix_test
import dream_quality/engine_test
import dream_quality/example_fixes_test
import dream_quality/exclude_pattern_test
import dream_quality/explain_test
import dream_quality/failure_message_test
import dream_quality/fix_choices_test
import dream_quality/fix_command_test
import dream_quality/fix_copies_test
import dream_quality/fix_halves_test
import dream_quality/fix_report_test
import dream_quality/fix_texts_test
import dream_quality/formats_test
import dream_quality/github_test
import dream_quality/guidance_test
import dream_quality/guide_contents_fix_test
import dream_quality/hook_command_test
import dream_quality/hooks_test
import dream_quality/init_test
import dream_quality/input_test
import dream_quality/markdown_test
import dream_quality/messages_test
import dream_quality/modules_and_texts_test
import dream_quality/named_types_test
import dream_quality/numbers_history_test
import dream_quality/numbers_test
import dream_quality/position_test
import dream_quality/report_test
import dream_quality/reporter_test
import dream_quality/reporters_test
import dream_quality/result_test
import dream_quality/root_test
import dream_quality/round_trip_test
import dream_quality/rule_api_examples_test
import dream_quality/rule_api_test
import dream_quality/rule_examples_test
import dream_quality/rule_fixes_test
import dream_quality/rule_package_test
import dream_quality/rules/api_test
import dream_quality/rules/checklist_test as checklist_rules_test
import dream_quality/rules/choice_settings_test
import dream_quality/rules/code_test
import dream_quality/rules/commit_body_test
import dream_quality/rules/commit_template_test
import dream_quality/rules/commit_title_test
import dream_quality/rules/docs_test
import dream_quality/rules/erlang_test
import dream_quality/rules/errors_test
import dream_quality/rules/exceptions_test
import dream_quality/rules/git_test
import dream_quality/rules/hidden_modules_test
import dream_quality/rules/imports_test
import dream_quality/rules/listed_verb_test
import dream_quality/rules/local_time_test
import dream_quality/rules/markdown_rules_test
import dream_quality/rules/modules_test
import dream_quality/rules/names_test
import dream_quality/rules/no_hidden_code_test
import dream_quality/rules/no_internal_attribute_test
import dream_quality/rules/tests_test
import dream_quality/run_promises_test
import dream_quality/sample_parity_test
import dream_quality/sample_test
import dream_quality/sarif_test
import dream_quality/secret_files_test
import dream_quality/section_order_fix_test
import dream_quality/settings_test
import dream_quality/skipped_folders_test
import dream_quality/snippets_test
import dream_quality/standards_document_test
import dream_quality/standards_test
import dream_quality/text_exceptions_test
import dream_quality/text_rule_test
import dream_quality/text_span_finding_test
import dream_quality/text_span_places_test
import dream_quality/types_check_test
import dream_quality/types_run_test
import dream_quality/types_test
import dream_quality/valid_rules_test
import dream_test/coverage.{
  exclude_with_reason, json_path, minimum_percent, show_missing,
}
import dream_test/parallel.{ParallelConfig}
import dream_test/reporters/bdd
import dream_test/reporters/progress
import dream_test/runner.{
  add_suites_with_config, default_timeout_ms, exit_on_failure, max_concurrency,
  progress_reporter, results_reporters, run,
}
import fixtures/packages.{keep_git_inside_build}
import fixtures/projects.{create_project_states}
import team/long_function_name_test

/// The limit of a test, and of the set-up and the clean-up, of the Git
/// hooks. Many of these tests build the whole tool in a private folder, and
/// the clean-up deletes every repository of the tests. On the runner of
/// GitHub such a build took up to 60 seconds, the default limit, so a
/// correct run could fail for time alone. The limit is no claim of a test:
/// it is five times the slowest build there.
const hook_limit_milliseconds = 300_000

pub fn main() {
  keep_git_inside_build()
  create_project_states()
  runner.new([
    all_flag_test.tests(),
    baseline_test.tests(),
    branch_run_test.tests(),
    changed_command_test.tests(),
    check_test.tests(),
    hook_command_test.tests(),
    report_test.tests(),
    round_trip_test.tests(),
    github_test.tests(),
    numbers_test.tests(),
    numbers_history_test.tests(),
    messages_test.tests(),
    checklist_test.tests(),
    guidance_test.tests(),
    cli_test.tests(),
    command_test.tests(),
    rule_api_examples_test.tests(),
    rule_examples_test.tests(),
    rule_fixes_test.tests(),
    tests_test.tests(),
    modules_test.tests(),
    docs_test.tests(),
    erlang_test.tests(),
    listed_verb_test.tests(),
    names_test.tests(),
    choice_settings_test.tests(),
    formats_test.tests(),
    code_test.tests(),
    discovery_test.tests(),
    doc_examples_test.tests(),
    doc_output_test.tests(),
    engine_test.tests(),
    explain_test.tests(),
    fix_choices_test.tests(),
    fix_texts_test.tests(),
    guide_contents_fix_test.tests(),
    echo_fix_test.tests(),
    example_fixes_test.tests(),
    section_order_fix_test.tests(),
    fix_command_test.tests(),
    fix_copies_test.tests(),
    fix_halves_test.tests(),
    fix_report_test.tests(),
    failure_message_test.tests(),
    exclude_pattern_test.tests(),
    imports_test.tests(),
    local_time_test.tests(),
    comment_lines_test.tests(),
    commit_guide_test.tests(),
    commit_rule_commits_test.tests(),
    secret_files_test.tests(),
    skipped_folders_test.tests(),
    text_span_finding_test.tests(),
    text_span_places_test.tests(),
    init_test.tests(),
    exceptions_test.tests(),
    commit_body_test.tests(),
    commit_template_test.tests(),
    commit_title_test.tests(),
    git_test.tests(),
    hidden_modules_test.tests(),
    modules_and_texts_test.tests(),
    no_hidden_code_test.tests(),
    no_internal_attribute_test.tests(),
    checklist_rules_test.tests(),
    input_test.tests(),
    position_test.tests(),
    named_types_test.tests(),
    types_test.tests(),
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
    config_flag_test.tests(),
    root_test.tests(),
    settings_test.tests(),
    valid_rules_test.tests(),
    snippets_test.tests(),
    standards_document_test.tests(),
    standards_test.tests(),
    text_rule_test.tests(),
    markdown_test.tests(),
    markdown_rules_test.tests(),
    text_exceptions_test.tests(),
    api_test.tests(),
    errors_test.tests(),
    types_run_test.tests(),
    types_check_test.tests(),
  ])
  |> add_suites_with_config(
    config: ParallelConfig(
      max_concurrency: 8,
      default_timeout_ms: hook_limit_milliseconds,
    ),
    suites: [hooks_test.tests()],
  )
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
