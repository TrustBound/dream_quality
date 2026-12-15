-record(test_result, {
    name :: binary(),
    groups :: list(binary()),
    status :: dream_test@types:status(),
    duration_ms :: integer(),
    tags :: list(binary()),
    failures :: list(dream_test@types:assertion_failure()),
    kind :: dream_test@types:test_kind()
}).
