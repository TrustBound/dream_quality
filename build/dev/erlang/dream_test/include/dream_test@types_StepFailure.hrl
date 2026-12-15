-record(step_failure, {
    keyword :: binary(),
    text :: binary(),
    file :: gleam@option:option(binary()),
    line :: gleam@option:option(integer()),
    cause :: gleam@option:option(dream_test@types:failure_payload())
}).
