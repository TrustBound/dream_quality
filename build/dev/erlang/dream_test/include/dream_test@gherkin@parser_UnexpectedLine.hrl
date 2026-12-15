-record(unexpected_line, {
    text :: binary(),
    expected :: list(dream_test@gherkin@parser:token_kind())
}).
