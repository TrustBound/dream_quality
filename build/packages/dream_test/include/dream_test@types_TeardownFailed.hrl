-record(teardown_failed, {
    hook :: dream_test@types:teardown_hook(),
    path :: list(binary()),
    message :: binary()
}).
