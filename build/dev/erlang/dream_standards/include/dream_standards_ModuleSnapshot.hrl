-record(module_snapshot, {
    path :: binary(),
    name :: binary(),
    kind :: dream_standards:module_kind(),
    source :: binary(),
    ast :: glance:module_()
}).
