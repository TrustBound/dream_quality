-record(group, {
    name :: binary(),
    tags :: list(binary()),
    tests :: list(dream_test@gherkin@steps:suite_test(any()))
}).
