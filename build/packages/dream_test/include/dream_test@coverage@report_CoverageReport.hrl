-record(coverage_report, {
    files :: list(dream_test@coverage@report:file_coverage()),
    excluded_files :: list(dream_test@coverage@report:excluded_file()),
    inexact_line_files :: list(binary())
}).
