-record(run_tree_parallel_with_reporter_result, {
    results :: list(dream_test@types:test_result()),
    hook_failures :: list(dream_test@types:hook_failure()),
    completed :: integer(),
    progress_reporter :: gleam@option:option(dream_test@reporters@progress:progress_reporter()),
    outer_setups :: list(dream_test@parallel:outer_setup())
}).
