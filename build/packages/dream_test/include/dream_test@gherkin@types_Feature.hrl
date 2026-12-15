-record(feature, {
    name :: binary(),
    source :: gleam@option:option(binary()),
    description :: gleam@option:option(binary()),
    tags :: list(binary()),
    background :: gleam@option:option(dream_test@gherkin@types:background()),
    scenarios :: list(dream_test@gherkin@types:scenario()),
    rules :: list(dream_test@gherkin@types:rule())
}).
