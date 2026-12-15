-record(run_input, {
    config :: dream_test@parallel:parallel_config(),
    keep :: gleam@option:option(fun((dream_test@types:test_info()) -> boolean())),
    progress_reporter :: gleam@option:option(dream_test@reporters@progress:progress_reporter()),
    write :: fun((binary()) -> nil),
    total :: integer(),
    completed :: integer(),
    before_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    after_each_test :: list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})),
    outer_setups :: list(dream_test@parallel:outer_setup())
}).
