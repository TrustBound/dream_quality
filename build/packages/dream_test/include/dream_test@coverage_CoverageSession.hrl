-record(coverage_session, {
    config :: dream_test@coverage:coverage_config(),
    measurement :: dream_test@coverage:measurement(),
    modules :: list(dream_test@coverage:covered_module()),
    excluded_files :: list(dream_test@coverage@report:excluded_file()),
    source_marks :: gleam@dict:dict(binary(), dream_test@coverage:file_marks()),
    inexact_line_files :: list(binary())
}).
