-record(examples, {
    name :: binary(),
    description :: gleam@option:option(binary()),
    tags :: list(binary()),
    table :: gleam@option:option(dream_test@gherkin@types:examples_table())
}).
