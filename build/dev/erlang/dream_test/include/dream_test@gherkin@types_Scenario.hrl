-record(scenario, {
    keyword :: dream_test@gherkin@types:scenario_keyword(),
    name :: binary(),
    description :: gleam@option:option(binary()),
    tags :: list(binary()),
    steps :: list(dream_test@gherkin@types:step()),
    examples :: list(dream_test@gherkin@types:examples())
}).
