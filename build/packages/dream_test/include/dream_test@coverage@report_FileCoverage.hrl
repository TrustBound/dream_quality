-record(file_coverage, {
    source_path :: binary(),
    lines :: list(dream_test@coverage@report:line_coverage()),
    ignored_ranges :: list(dream_test@coverage@report:ignored_range())
}).
