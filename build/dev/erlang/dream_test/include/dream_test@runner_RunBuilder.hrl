-record(run_builder, {
    suite_runs :: list(dream_test@runner:suite_run()),
    config :: dream_test@parallel:parallel_config(),
    test_filter :: gleam@option:option(fun((dream_test@types:test_info()) -> boolean())),
    arguments :: gleam@option:option(list(binary())),
    should_exit_on_failure :: boolean(),
    no_tests_allowed :: boolean(),
    progress_reporter :: gleam@option:option(dream_test@reporters@progress:progress_reporter()),
    results_reporters :: list(dream_test@reporters@types:results_reporter()),
    output :: gleam@option:option(dream_test@runner:output()),
    coverage :: dream_test@runner:coverage_request(),
    runner_before_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    runner_after_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    runner_before_each_suite :: list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})),
    runner_after_each_suite :: list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})),
    runner_before_all_suites :: list(fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()})),
    runner_after_all_suites :: list(fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()}))
}).
