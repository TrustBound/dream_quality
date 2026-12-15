-record(step_trie_node, {
    handlers :: gleam@dict:dict(dream_test@gherkin@types:step_phase(), any()),
    literal_children :: gleam@dict:dict(binary(), dream_test@gherkin@step_trie:step_trie_node(any())),
    pattern_children :: list({list(dream_test@gherkin@step_trie:step_segment()), dream_test@gherkin@step_trie:step_trie_node(any())})
}).
