-record(setup_running, {
    setup :: dream_test@types:setup_hook(),
    path :: list(binary()),
    check_setup_process :: fun(() -> {ok, nil} | {error, binary()})
}).
