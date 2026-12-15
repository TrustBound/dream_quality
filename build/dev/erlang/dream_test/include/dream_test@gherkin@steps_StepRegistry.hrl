-record(step_registry, {
    start :: dream_test@types:suite_context(any()),
    actions :: dream_test@gherkin@step_trie:step_trie(fun((any(), dream_test@gherkin@steps:step_context()) -> {ok, any()} | {error, binary()})),
    checks :: dream_test@gherkin@step_trie:step_trie(fun((any(), dream_test@gherkin@steps:step_context()) -> {ok, dream_test@types:assertion_result()} | {error, binary()})),
    errors_newest_first :: list(binary())
}).
