-record(counts, {
    run :: integer(),
    passed :: integer(),
    failed :: integer(),
    skipped :: integer(),
    pending :: integer(),
    timed_out :: integer(),
    setup_failed :: integer(),
    teardown_failed :: integer(),
    setup_stopped :: integer(),
    duration_ms :: integer()
}).
