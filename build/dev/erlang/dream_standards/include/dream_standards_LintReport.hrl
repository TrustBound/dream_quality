-record(lint_report, {
    source :: binary(),
    offenses :: list(dream_standards:offense())
}).
