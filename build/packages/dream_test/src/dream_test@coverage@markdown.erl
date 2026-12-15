-module(dream_test@coverage@markdown).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([render/1]).
-moduledoc(~" Coverage as a Markdown table.

 The table is GitHub-flavoured Markdown. On GitHub Actions, write it to
 the job summary: pass the path in `$GITHUB_STEP_SUMMARY` to
 `coverage.markdown_path`. Call `render` yourself to get the text without
 a file, for example to post it as a pull request comment.

 ### Write the table to the job summary <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/markdown/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_job_summary(summary_path: String) -> CoverageConfig {
   coverage.new()
   |> coverage.markdown_path(summary_path)
 }
 ```

 ## Example output

 ```markdown
 ## Coverage

 | File | Lines | Cover | Missing | Excluded |
 | --- | ---: | ---: | --- | --- |
 | src/app/cart.gleam | 18/20 | 90.0% | 12-13 | 40-44 (debug only) |
 | src/app/generated/db.gleam |  |  |  | excluded: matches src/app/generated/\\*\\* |
 | Total | 18/20 | 90.0% |  |  |

 Excluded: 1 file, 5 lines in 1 file
 ```

 Every file is listed, sorted by path. The table options of the coverage
 table (`sort_by_coverage`, `hide_complete`, `color`) do not change it.
 Text in a cell has its Markdown characters escaped with `\\`, so a `|` or
 a `*` in a path or a reason shows as written.

 ## Import Style

 ### Import the Markdown module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/markdown/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/markdown
 import dream_test/coverage/report

 pub fn empty_table() -> String {
   markdown.render(report.new([]))
 }
 ```").

-spec excluded_summary(dream_test@coverage@report:coverage_report()) -> binary().
excluded_summary(Coverage_report) ->
    case dream_test@coverage@format:excluded_summary(Coverage_report) of
        {some, Summary} ->
            <<<<"\n"/utf8, Summary/binary>>/binary, "\n"/utf8>>;

        none ->
            ~""
    end.

-spec escape_character(binary(), binary()) -> binary().
escape_character(Text, Character) ->
    gleam@string:replace(Text, Character, <<"\\"/utf8, Character/binary>>).

-spec escape(binary()) -> binary().
-doc(~" Put a `\\` before each character that Markdown or a table cell gives a
 meaning to. The backslash goes first, so it is not escaped twice.").
escape(Text) ->
    gleam@list:fold([~"\\", ~"|", ~"*", ~"_", ~"`", ~"[", ~"]", ~"<", ~">", ~"#", ~"~"], Text, fun escape_character/2).

-spec row(list(binary())) -> binary().
row(Cells) ->
    <<<<"| "/utf8, (gleam@string:join(gleam@list:map(Cells, fun escape/1), ~" | "))/binary>>/binary, " |\n"/utf8>>.

-spec excluded_file_row(dream_test@coverage@report:excluded_file()) -> binary().
excluded_file_row(File) ->
    row([dream_test@coverage@report:excluded_source_path(File), ~"", ~"", ~"", dream_test@coverage@format:excluded_file(File)]).

-spec file_row(dream_test@coverage@report:file_coverage()) -> binary().
file_row(File) ->
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    row([dream_test@coverage@report:source_path(File), dream_test@coverage@format:line_counts(Hit, Total), dream_test@coverage@format:percent(Hit, Total), gleam@string:join(dream_test@coverage@format:missed_lines(File), ~", "), gleam@string:join(gleam@list:map(dream_test@coverage@report:ignored_ranges(File), fun dream_test@coverage@format:ignored_range/1), ~", ")]).

-spec render(dream_test@coverage@report:coverage_report()) -> binary().
-doc(~" Render a coverage report as a Markdown table.

 ## Parameters

 - `report`: the report to render

 ## Returns

 A `## Coverage` heading, the table, and an `Excluded:` line when the
 report left files or lines out. The text ends with a newline.

 ## Example

 ### Render a report as a Markdown table <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/markdown/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/markdown
 import dream_test/coverage/report.{LineCoverage}

 pub fn half_covered_table() -> String {
   report.new([
     report.file(\"src/a.gleam\", [
       LineCoverage(line: 1, calls: 1),
       LineCoverage(line: 2, calls: 0),
     ]),
   ])
   |> markdown.render()
   // -> \"## Coverage\\n\\n| File | Lines | Cover | Missing | Excluded |\\n| --- | ---: | ---: | --- | --- |\\n| src/a.gleam | 1/2 | 50.0% | 2 |  |\\n| Total | 1/2 | 50.0% |  |  |\\n\"
 }
 ```").
render(Coverage_report) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Coverage_report),
    Total = dream_test@coverage@report:total_executable_line_count(Coverage_report),
    erlang:list_to_binary([~"## Coverage\n\n", ~"| File | Lines | Cover | Missing | Excluded |\n", ~"| --- | ---: | ---: | --- | --- |\n", erlang:list_to_binary(gleam@list:map(dream_test@coverage@report:files(Coverage_report), fun file_row/1)), erlang:list_to_binary(gleam@list:map(dream_test@coverage@report:excluded_files(Coverage_report), fun excluded_file_row/1)), row([~"Total", dream_test@coverage@format:line_counts(Hit, Total), dream_test@coverage@format:percent(Hit, Total), ~"", ~""]), excluded_summary(Coverage_report)]).

