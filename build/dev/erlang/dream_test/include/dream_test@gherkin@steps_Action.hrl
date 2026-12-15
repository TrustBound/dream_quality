-record(action, {
    run :: fun((any(), dream_test@gherkin@steps:step_context()) -> {ok, any()} | {error, binary()})
}).
