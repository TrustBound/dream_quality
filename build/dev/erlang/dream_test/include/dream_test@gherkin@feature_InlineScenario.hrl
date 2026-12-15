-record(inline_scenario, {
    name :: binary(),
    steps :: list(dream_test@gherkin@feature:inline_step()),
    tags :: list(binary())
}).
