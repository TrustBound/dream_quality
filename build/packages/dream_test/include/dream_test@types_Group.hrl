-record(group, {
    name :: binary(),
    tags :: list(binary()),
    tests :: list(dream_test@types:node_(any()))
}).
