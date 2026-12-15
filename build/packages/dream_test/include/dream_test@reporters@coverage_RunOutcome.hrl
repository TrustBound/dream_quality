-record(run_outcome, {
    passed :: integer(),
    failed :: integer(),
    teardown_failed :: integer(),
    setup_stopped :: integer(),
    reporters_crashed :: integer(),
    no_tests_ran :: boolean(),
    exit_on_failure :: boolean()
}).
