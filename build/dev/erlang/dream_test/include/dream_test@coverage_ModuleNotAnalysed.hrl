-record(module_not_analysed, {
    module_name :: binary(),
    source_path :: binary(),
    cause :: dream_test@coverage:analysis_cause(),
    raw :: binary()
}).
