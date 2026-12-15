-record(retry, {
    message :: binary(),
    cause :: any(),
    after_seconds :: gleam@option:option(integer())
}).
