-record(run_finished_progress, {
    completed :: integer(),
    total :: integer(),
    teardown_failed :: integer(),
    setup_stopped :: integer()
}).
