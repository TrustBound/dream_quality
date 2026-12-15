-record(step, {
    keyword :: dream_test@gherkin@types:step_keyword(),
    text :: binary(),
    doc_string :: gleam@option:option(dream_test@gherkin@types:doc_string()),
    data_table :: gleam@option:option(dream_test@gherkin@types:data_table()),
    line :: gleam@option:option(integer())
}).
