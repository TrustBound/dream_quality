-record(setup_process, {
    pid :: gleam@erlang@process:pid_(),
    monitor :: gleam@erlang@process:monitor(),
    requests :: gleam@erlang@process:subject(dream_test@sandbox:setup_process_request(any(), any()))
}).
