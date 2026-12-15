-record(coverage_config, {
    source_directory :: binary(),
    lcov_path :: gleam@option:option(binary()),
    show_missing :: boolean(),
    minimum_percent :: gleam@option:option(float()),
    minimum_percent_per_file :: gleam@option:option(float()),
    merge_lcov_patterns :: list(binary()),
    exclude_patterns :: list(dream_test@coverage:exclude_pattern()),
    show_excluded :: boolean(),
    require_exclusion_reasons :: boolean(),
    color :: boolean(),
    sort_by_coverage :: boolean(),
    hide_complete :: boolean(),
    json_path :: gleam@option:option(binary()),
    cobertura_path :: gleam@option:option(binary()),
    markdown_path :: gleam@option:option(binary()),
    html_path :: gleam@option:option(binary()),
    html_file :: gleam@option:option(binary())
}).
