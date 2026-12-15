-record(offense, {
    path :: binary(),
    rule :: binary(),
    severity :: dream_standards@severity:severity(),
    span :: glance:span(),
    message :: binary()
}).
