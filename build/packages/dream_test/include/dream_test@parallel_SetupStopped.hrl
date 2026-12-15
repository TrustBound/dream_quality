-record(setup_stopped, {
    setup :: dream_test@types:setup_hook(),
    path :: list(binary()),
    reason :: binary(),
    not_run :: list(list(binary()))
}).
