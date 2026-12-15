-record(run_report, {
    tests :: list(dream_test@types:test_result()),
    hook_failures :: list(dream_test@types:hook_failure()),
    reporter_crashes :: list(dream_test@types:reporter_crash()),
    no_tests_allowed :: boolean()
}).
