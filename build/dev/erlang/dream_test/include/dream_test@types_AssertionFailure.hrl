-record(assertion_failure, {
    operator :: binary(),
    message :: binary(),
    payload :: gleam@option:option(dream_test@types:failure_payload())
}).
