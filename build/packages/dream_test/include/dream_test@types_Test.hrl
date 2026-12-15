-record(test, {
    name :: binary(),
    tags :: list(binary()),
    kind :: dream_test@types:test_kind(),
    run :: dream_test@types:callback(any(), {ok, dream_test@types:assertion_result()} | {error, binary()}),
    timeout_ms :: gleam@option:option(integer()),
    source :: gleam@option:option(binary())
}).
