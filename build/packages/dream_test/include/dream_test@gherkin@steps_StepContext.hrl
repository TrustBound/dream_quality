-record(step_context, {
    captures :: list(dream_test@gherkin@step_trie:captured_value()),
    table :: gleam@option:option(list(list(binary()))),
    doc_string :: gleam@option:option(binary()),
    scenario_id :: binary()
}).
