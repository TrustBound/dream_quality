-record(excluded_file, {
    source_path :: binary(),
    pattern :: binary(),
    reason :: gleam@option:option(binary())
}).
