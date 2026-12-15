-record(rule, {
    name :: binary(),
    department :: binary(),
    description :: binary(),
    standards_url :: binary(),
    default_severity :: dream_standards@severity:severity(),
    check :: fun((dream_standards:module_snapshot()) -> list(dream_standards:finding()))
}).
