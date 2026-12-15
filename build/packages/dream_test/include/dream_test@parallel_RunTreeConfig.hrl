-record(run_tree_config, {
    config :: dream_test@parallel:parallel_config(),
    groups :: list(binary()),
    name :: binary(),
    tags :: list(binary()),
    tests :: list(dream_test@types:node_(any())),
    context :: dream_test@types:suite_context(any()),
    progress_reporter :: gleam@option:option(dream_test@reporters@progress:progress_reporter()),
    write :: fun((binary()) -> nil),
    total :: integer(),
    completed :: integer(),
    runner_before_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    runner_after_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    outer_setups :: list(dream_test@parallel:outer_setup())
}).
