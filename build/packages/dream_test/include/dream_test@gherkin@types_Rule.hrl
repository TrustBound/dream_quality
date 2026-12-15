-record(rule, {
    name :: binary(),
    description :: gleam@option:option(binary()),
    tags :: list(binary()),
    background :: gleam@option:option(dream_test@gherkin@types:background()),
    scenarios :: list(dream_test@gherkin@types:scenario())
}).
