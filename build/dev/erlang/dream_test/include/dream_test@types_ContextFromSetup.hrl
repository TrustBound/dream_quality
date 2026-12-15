-record(context_from_setup, {
    setup :: fun(() -> {ok, any()} | {error, binary()}),
    teardown :: fun((any()) -> {ok, nil} | {error, binary()})
}).
