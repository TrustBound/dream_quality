-record(module_not_instrumented, {
    module_name :: binary(),
    source_path :: binary(),
    cause :: dream_test@coverage:instrument_cause(),
    raw :: binary()
}).
