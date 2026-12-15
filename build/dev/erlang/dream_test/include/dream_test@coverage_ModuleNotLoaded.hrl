-record(module_not_loaded, {
    module_name :: binary(),
    source_path :: binary(),
    cause :: dream_test@coverage:load_cause(),
    raw :: binary()
}).
