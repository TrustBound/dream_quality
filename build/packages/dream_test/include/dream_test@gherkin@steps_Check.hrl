-record(check, {
    run :: fun((any(), dream_test@gherkin@steps:step_context()) -> {ok, dream_test@types:assertion_result()} | {error, binary()})
}).
