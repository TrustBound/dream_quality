-record(suite_info, {
    name :: binary(),
    tests :: list(dream_test@types:test_info()),
    source :: gleam@option:option(binary())
}).
