-module(dream_test@coverage@json_summary).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([options/0, minimum_percent/2, minimum_percent_per_file/2, render/2]).
-export_type([options/0]).
-moduledoc(~" Coverage as a JSON summary.

 `coverage.json_path` writes this summary to a file when coverage
 finishes. Call `render` yourself to get the text without a file, for
 example to send it to another service.

 ### Write the JSON summary to a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_json_summary() -> CoverageConfig {
   coverage.new()
   |> coverage.json_path(\"build/coverage/coverage.json\")
 }
 ```

 ## Schema

 The keys are always in this order. A new key is only added at the end of
 an object, and `version` changes when a key changes meaning. This is the
 summary of a run that measures `src/app`, with two files excluded:

 ### A JSON summary <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/guide_coverage_json.txt\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 {\"version\":1,\"files\":[{\"path\":\"src/app/cart.gleam\",\"lines_hit\":3,\"lines_total\":3,\"percent\":100.0,\"missing\":[],\"ignored\":[]}],\"excluded_files\":[{\"path\":\"src/app/generated/db.gleam\",\"pattern\":\"src/app/generated/**\",\"reason\":\"generated code\"},{\"path\":\"src/app/internal/debug.gleam\",\"pattern\":\"src/app/internal/**\",\"reason\":\"debug helpers\"}],\"total\":{\"lines_hit\":3,\"lines_total\":3,\"percent\":100.0},\"minimum_percent\":90.0,\"minimum_percent_per_file\":null}
 ```

 - `version`: the schema version, `1`.
 - `files`: one object for each measured file, sorted by path: `path`
   (relative to the project root), `lines_hit` (executable lines that
   ran), `lines_total` (executable lines), `percent` (rounded down;
   `null` with no lines), `missing` (ranges such as
   `{\"first\": 12, \"last\": 13}`) and `ignored` (ranges with a `reason`).
 - `excluded_files`: `path`, the `pattern` that matched, and the
   `reason`, or `null` when there is no reason.
 - `total`: `lines_hit`, `lines_total` and `percent` of all files.
 - `minimum_percent` and `minimum_percent_per_file`: `null` when no
   minimum is set.

 `minimum_percent` comes from `coverage.minimum_percent` and
 `minimum_percent_per_file` from `coverage.minimum_percent_per_file`.

 Files are sorted by path. Excluded files and ignored lines are never
 counted in `lines_hit` or `lines_total`.

 ## Import Style

 ### Import the JSON summary module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/json_summary

 pub fn eighty_percent_minimum() -> json_summary.Options {
   json_summary.options()
   |> json_summary.minimum_percent(80.0)
 }
 ```").

-opaque options() :: {options, gleam@option:option(float()), gleam@option:option(float())}.

-spec options() -> options().
-doc(~" Options with no values set: both minimums render as `null`.

 ## Returns

 The options with no minimum and no per-file minimum.

 ## Example

 ### Render with no minimums <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/options.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/json_summary
 import dream_test/coverage/report.{type CoverageReport}

 pub fn render_without_minimums(coverage_report: CoverageReport) -> String {
   json_summary.render(report: coverage_report, options: json_summary.options())
 }
 ```").
options() ->
    {options, none, none}.

-spec minimum_percent(options(), float()) -> options().
-doc(~" Set the minimum for the whole run, rendered as `minimum_percent`.

 ## Parameters

 - `options`: the options to change
 - `percent`: the minimum, as given to `coverage.minimum_percent`

 ## Returns

 The updated options.

 ## Example

 ### Set a minimum total percent <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/minimum_percent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/json_summary.{type Options}

 pub fn total_minimum_of_eighty() -> Options {
   json_summary.options()
   |> json_summary.minimum_percent(80.0)
 }
 ```").
minimum_percent(Options, Percent) ->
    {options, {some, Percent}, erlang:element(3, Options)}.

-spec minimum_percent_per_file(options(), float()) -> options().
-doc(~" Set the minimum for each file, rendered as `minimum_percent_per_file`.

 ## Parameters

 - `options`: the options to change
 - `percent`: the minimum, as given to `coverage.minimum_percent_per_file`

 ## Returns

 The updated options.

 ## Example

 ### Set a minimum percent for each file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/minimum_percent_per_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/json_summary.{type Options}

 pub fn file_minimum_of_fifty() -> Options {
   json_summary.options()
   |> json_summary.minimum_percent_per_file(50.0)
 }
 ```").
minimum_percent_per_file(Options, Percent) ->
    {options, erlang:element(2, Options), {some, Percent}}.

-spec append_newline(binary()) -> binary().
append_newline(Text) ->
    <<Text/binary, "\n"/utf8>>.

-spec percent_json(integer(), integer()) -> gleam@json:json().
-doc(~" One decimal place, rounded down like the table, so `100.0` means every
 line ran. No executable lines gives `null`.").
percent_json(Hit, Total) ->
    case Total of
        0 ->
            gleam@json:null();

        _ ->
            gleam@json:float(erlang:float(case Total of
                0 ->
                    0;

                _value ->
                    (Hit * 1000) div _value
            end) / 10.0)
    end.

-spec counts_json(integer(), integer()) -> gleam@json:json().
counts_json(Hit, Total) ->
    gleam@json:object([{~"lines_hit", gleam@json:int(Hit)}, {~"lines_total", gleam@json:int(Total)}, {~"percent", percent_json(Hit, Total)}]).

-spec excluded_file_json(dream_test@coverage@report:excluded_file()) -> gleam@json:json().
excluded_file_json(File) ->
    gleam@json:object([{~"path", gleam@json:string(dream_test@coverage@report:excluded_source_path(File))}, {~"pattern", gleam@json:string(dream_test@coverage@report:excluded_pattern(File))}, {~"reason", gleam@json:nullable(dream_test@coverage@report:excluded_reason(File), fun gleam@json:string/1)}]).

-spec ignored_range_json(dream_test@coverage@report:ignored_range()) -> gleam@json:json().
ignored_range_json(Range) ->
    gleam@json:object([{~"first", gleam@json:int(dream_test@coverage@report:ignored_first_line(Range))}, {~"last", gleam@json:int(dream_test@coverage@report:ignored_last_line(Range))}, {~"reason", gleam@json:nullable(dream_test@coverage@report:ignored_reason(Range), fun gleam@json:string/1)}]).

-spec missed_range_json({integer(), integer()}) -> gleam@json:json().
missed_range_json(Range) ->
    gleam@json:object([{~"first", gleam@json:int(erlang:element(1, Range))}, {~"last", gleam@json:int(erlang:element(2, Range))}]).

-spec file_json(dream_test@coverage@report:file_coverage()) -> gleam@json:json().
file_json(File) ->
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    gleam@json:object([{~"path", gleam@json:string(dream_test@coverage@report:source_path(File))}, {~"lines_hit", gleam@json:int(Hit)}, {~"lines_total", gleam@json:int(Total)}, {~"percent", percent_json(Hit, Total)}, {~"missing", gleam@json:array(dream_test@coverage@report:missed_ranges(File), fun missed_range_json/1)}, {~"ignored", gleam@json:array(dream_test@coverage@report:ignored_ranges(File), fun ignored_range_json/1)}]).

-spec render(dream_test@coverage@report:coverage_report(), options()) -> binary().
-doc(~" Render a coverage report as a JSON summary.

 ## Parameters

 - `report`: the report to render
 - `options`: the minimums to write next to the report, from
   `json_summary.options`

 ## Returns

 One line of JSON in the schema above, with a newline at the end.

 ## Example

 ### Render a report as JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_summary/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/json_summary
 import dream_test/coverage/report.{LineCoverage}

 pub fn half_covered_json() -> String {
   report.new([
     report.file(\"src/a.gleam\", [
       LineCoverage(line: 1, calls: 1),
       LineCoverage(line: 2, calls: 0),
     ]),
   ])
   |> json_summary.render(options: json_summary.options())
   // -> \"{\\\"version\\\":1,\\\"files\\\":[{\\\"path\\\":\\\"src/a.gleam\\\",\\\"lines_hit\\\":1,\\\"lines_total\\\":2,\\\"percent\\\":50.0,\\\"missing\\\":[{\\\"first\\\":2,\\\"last\\\":2}],\\\"ignored\\\":[]}],\\\"excluded_files\\\":[],\\\"total\\\":{\\\"lines_hit\\\":1,\\\"lines_total\\\":2,\\\"percent\\\":50.0},\\\"minimum_percent\\\":null,\\\"minimum_percent_per_file\\\":null}\\n\"
 }
 ```").
render(Coverage_report, Options) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Coverage_report),
    Total = dream_test@coverage@report:total_executable_line_count(Coverage_report),
    _pipe = gleam@json:object([{~"version", gleam@json:int(1)}, {~"files", gleam@json:array(dream_test@coverage@report:files(Coverage_report), fun file_json/1)}, {~"excluded_files", gleam@json:array(dream_test@coverage@report:excluded_files(Coverage_report), fun excluded_file_json/1)}, {~"total", counts_json(Hit, Total)}, {~"minimum_percent", gleam@json:nullable(erlang:element(2, Options), fun gleam@json:float/1)}, {~"minimum_percent_per_file", gleam@json:nullable(erlang:element(3, Options), fun gleam@json:float/1)}]),
    _pipe@1 = gleam@json:to_string(_pipe),
    append_newline(_pipe@1).

