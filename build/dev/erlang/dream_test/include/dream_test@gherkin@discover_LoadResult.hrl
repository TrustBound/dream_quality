-record(load_result, {
    features :: list(dream_test@gherkin@types:feature()),
    errors :: list(dream_test@gherkin@parser:feature_file_error())
}).
