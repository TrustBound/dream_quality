//// The test entrypoint: every suite, the progress and BDD reporters, and
//// the coverage gate that fails the run below 100% line coverage of src.

import dream_quality/banned_calls_test
import dream_quality/banned_first_words_test
import dream_quality/banned_words_test
import dream_quality/bool_fields_test
import dream_quality/cli_test
import dream_quality/client_place_test
import dream_quality/constant_doc_test
import dream_quality/constructor_doc_test
import dream_quality/discovery_test
import dream_quality/doc_examples_test
import dream_quality/doc_output_test
import dream_quality/engine_test
import dream_quality/exclude_pattern_test
import dream_quality/explain_test
import dream_quality/failure_message_test
import dream_quality/few_paths_test
import dream_quality/file_lines_test
import dream_quality/fix_command_test
import dream_quality/forbidden_imports_test
import dream_quality/function_doc_test
import dream_quality/function_example_test
import dream_quality/function_lines_test
import dream_quality/imports_test
import dream_quality/init_test
import dream_quality/input_test
import dream_quality/internal_folders_test
import dream_quality/module_doc_test
import dream_quality/name_words_test
import dream_quality/no_anonymous_logic_test
import dream_quality/no_assert_test
import dream_quality/no_compared_bool_test
import dream_quality/no_copied_function_test
import dream_quality/no_echo_test
import dream_quality/no_error_discard_test
import dream_quality/no_fixed_option_test
import dream_quality/no_fixed_text_test
import dream_quality/no_get_from_storage_test
import dream_quality/no_hidden_unused_parameter_test
import dream_quality/no_kept_capture_test
import dream_quality/no_let_assert_test
import dream_quality/no_lost_assertion_test
import dream_quality/no_module_and_folder_test
import dream_quality/no_module_prefix_test
import dream_quality/no_needless_qualification_test
import dream_quality/no_nested_case_test
import dream_quality/no_paired_options_test
import dream_quality/no_panic_test
import dream_quality/no_property_without_get_test
import dream_quality/no_todo_test
import dream_quality/nolint_test
import dream_quality/one_matcher_per_file_test
import dream_quality/order_in_file_test
import dream_quality/position_test
import dream_quality/reporters_test
import dream_quality/root_test
import dream_quality/rule_api_test
import dream_quality/rule_examples_test
import dream_quality/rule_fixes_test
import dream_quality/rule_package_test
import dream_quality/run_promises_test
import dream_quality/sample_parity_test
import dream_quality/sample_test
import dream_quality/sarif_test
import dream_quality/settings_test
import dream_quality/snippets_test
import dream_quality/test_file_for_module_test
import dream_quality/text_rule_test
import dream_quality/type_doc_test
import dream_test/coverage.{
  exclude_with_reason, json_path, minimum_percent, show_missing,
}
import dream_test/reporters/bdd
import dream_test/reporters/progress
import dream_test/runner.{
  default_timeout_ms, exit_on_failure, progress_reporter, results_reporters, run,
}
import team/long_function_name_test

pub fn main() {
  runner.new([
    cli_test.tests(),
    rule_examples_test.tests(),
    rule_fixes_test.tests(),
    test_file_for_module_test.tests(),
    one_matcher_per_file_test.tests(),
    no_compared_bool_test.tests(),
    no_lost_assertion_test.tests(),
    forbidden_imports_test.tests(),
    no_needless_qualification_test.tests(),
    internal_folders_test.tests(),
    no_module_and_folder_test.tests(),
    order_in_file_test.tests(),
    function_example_test.tests(),
    constant_doc_test.tests(),
    constructor_doc_test.tests(),
    type_doc_test.tests(),
    function_doc_test.tests(),
    module_doc_test.tests(),
    name_words_test.tests(),
    no_get_from_storage_test.tests(),
    banned_first_words_test.tests(),
    banned_words_test.tests(),
    no_property_without_get_test.tests(),
    client_place_test.tests(),
    no_fixed_text_test.tests(),
    no_fixed_option_test.tests(),
    no_paired_options_test.tests(),
    bool_fields_test.tests(),
    no_copied_function_test.tests(),
    banned_calls_test.tests(),
    file_lines_test.tests(),
    function_lines_test.tests(),
    few_paths_test.tests(),
    no_hidden_unused_parameter_test.tests(),
    no_kept_capture_test.tests(),
    no_anonymous_logic_test.tests(),
    no_assert_test.tests(),
    no_let_assert_test.tests(),
    no_echo_test.tests(),
    no_todo_test.tests(),
    no_panic_test.tests(),
    discovery_test.tests(),
    doc_examples_test.tests(),
    doc_output_test.tests(),
    engine_test.tests(),
    explain_test.tests(),
    fix_command_test.tests(),
    failure_message_test.tests(),
    exclude_pattern_test.tests(),
    imports_test.tests(),
    init_test.tests(),
    no_error_discard_test.tests(),
    no_module_prefix_test.tests(),
    nolint_test.tests(),
    input_test.tests(),
    no_nested_case_test.tests(),
    position_test.tests(),
    rule_api_test.tests(),
    rule_package_test.tests(),
    run_promises_test.tests(),
    sample_parity_test.tests(),
    long_function_name_test.tests(),
    sample_test.tests(),
    sarif_test.tests(),
    reporters_test.tests(),
    root_test.tests(),
    settings_test.tests(),
    snippets_test.tests(),
    text_rule_test.tests(),
  ])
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
