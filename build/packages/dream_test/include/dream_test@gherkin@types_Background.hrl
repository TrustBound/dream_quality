-record(background, {
    name :: binary(),
    description :: gleam@option:option(binary()),
    steps :: list(dream_test@gherkin@types:step())
}).
