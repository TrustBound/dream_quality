-record(test_info, {
    name :: binary(),
    groups :: list(binary()),
    tags :: list(binary()),
    kind :: dream_test@types:test_kind(),
    source :: gleam@option:option(binary())
}).
