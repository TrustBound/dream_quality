-module(dream_test@reporters@coverage).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([render/2, render_failure/2]).
-export_type([run_outcome/0, coverage_row/0, measured/0, columns/0, cell_color/0, column_widths/0, cells/0, exit_reason/0, error_message/0, output_file/0]).
-moduledoc(~" Coverage table reporter.

 Renders a `dream_test/coverage/report.CoverageReport` as a plain-text
 table: one row per source file with lines hit, executable lines and
 percent, then a total row. `render_failure` renders a `CoverageError` as a
 `Coverage failed` block that says what failed, why, and what to do.

 `runner.coverage` calls both for you. Call them yourself when you run
 coverage with `coverage.start` and `coverage.finish`, for example from
 another test runner.

 ### Measure coverage around your own test run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/coverage/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageError}
 import dream_test/reporters/coverage as coverage_reporter
 import gleam/io
 import gleam/result

 pub fn print_coverage_table(
   run_my_tests: fn() -> Nil,
 ) -> Result(Nil, CoverageError) {
   let config = coverage.new()
   use session <- result.try(coverage.start(config))
   run_my_tests()
   use coverage_report <- result.map(coverage.finish(session))
   io.print(coverage_reporter.render(report: coverage_report, config: config))
 }
 ```

 ## Example output

 ### A coverage table <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_with_empty_file.txt#L1-L6\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 Coverage
 File                 Lines  Cover
 src/app/cart.gleam   18/20  90.0%
 src/app/types.gleam  0/0    -
 Total                18/20  90.0%
 LCOV: build/coverage/lcov.info
 ```

 With `coverage.show_missing()`, a `Missing` column lists the lines that
 did not run, as ranges:

 ### The Missing column <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_missing.txt#L2-L3\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 File                Lines  Cover  Missing
 src/app/cart.gleam  18/20  90.0%  12-13
 ```

 When a pattern excludes a file or a marker ignores a line, an `Excluded:`
 line after the total counts them. With `coverage.show_excluded()`, an
 `Excluded` column lists the ignored lines with their reasons, and a row
 names each excluded file with its pattern and reason:

 ### The Excluded column <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_excluded.txt#L2-L6\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 File                        Lines  Cover  Excluded
 src/app/cart.gleam          18/20  90.0%  40-44 (debug only), 71
 src/app/generated/db.gleam  excluded: matches src/app/generated/** (generated code)
 Total                       18/20  90.0%
 Excluded: 1 file, 6 lines in 1 file
 ```

 `coverage.sort_by_coverage()` lists the lowest coverage first.
 `coverage.hide_complete()` leaves out the files where every line ran and
 says how many it left out:

 ### The table with the complete files hidden <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_hidden.txt#L2-L5\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 File                Lines  Cover
 src/app/cart.gleam  18/20  90.0%
 Total               58/60  96.6%
 Hidden: 2 files at 100.0%
 ```

 `coverage.color()` prints the `Cover` cell green at `100.0%`, red below
 `coverage.minimum_percent` and yellow in between, and the `Missing`
 column red. With no minimum, or an invalid one, the `Cover` cell is
 yellow from `50.0%` and red below `50.0%`.

 When a Gleam version before 1.19 built a measured file, a warning after
 the table names the file, because its line numbers may be off. The
 warning does not fail the run:

 ### The warning about line numbers <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_inexact_lines.txt#L7-L10\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 Warning: coverage line numbers may be off in files that a Gleam version before 1.19 built:
   src/app/cart.gleam
   Reason: before 1.19, Gleam maps only the first line of each function to its source line, so other lines in a function can show the wrong number in the Missing column, the LCOV file and coverage:ignore markers.
   Fix: build and test with Gleam 1.19 or later (`gleam --version` shows the version).
 ```

 When coverage fails, `render_failure` prints a `Coverage failed` block
 instead. The runner writes it to the error output.

 Percentages round down, so a file shows `100.0%` only when every line ran.
 A file with no executable lines shows `-`.").

-type run_outcome() :: {run_outcome, integer(), integer(), integer(), integer(), integer(), boolean(), boolean()}.

-type coverage_row() :: {counts_row, measured(), binary(), binary(), binary(), list(binary()), list(binary())} | {excluded_file_row, binary(), binary()}.

-type measured() :: not_measured | {measured_file, dream_test@coverage@report:coverage_report()} | {measured_total, dream_test@coverage@report:coverage_report()}.

-type columns() :: {columns, boolean(), boolean(), boolean(), dream_test@coverage:coverage_config()}.

-type cell_color() :: plain | red | yellow | green.

-type column_widths() :: {column_widths, integer(), integer(), integer(), integer()}.

-type cells() :: {cells, list(binary()), integer(), cell_color()}.

-type exit_reason() :: {exit_reason, binary(), binary()}.

-type error_message() :: {error_message, binary(), binary(), binary()}.

-type output_file() :: {output_file, binary(), binary(), binary()}.

-spec indent_line(binary()) -> binary().
indent_line(Line) ->
    <<<<"  "/utf8, Line/binary>>/binary, "\n"/utf8>>.

-spec render_inexact_line_warning(list(binary())) -> binary().
-doc(~" The warning for files that a Gleam version before 1.19 built. It is not a
 failure: the counts are right, only line numbers can be off.").
render_inexact_line_warning(Source_paths) ->
    case Source_paths of
        [] ->
            ~"";

        _ ->
            <<<<<<"\nWarning: coverage line numbers may be off in files that a Gleam version before 1.19 built:\n"/utf8, (erlang:list_to_binary(gleam@list:map(Source_paths, fun indent_line/1)))/binary>>/binary, "  Reason: before 1.19, Gleam maps only the first line of each function to its source line, so other lines in a function can show the wrong number in the Missing column, the LCOV file and coverage:ignore markers.\n"/utf8>>/binary, "  Fix: build and test with Gleam 1.19 or later (`gleam --version` shows the version).\n"/utf8>>
    end.

-spec render_lcov_line(gleam@option:option(binary())) -> binary().
render_lcov_line(Lcov_path) ->
    case Lcov_path of
        none ->
            ~"";

        {some, Path} ->
            <<<<"LCOV: "/utf8, Path/binary>>/binary, "\n"/utf8>>
    end.

-spec render_hidden_summary(integer()) -> binary().
-doc(~" `Hidden: 2 files at 100.0%`, or nothing when no file was hidden.").
render_hidden_summary(Hidden_count) ->
    case Hidden_count of
        0 ->
            ~"";

        _ ->
            <<<<"Hidden: "/utf8, (dream_test@coverage@format:file_count(Hidden_count))/binary>>/binary, " at 100.0%\n"/utf8>>
    end.

-spec render_excluded_summary(dream_test@coverage@report:coverage_report()) -> binary().
-doc(~" `Excluded: 1 file, 6 lines in 1 file`, or nothing when nothing is
 excluded.").
render_excluded_summary(Coverage_report) ->
    case dream_test@coverage@format:excluded_summary(Coverage_report) of
        {some, Summary} ->
            <<Summary/binary, "\n"/utf8>>;

        none ->
            ~""
    end.

-spec optional_cells(boolean(), list(binary()), integer(), cell_color()) -> list(cells()).
optional_cells(Shown, Lines, Width, Color) ->
    case Shown of
        true ->
            [{cells, Lines, Width, Color}];

        false ->
            []
    end.

-spec missing_color(columns(), measured()) -> cell_color().
-doc(~" The lines that did not run are red. The header stays plain.").
missing_color(Columns, Measured) ->
    case {erlang:element(4, Columns), Measured} of
        {true, {measured_file, _}} ->
            red;

        {true, {measured_total, _}} ->
            red;

        {_, _} ->
            plain
    end.

-spec total_minimum_check(dream_test@coverage:coverage_config(), dream_test@coverage@report:coverage_report()) -> gleam@option:option({ok, nil} | {error, dream_test@coverage:coverage_error()}).
total_minimum_check(Config, Measured_report) ->
    case dream_test@coverage:minimum(Config) of
        {some, _} ->
            {some, dream_test@coverage:check_minimum(Config, Measured_report)};

        none ->
            none
    end.

-spec fixed_rule_color(integer(), integer()) -> cell_color().
-doc(~" Yellow at 50% or above, red below 50%. The comparison is exact.").
fixed_rule_color(Hit, Total) ->
    case (Hit * 2) >= Total of
        true ->
            yellow;

        false ->
            red
    end.

-spec incomplete_color(gleam@option:option({ok, nil} | {error, dream_test@coverage:coverage_error()}), integer(), integer()) -> cell_color().
-doc(~" With a valid minimum, `coverage.check_minimum` decides \"below the
 minimum\", so the colour matches the minimum check exactly: red below it,
 yellow at it or above. With no minimum, or an invalid one (the runner
 reports that as its own failure), the fixed rule decides.").
incomplete_color(Check, Hit, Total) ->
    case Check of
        {some, {ok, nil}} ->
            yellow;

        {some, {error, {below_minimum_percent, _, _, _, _}}} ->
            red;

        {some, {error, {files_below_minimum_percent, _, _}}} ->
            red;

        _ ->
            fixed_rule_color(Hit, Total)
    end.

-spec measured_percent_color(gleam@option:option({ok, nil} | {error, dream_test@coverage:coverage_error()}), dream_test@coverage@report:coverage_report()) -> cell_color().
measured_percent_color(Check, Measured_report) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Measured_report),
    Total = dream_test@coverage@report:total_executable_line_count(Measured_report),
    case {Total, Hit =:= Total} of
        {0, _} ->
            plain;

        {_, true} ->
            green;

        {_, false} ->
            incomplete_color(Check, Hit, Total)
    end.

-spec file_minimum_check(dream_test@coverage:coverage_config(), dream_test@coverage@report:coverage_report()) -> gleam@option:option({ok, nil} | {error, dream_test@coverage:coverage_error()}).
-doc(~" A file row uses the per-file minimum when it is set, and the total
 minimum otherwise.").
file_minimum_check(Config, Measured_report) ->
    case dream_test@coverage:minimum_per_file(Config) of
        {some, _} ->
            {some, dream_test@coverage:check_minimum_per_file(Config, Measured_report)};

        none ->
            total_minimum_check(Config, Measured_report)
    end.

-spec percent_color(columns(), measured()) -> cell_color().
-doc(~" Green at 100.0%. Below that, the minimum decides the colour when one is
 set and valid, and a fixed rule decides it otherwise. The header and a
 `-` cell stay plain.").
percent_color(Columns, Measured) ->
    case {erlang:element(4, Columns), Measured} of
        {true, {measured_file, Measured_report}} ->
            measured_percent_color(file_minimum_check(erlang:element(5, Columns), Measured_report), Measured_report);

        {true, {measured_total, Measured_report@1}} ->
            measured_percent_color(total_minimum_check(erlang:element(5, Columns), Measured_report@1), Measured_report@1);

        {_, _} ->
            plain
    end.

-spec row_cells(coverage_row(), column_widths(), columns()) -> list(cells()).
-doc(~" The columns of a row. Every column is padded two spaces past its width;
 `render_cells` removes the spaces at the end of each output line.").
row_cells(Row, Widths, Columns) ->
    case Row of
        {counts_row, Measured, Label, Lines, Percent, Missing, Excluded} ->
            lists:append([[{cells, [Label], erlang:element(2, Widths), plain}, {cells, [Lines], erlang:element(3, Widths), plain}, {cells, [Percent], erlang:element(4, Widths), percent_color(Columns, Measured)}], optional_cells(erlang:element(2, Columns), Missing, erlang:element(5, Widths), missing_color(Columns, Measured)), optional_cells(erlang:element(3, Columns), Excluded, 0, plain)]);

        {excluded_file_row, Label@1, Text} ->
            [{cells, [Label@1], erlang:element(2, Widths), plain}, {cells, [Text], 0, plain}]
    end.

-spec paint(cell_color(), binary()) -> binary().
paint(Color, Text) ->
    case {Color, Text} of
        {_, ~""} ->
            ~"";

        {plain, _} ->
            Text;

        {red, _} ->
            dream_test@reporters@ansi:red(Text);

        {yellow, _} ->
            dream_test@reporters@ansi:yellow(Text);

        {green, _} ->
            dream_test@reporters@ansi:green(Text)
    end.

-spec first_line_padded(cells()) -> binary().
-doc(~" The padding goes after the colour codes, so the codes do not change the
 column widths.").
first_line_padded(Cells) ->
    Text = gleam@result:unwrap(gleam@list:first(erlang:element(2, Cells)), ~""),
    <<(paint(erlang:element(4, Cells), Text))/binary, (gleam@string:repeat(~" ", (erlang:element(3, Cells) + 2) - string:length(Text)))/binary>>.

-spec without_first_line(cells()) -> cells().
without_first_line(Cells) ->
    {cells, gleam@list:drop(erlang:element(2, Cells), 1), erlang:element(3, Cells), erlang:element(4, Cells)}.

-spec has_no_lines(cells()) -> boolean().
has_no_lines(Cells) ->
    gleam@list:is_empty(erlang:element(2, Cells)).

-spec render_cells(list(cells()), binary()) -> binary().
-doc(~" Render the first cell of each column as one output line, then go on with
 the cells after them until every column is empty.").
render_cells(Cells, Rendered) ->
    case gleam@list:all(Cells, fun has_no_lines/1) of
        true ->
            Rendered;

        false ->
            render_cells(gleam@list:map(Cells, fun without_first_line/1), <<<<Rendered/binary, (gleam@string:trim_end(erlang:list_to_binary(gleam@list:map(Cells, fun first_line_padded/1))))/binary>>/binary, "\n"/utf8>>)
    end.

-spec render_rows(list(coverage_row()), column_widths(), columns(), binary()) -> binary().
render_rows(Rows, Widths, Columns, Rendered) ->
    case Rows of
        [] ->
            Rendered;

        [Row | Rest] ->
            render_rows(Rest, Widths, Columns, <<Rendered/binary, (render_cells(row_cells(Row, Widths, Columns), ~""))/binary>>)
    end.

-spec widen_to_text(integer(), binary()) -> integer().
widen_to_text(Width, Text) ->
    gleam@int:max(Width, string:length(Text)).

-spec widen_columns(column_widths(), coverage_row()) -> column_widths().
widen_columns(Widths, Row) ->
    case Row of
        {counts_row, _, Label, Lines, Percent, Missing, _} ->
            {column_widths, gleam@int:max(erlang:element(2, Widths), string:length(Label)), gleam@int:max(erlang:element(3, Widths), string:length(Lines)), gleam@int:max(erlang:element(4, Widths), string:length(Percent)), gleam@list:fold(Missing, erlang:element(5, Widths), fun widen_to_text/2)};

        {excluded_file_row, Label@1, _} ->
            {column_widths, gleam@int:max(erlang:element(2, Widths), string:length(Label@1)), erlang:element(3, Widths), erlang:element(4, Widths), erlang:element(5, Widths)}
    end.

-spec header_row() -> coverage_row().
-doc(~" The header names every column. `row_cells` leaves out the columns that
 the table does not show.").
header_row() ->
    {counts_row, not_measured, ~"File", ~"Lines", ~"Cover", [~"Missing"], [~"Excluded"]}.

-spec total_row(dream_test@coverage@report:coverage_report()) -> coverage_row().
total_row(Coverage_report) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Coverage_report),
    Total = dream_test@coverage@report:total_executable_line_count(Coverage_report),
    {counts_row, {measured_total, Coverage_report}, ~"Total", dream_test@coverage@format:line_counts(Hit, Total), dream_test@coverage@format:percent(Hit, Total), [], []}.

-spec excluded_file_row(dream_test@coverage@report:excluded_file()) -> coverage_row().
excluded_file_row(Excluded) ->
    {excluded_file_row, dream_test@coverage@report:excluded_source_path(Excluded), dream_test@coverage@format:excluded_file(Excluded)}.

-spec excluded_file_rows(columns(), list(dream_test@coverage@report:excluded_file())) -> list(coverage_row()).
excluded_file_rows(Columns, Excluded_files) ->
    case erlang:element(3, Columns) of
        true ->
            gleam@list:map(Excluded_files, fun excluded_file_row/1);

        false ->
            []
    end.

-spec add_range(binary(), list(binary()), binary(), list(binary())) -> list(binary()).
add_range(Range, Rest, Current, Lines_reversed) ->
    Joined = <<<<Current/binary, ", "/utf8>>/binary, Range/binary>>,
    case (string:length(Joined) + 1) > 60 of
        true ->
            wrap_ranges(Rest, Range, [<<Current/binary, ","/utf8>> | Lines_reversed]);

        false ->
            wrap_ranges(Rest, Joined, Lines_reversed)
    end.

-spec wrap_ranges(list(binary()), binary(), list(binary())) -> list(binary()).
-doc(~" Join ranges with \", \" into lines no wider than `missing_column_width`.
 Every line but the last ends with a comma, which counts toward the width.").
wrap_ranges(Ranges, Current, Lines_reversed) ->
    case {Ranges, Current} of
        {[], ~""} ->
            lists:reverse(Lines_reversed);

        {[], _} ->
            lists:reverse([Current | Lines_reversed]);

        {[Range | Rest], ~""} ->
            wrap_ranges(Rest, Range, Lines_reversed);

        {[Range@1 | Rest@1], _} ->
            add_range(Range@1, Rest@1, Current, Lines_reversed)
    end.

-spec file_row(dream_test@coverage@report:file_coverage()) -> coverage_row().
file_row(File) ->
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    {counts_row, {measured_file, dream_test@coverage@report:new([File])}, dream_test@coverage@report:source_path(File), dream_test@coverage@format:line_counts(Hit, Total), dream_test@coverage@format:percent(Hit, Total), wrap_ranges(dream_test@coverage@format:missed_lines(File), ~"", []), wrap_ranges(gleam@list:map(dream_test@coverage@report:ignored_ranges(File), fun dream_test@coverage@format:ignored_range/1), ~"", [])}.

-spec covered_share(dream_test@coverage@report:file_coverage()) -> {integer(), integer()}.
covered_share(File) ->
    case dream_test@coverage@report:executable_line_count(File) of
        0 ->
            {1, 1};

        Total ->
            {dream_test@coverage@report:hit_line_count(File), Total}
    end.

-spec compare_coverage(dream_test@coverage@report:file_coverage(), dream_test@coverage@report:file_coverage()) -> gleam@order:order().
-doc(~" Lowest share of lines that ran first, then by path. The shares are
 compared as exact fractions. A file with no executable lines counts as
 fully covered.").
compare_coverage(Left, Right) ->
    {Left_hit, Left_total} = covered_share(Left),
    {Right_hit, Right_total} = covered_share(Right),
    _pipe = gleam@int:compare(Left_hit * Right_total, Right_hit * Left_total),
    gleam@order:break_tie(_pipe, gleam@string:compare(dream_test@coverage@report:source_path(Left), dream_test@coverage@report:source_path(Right))).

-spec sort_files(list(dream_test@coverage@report:file_coverage()), boolean()) -> list(dream_test@coverage@report:file_coverage()).
sort_files(Files, By_coverage) ->
    case By_coverage of
        true ->
            gleam@list:sort(Files, fun compare_coverage/2);

        false ->
            Files
    end.

-spec is_incomplete(dream_test@coverage@report:file_coverage()) -> boolean().
-doc(~" A file shows `100.0%` only when it has executable lines and every one
 ran. Files with no executable lines show `-` and are never hidden.").
is_incomplete(File) ->
    Total = dream_test@coverage@report:executable_line_count(File),
    (Total =:= 0) orelse (dream_test@coverage@report:hit_line_count(File) < Total).

-spec hide_complete_files(list(dream_test@coverage@report:file_coverage()), boolean()) -> list(dream_test@coverage@report:file_coverage()).
hide_complete_files(Files, Hide_complete) ->
    case Hide_complete of
        true ->
            gleam@list:filter(Files, fun is_incomplete/1);

        false ->
            Files
    end.

-spec render(dream_test@coverage@report:coverage_report(), dream_test@coverage:coverage_config()) -> binary().
-doc(~" Render a coverage report as a table.

 The settings decide:

 - `coverage.show_missing` adds the `Missing` column.
 - `coverage.show_excluded` adds the `Excluded` column and a row for each
   excluded file.
 - `coverage.sort_by_coverage` lists the lowest coverage first.
 - `coverage.hide_complete` leaves out files where every line ran, and
   adds a `Hidden:` line that counts them. The total still counts them.
 - `coverage.color` adds ANSI colour codes to the `Cover` and `Missing`
   cells.
 - The LCOV path (`coverage.lcov_file`) is printed on the last line when
   there is one.

 When the report holds excluded files or ignored lines, an `Excluded:`
 line after the total counts them, whether `coverage.show_excluded` is on
 or off.

 ## Parameters

 - `report`: the report to render
 - `config`: the coverage settings the report was made with

 ## Returns

 The table, starting with a blank line and ending with a newline.

 ## Example

 ### Render the table of one file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/coverage/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/coverage/report.{LineCoverage}
 import dream_test/reporters/coverage as coverage_reporter

 pub fn table_of_one_file() -> String {
   let coverage_report =
     report.new([
       report.file(\"src/a.gleam\", [
         LineCoverage(line: 1, calls: 1),
         LineCoverage(line: 2, calls: 0),
       ]),
     ])

   coverage_reporter.render(
     report: coverage_report,
     config: coverage.new() |> coverage.no_lcov(),
   )
   // -> \"\\nCoverage\\nFile         Lines  Cover\\nsrc/a.gleam  1/2    50.0%\\nTotal        1/2    50.0%\\n\"
 }
 ```").
render(Coverage_report, Config) ->
    Columns = {columns, dream_test@coverage:shows_missing(Config), dream_test@coverage:shows_excluded(Config), dream_test@coverage:uses_color(Config), Config},
    All_files = dream_test@coverage@report:files(Coverage_report),
    Shown_files = begin
        _pipe = All_files,
        _pipe@1 = hide_complete_files(_pipe, dream_test@coverage:hides_complete(Config)),
        sort_files(_pipe@1, dream_test@coverage:sorts_by_coverage(Config))
    end,
    File_rows = gleam@list:map(Shown_files, fun file_row/1),
    Excluded_file_rows = excluded_file_rows(Columns, dream_test@coverage@report:excluded_files(Coverage_report)),
    Total_row = total_row(Coverage_report),
    Rows = lists:append([[header_row()], File_rows, Excluded_file_rows, [Total_row]]),
    Widths = gleam@list:fold(Rows, {column_widths, 0, 0, 0, 0}, fun widen_columns/2),
    <<<<<<<<<<"\nCoverage\n"/utf8, (render_rows(Rows, Widths, Columns, ~""))/binary>>/binary, (render_excluded_summary(Coverage_report))/binary>>/binary, (render_hidden_summary(erlang:length(All_files) - erlang:length(Shown_files)))/binary>>/binary, (render_lcov_line(dream_test@coverage:lcov_file(Config)))/binary>>/binary, (render_inexact_line_warning(dream_test@coverage@report:inexact_line_files(Coverage_report)))/binary>>.

-spec exit_reason(dream_test@coverage:coverage_error()) -> exit_reason().
exit_reason(Error) ->
    case Error of
        {below_minimum_percent, _, _, _, _} ->
            {exit_reason, ~"coverage is below the minimum", ~"coverage is below the minimum"};

        {files_below_minimum_percent, _, _} ->
            {exit_reason, ~"coverage is below the minimum", ~"coverage is below the minimum"};

        _ ->
            {exit_reason, ~"coverage was requested and did not complete", ~"coverage did not complete"}
    end.

-spec counted_cause(integer(), binary(), binary()) -> list(binary()).
-doc(~" No cause for a count of 0, `one` for 1, and `<count> <more>` for more,
 for example `a setup stopped` and `2 setups stopped`.").
counted_cause(Count, One, More) ->
    case Count of
        0 ->
            [];

        1 ->
            [One];

        _ ->
            [<<<<(erlang:integer_to_binary(Count))/binary, " "/utf8>>/binary, More/binary>>]
    end.

-spec no_tests_cause(boolean()) -> list(binary()).
-doc(~" The cause `no tests ran` when the run failed because it ran no test.").
no_tests_cause(No_tests_ran) ->
    case No_tests_ran of
        true ->
            [~"no tests ran"];

        false ->
            []
    end.

-spec other_causes(run_outcome()) -> list(binary()).
other_causes(Outcome) ->
    lists:append([no_tests_cause(erlang:element(7, Outcome)), counted_cause(erlang:element(4, Outcome), ~"a teardown hook failed", ~"teardown hooks failed"), counted_cause(erlang:element(5, Outcome), ~"a setup stopped", ~"setups stopped"), counted_cause(erlang:element(6, Outcome), ~"a results reporter crashed", ~"results reporters crashed")]).

-spec causes(run_outcome(), exit_reason()) -> binary().
-doc(~" The causes of the exit status 1, in a sentence. Failed tests come
 first and alone; else a run with no test, each failed teardown hook,
 stopped setup and crashed results reporter.").
causes(Outcome, Reason) ->
    case {erlang:element(3, Outcome), other_causes(Outcome)} of
        {0, []} ->
            erlang:element(2, Reason);

        {0, Others} ->
            <<<<(gleam@string:join(Others, ~", "))/binary, " and "/utf8>>/binary, (erlang:element(3, Reason))/binary>>;

        {_, _} ->
            <<"tests failed and "/utf8, (erlang:element(3, Reason))/binary>>
    end.

-spec count_part(integer(), binary()) -> binary().
-doc(~" `, <count><label>`, or `\"\"` for a count of 0.").
count_part(Count, Label) ->
    case Count of
        0 ->
            ~"";

        _ ->
            <<<<", "/utf8, (erlang:integer_to_binary(Count))/binary>>/binary, Label/binary>>
    end.

-spec tests_line(run_outcome()) -> binary().
tests_line(Outcome) ->
    <<<<<<<<<<<<"Tests: "/utf8, (erlang:integer_to_binary(erlang:element(2, Outcome)))/binary>>/binary, " passed"/utf8>>/binary, (count_part(erlang:element(3, Outcome), ~" failed"))/binary>>/binary, (count_part(erlang:element(4, Outcome), ~" teardown failed"))/binary>>/binary, (count_part(erlang:element(5, Outcome), ~" setup stopped"))/binary>>/binary, "."/utf8>>.

-spec outcome_line(run_outcome(), exit_reason()) -> binary().
outcome_line(Outcome, Reason) ->
    Tests = tests_line(Outcome),
    case erlang:element(8, Outcome) of
        true ->
            <<<<<<Tests/binary, " Exit status 1, because "/utf8>>/binary, (causes(Outcome, Reason))/binary>>/binary, "."/utf8>>;

        false ->
            <<Tests/binary, " The exit status is not changed, because exit_on_failure is off."/utf8>>
    end.

-spec source_location(binary(), integer()) -> binary().
source_location(Source_path, Line_number) ->
    <<<<Source_path/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(Line_number))/binary>>.

-spec more_lines(integer()) -> binary().
more_lines(Count) ->
    case Count of
        1 ->
            ~"1 more line";

        _ ->
            <<(erlang:integer_to_binary(Count))/binary, " more lines"/utf8>>
    end.

-spec file_below_minimum_line(dream_test@coverage:file_below_minimum()) -> binary().
-doc(~" `  src/app/cart.gleam 30.0%, 3 of 10 lines ran (needs 2 more lines)`").
file_below_minimum_line(File) ->
    Hit = dream_test@coverage:below_minimum_hit(File),
    Total = dream_test@coverage:below_minimum_total(File),
    <<<<<<<<<<<<<<<<<<<<"  "/utf8, (dream_test@coverage:below_minimum_source_path(File))/binary>>/binary, " "/utf8>>/binary, (dream_test@coverage@format:percent(Hit, Total))/binary>>/binary, ", "/utf8>>/binary, (erlang:integer_to_binary(Hit))/binary>>/binary, " of "/utf8>>/binary, (erlang:integer_to_binary(Total))/binary>>/binary, " lines ran (needs "/utf8>>/binary, (more_lines(dream_test@coverage:below_minimum_lines_needed(File) - Hit))/binary>>/binary, ")"/utf8>>.

-spec files_below_minimum_message(float(), list(dream_test@coverage:file_below_minimum())) -> error_message().
files_below_minimum_message(Minimum, Files) ->
    {error_message, <<<<<<<<<<"Coverage of "/utf8, (dream_test@coverage@format:file_count(erlang:length(Files)))/binary>>/binary, " is below the per-file minimum "/utf8>>/binary, (gleam_stdlib:float_to_string(Minimum))/binary>>/binary, "%:\n"/utf8>>/binary, (gleam@string:join(gleam@list:map(Files, fun file_below_minimum_line/1), ~"\n"))/binary>>, ~"coverage.minimum_percent_per_file(...) needs each measured file to reach the minimum, and too few executable lines ran in these files.", ~"add tests for the lines that did not run in these files (coverage.show_missing() lists them), or lower coverage.minimum_percent_per_file(...)."}.

-spec below_minimum_message(integer(), integer(), float(), integer()) -> error_message().
below_minimum_message(Hit, Total, Minimum, Lines_needed) ->
    {error_message, <<<<<<<<<<<<"Coverage "/utf8, (dream_test@coverage@format:percent(Hit, Total))/binary>>/binary, " is below the minimum "/utf8>>/binary, (gleam_stdlib:float_to_string(Minimum))/binary>>/binary, "% (needs "/utf8>>/binary, (more_lines(Lines_needed - Hit))/binary>>/binary, ")."/utf8>>, <<<<<<<<<<(erlang:integer_to_binary(Hit))/binary, " of "/utf8>>/binary, (erlang:integer_to_binary(Total))/binary>>/binary, " executable lines ran, and the minimum needs "/utf8>>/binary, (erlang:integer_to_binary(Lines_needed))/binary>>/binary, "."/utf8>>, ~"add tests for the lines that did not run (coverage.show_missing() lists them), or lower coverage.minimum_percent(...)."}.

-spec html_file_output() -> output_file().
html_file_output() ->
    {output_file, ~"combined HTML coverage page", ~"coverage.html_file", ~"give a file name with coverage.html_file(...), for example build/coverage/all.html."}.

-spec write_message(output_file(), binary(), dream_test@file:file_error()) -> error_message().
write_message(Output, Path, Error) ->
    What = <<<<<<<<"Could not write the "/utf8, (erlang:element(2, Output))/binary>>/binary, " \""/utf8>>/binary, Path/binary>>/binary, "\"."/utf8>>,
    Raw = dream_test@file:error_to_string(Error),
    case Error of
        {permission_denied, _} ->
            {error_message, What, <<<<"there is no permission to write to this path ("/utf8, Raw/binary>>/binary, ")."/utf8>>, <<<<"choose a writable path with "/utf8, (erlang:element(3, Output))/binary>>/binary, "(...), or fix the folder permissions."/utf8>>};

        {is_directory, _} ->
            {error_message, What, <<<<"the path is a directory, not a file ("/utf8, Raw/binary>>/binary, ")."/utf8>>, erlang:element(4, Output)};

        {no_space, _} ->
            {error_message, What, <<<<"the disk is full ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"free disk space and run the tests again."};

        {not_found, _} ->
            {error_message, What, <<<<"a folder in the path does not exist and could not be created ("/utf8, Raw/binary>>/binary, ")."/utf8>>, <<<<"check the path given to "/utf8, (erlang:element(3, Output))/binary>>/binary, "(...)."/utf8>>};

        {file_system_error, _, _} ->
            {error_message, What, <<<<"the file system returned an error ("/utf8, Raw/binary>>/binary, ")."/utf8>>, <<<<"check the path given to "/utf8, (erlang:element(3, Output))/binary>>/binary, "(...). Every part before the file name must be a folder."/utf8>>}
    end.

-spec html_output() -> output_file().
html_output() ->
    {output_file, ~"HTML coverage page", ~"coverage.html_path", ~"delete the folder at this path, or give another directory to coverage.html_path(...)."}.

-spec markdown_output() -> output_file().
markdown_output() ->
    {output_file, ~"Markdown summary", ~"coverage.markdown_path", ~"give a file name with coverage.markdown_path(...), for example build/coverage/coverage.md."}.

-spec cobertura_output() -> output_file().
cobertura_output() ->
    {output_file, ~"Cobertura XML file", ~"coverage.cobertura_path", ~"give a file name with coverage.cobertura_path(...), for example build/coverage/cobertura.xml."}.

-spec json_output() -> output_file().
json_output() ->
    {output_file, ~"JSON summary", ~"coverage.json_path", ~"give a file name with coverage.json_path(...), for example build/coverage/coverage.json."}.

-spec lcov_output() -> output_file().
lcov_output() ->
    {output_file, ~"LCOV file", ~"coverage.lcov_path", ~"give a file name with coverage.lcov_path(...), for example build/coverage/lcov.info."}.

-spec describe_module(binary(), binary()) -> binary().
describe_module(Module_name, Source_path) ->
    <<<<<<Module_name/binary, " ("/utf8>>/binary, Source_path/binary>>/binary, ")"/utf8>>.

-spec analysis_message(binary(), dream_test@coverage:analysis_cause(), binary()) -> error_message().
analysis_message(Module, Cause, Raw) ->
    What = <<<<"Could not read coverage for module "/utf8, Module/binary>>/binary, "."/utf8>>,
    case Cause of
        not_instrumented ->
            {error_message, What, <<<<"the module lost its line counters during the run, because it was loaded again or deleted ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"do not load new versions of measured modules, or call cover, from the tests."}
    end.

-spec instrument_message(binary(), dream_test@coverage:instrument_cause(), binary()) -> error_message().
instrument_message(Module, Cause, Raw) ->
    What = <<<<"Could not add line counters to module "/utf8, Module/binary>>/binary, "."/utf8>>,
    case Cause of
        no_debug_info ->
            {error_message, What, <<<<"the .beam file has no debug information, so coverage cannot read the module's code ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"build with `gleam test` or `gleam build`, which keep debug information, and do not strip the .beam files."};

        encrypted_debug_info ->
            {error_message, What, <<<<"the debug information in the .beam file is encrypted ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"build this module without encrypted debug information."};

        debug_info_unreadable ->
            {error_message, What, <<<<"the debug information in the .beam file could not be read ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run `gleam test` again, and do not delete or change .beam files while the tests run."};

        already_instrumented ->
            {error_message, What, <<<<"another tool, such as cover, already gave this module line counters ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"do not run another coverage tool, or call cover yourself, in the same test run."};

        recompile_failed ->
            {error_message, What, <<<<"the Erlang compiler could not compile the module again with line counters ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run the tests without coverage to check that the module builds. If it does, report the error with the text in brackets."};

        old_code_in_use ->
            {error_message, What, <<<<"a process still runs an older version of this module, and loading the module with line counters would kill that process ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"start coverage before code loads a new version of this module, or stop the processes that run the older version."};

        instrumented_load_failed ->
            {error_message, What, <<<<"the module with line counters could not be loaded ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run the tests without coverage to check that the module loads, then try again."}
    end.

-spec load_message(binary(), dream_test@coverage:load_cause(), binary()) -> error_message().
load_message(Module, Cause, Raw) ->
    What = <<<<"Could not load module "/utf8, Module/binary>>/binary, "."/utf8>>,
    case Cause of
        module_not_built ->
            {error_message, What, <<<<"no compiled .beam file for this module is on the code path ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run the tests with `gleam test`, which builds every module first. If the module has a compile error, fix it."};

        on_load_failed ->
            {error_message, What, <<<<"the module's on_load function failed ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run the tests without coverage to see the on_load error, then fix it."};

        bad_beam_file ->
            {error_message, What, <<<<"the .beam file is damaged or was built for another Erlang version ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"delete the build directory and run `gleam test` again."};

        embedded_mode ->
            {error_message, What, <<<<"the BEAM runs in embedded mode, which only loads the modules listed when it starts ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"run the tests in interactive mode (the default), or load the module before coverage starts."}
    end.

-spec error_message(dream_test@coverage:coverage_error()) -> error_message().
error_message(Error) ->
    case Error of
        {source_directory_not_found, Path} ->
            {error_message, <<<<"Could not find the source directory \""/utf8, Path/binary>>/binary, "\"."/utf8>>, ~"coverage measures the .gleam and .erl files in this directory, and no directory with this name exists where the tests run.", ~"run `gleam test` from the project folder, or set the path with coverage.source_directory(...)."};

        {source_directory_outside_source_root, Path@1} ->
            {error_message, <<<<"Could not measure the source directory \""/utf8, Path@1/binary>>/binary, "\"."/utf8>>, ~"module names start at the src, test or dev folder, so coverage can only measure one of those folders or a folder inside one.", ~"set coverage.source_directory(...) to src, test, dev or a folder inside one of them, for example src/app."};

        {no_source_files, Path@2} ->
            {error_message, <<<<"Found no .gleam or .erl files in the source directory \""/utf8, Path@2/binary>>/binary, "\"."/utf8>>, ~"the directory exists, but coverage has nothing in it to measure.", ~"set the directory that holds your code with coverage.source_directory(...)."};

        {native_coverage_unsupported, Otp_release, Emulator_flavor} ->
            {error_message, <<<<<<<<"Could not count lines in this Erlang runtime (Erlang/OTP "/utf8, Otp_release/binary>>/binary, ", "/utf8>>/binary, Emulator_flavor/binary>>/binary, " emulator)."/utf8>>, ~"coverage uses the native line counters of the BEAM, which need Erlang/OTP 27 or later with the JIT.", ~"run the tests on Erlang/OTP 27 or later, on a platform where the JIT is on (x86-64 or ARM64)."};

        {compiler_not_loaded, _, Raw} ->
            {error_message, ~"Could not load the Erlang compiler.", <<<<"coverage compiles each module again with line counters, and the compile module did not load ("/utf8, Raw/binary>>/binary, ")."/utf8>>, ~"install the Erlang compiler application. In embedded mode, load it when the BEAM starts."};

        {module_already_measured, Module_name, Source_path} ->
            {error_message, <<<<"Could not measure module "/utf8, (describe_module(Module_name, Source_path))/binary>>/binary, "."/utf8>>, ~"another coverage run in this BEAM already measures this module, and two runs cannot share its line counters.", ~"finish the other run with coverage.finish first, or give each run a source directory that the other does not measure."};

        {module_not_loaded, Module_name@1, Source_path@1, Cause, Raw@1} ->
            load_message(describe_module(Module_name@1, Source_path@1), Cause, Raw@1);

        {module_not_instrumented, Module_name@2, Source_path@2, Cause@1, Raw@2} ->
            instrument_message(describe_module(Module_name@2, Source_path@2), Cause@1, Raw@2);

        {module_not_analysed, Module_name@3, Source_path@3, Cause@2, Raw@3} ->
            analysis_message(describe_module(Module_name@3, Source_path@3), Cause@2, Raw@3);

        session_already_finished ->
            {error_message, ~"Could not finish the coverage session.", ~"coverage.finish already ran for this session, or the process that called coverage.start ended and another coverage run then measured one of its modules.", ~"call coverage.finish once for each session that coverage.start returns, from a process that is still running."};

        {lcov_write_failed, Path@3, Error@1} ->
            write_message(lcov_output(), Path@3, Error@1);

        {json_write_failed, Path@4, Error@2} ->
            write_message(json_output(), Path@4, Error@2);

        {cobertura_write_failed, Path@5, Error@3} ->
            write_message(cobertura_output(), Path@5, Error@3);

        {markdown_write_failed, Path@6, Error@4} ->
            write_message(markdown_output(), Path@6, Error@4);

        {html_write_failed, Path@7, Error@5} ->
            write_message(html_output(), Path@7, Error@5);

        {html_source_read_failed, Path@8, Error@6} ->
            {error_message, <<<<"Could not read the source file \""/utf8, Path@8/binary>>/binary, "\" to show it in the HTML coverage report."/utf8>>, <<<<"the HTML report shows the source of each measured file, but this file cannot be read ("/utf8, (dream_test@file:error_to_string(Error@6))/binary>>/binary, ")."/utf8>>, ~"make the file readable by the user that runs the tests, or remove coverage.html_path(...)."};

        {html_file_write_failed, Path@9, Error@7} ->
            write_message(html_file_output(), Path@9, Error@7);

        {html_file_source_read_failed, Path@10, Error@8} ->
            {error_message, <<<<"Could not read the source file \""/utf8, Path@10/binary>>/binary, "\" to show it in the combined HTML coverage page."/utf8>>, <<<<"the combined HTML page shows the source of each measured file, but this file cannot be read ("/utf8, (dream_test@file:error_to_string(Error@8))/binary>>/binary, ")."/utf8>>, ~"make the file readable by the user that runs the tests, or remove coverage.html_file(...)."};

        {html_delete_failed, Path@11, Error@9} ->
            {error_message, <<<<"Could not delete the old HTML coverage pages in \""/utf8, Path@11/binary>>/binary, "\"."/utf8>>, <<<<"coverage.html_path(...) deletes this folder before it writes new pages, so that no page of a removed source file stays, but the folder cannot be deleted ("/utf8, (dream_test@file:error_to_string(Error@9))/binary>>/binary, ")."/utf8>>, ~"make this folder and everything in it writable by the user that runs the tests, or delete the folder yourself."};

        {invalid_minimum_percent, Value} ->
            {error_message, <<<<"The coverage minimum "/utf8, (gleam_stdlib:float_to_string(Value))/binary>>/binary, " is not a percent."/utf8>>, ~"coverage.minimum_percent(...) takes a value from 0.0 to 100.0.", ~"pass a value from 0.0 to 100.0, for example coverage.minimum_percent(80.0)."};

        {invalid_environment_value, Name, Value@1} ->
            {error_message, <<<<<<<<"The environment variable "/utf8, Name/binary>>/binary, " has the value \""/utf8>>/binary, Value@1/binary>>/binary, "\", which does not turn coverage on or off."/utf8>>, ~"runner.coverage_from_environment(...) turns coverage on for 1 or true and off for 0 or false, and it does not guess what other values mean.", <<<<"set "/utf8, Name/binary>>/binary, " to 1 or true to measure coverage, or set it to 0 or false (or remove it) to run without coverage."/utf8>>};

        {below_minimum_percent, Hit, Total, Minimum, Lines_needed} ->
            below_minimum_message(Hit, Total, Minimum, Lines_needed);

        {invalid_minimum_percent_per_file, Value@2} ->
            {error_message, <<<<"The per-file coverage minimum "/utf8, (gleam_stdlib:float_to_string(Value@2))/binary>>/binary, " is not a percent."/utf8>>, ~"coverage.minimum_percent_per_file(...) takes a value from 0.0 to 100.0.", ~"pass a value from 0.0 to 100.0, for example coverage.minimum_percent_per_file(70.0)."};

        {files_below_minimum_percent, Minimum@1, Files} ->
            files_below_minimum_message(Minimum@1, Files);

        {no_lcov_files_matched, Pattern} ->
            {error_message, <<<<"No LCOV files match \""/utf8, Pattern/binary>>/binary, "\"."/utf8>>, ~"coverage.merge_lcov(...) adds coverage written by other runs, and nothing has written a file that matches this pattern.", ~"check that the other runs write their LCOV files to a path that matches before this run finishes, or remove coverage.merge_lcov(...)."};

        {lcov_read_failed, Path@12, Error@10} ->
            {error_message, <<<<"Could not read the LCOV file \""/utf8, Path@12/binary>>/binary, "\" to merge it."/utf8>>, <<<<"the file matches coverage.merge_lcov(...), but it cannot be read ("/utf8, (dream_test@file:error_to_string(Error@10))/binary>>/binary, ")."/utf8>>, ~"check that the path is a readable file, or change the pattern so it only matches LCOV files."};

        {malformed_lcov, Path@13, Line_number, Line, Problem} ->
            {error_message, <<<<<<<<<<<<"The LCOV file \""/utf8, Path@13/binary>>/binary, "\" is not valid at line "/utf8>>/binary, (erlang:integer_to_binary(Line_number))/binary>>/binary, " (\""/utf8>>/binary, Line/binary>>/binary, "\")."/utf8>>, Problem, ~"check the tool that wrote this file, or delete the file and run the tests again."};

        {lcov_source_not_found, Lcov_path, Source_path@4} ->
            {error_message, <<<<<<<<"The LCOV file \""/utf8, Lcov_path/binary>>/binary, "\" covers \""/utf8>>/binary, Source_path@4/binary>>/binary, "\", which does not exist."/utf8>>, ~"merged coverage must be for files in this project, and SF paths are read from the directory the tests run in.", ~"write SF paths relative to the project folder, or delete LCOV files left from an older version of the code."};

        {exclude_matched_nothing, Pattern@1, Source_directory} ->
            {error_message, <<<<"No source file matches the exclude pattern \""/utf8, Pattern@1/binary>>/binary, "\"."/utf8>>, <<<<"coverage.exclude(...) leaves files out of coverage, and no .gleam or .erl file in the source directory \""/utf8, Source_directory/binary>>/binary, "\" matches this pattern."/utf8>>, ~"write the pattern relative to the directory the tests run in, for example \"src/app/generated/**\", or remove coverage.exclude(...)."};

        {every_source_file_excluded, Source_directory@1} ->
            {error_message, <<<<"Every .gleam and .erl file in the source directory \""/utf8, Source_directory@1/binary>>/binary, "\" is excluded."/utf8>>, ~"the coverage.exclude(...) patterns match all of the files, so coverage has nothing to measure.", ~"make the coverage.exclude(...) patterns match fewer files, or set the directory that holds your code with coverage.source_directory(...)."};

        {source_read_failed, Path@14, Error@11} ->
            {error_message, <<<<"Could not read the source file \""/utf8, Path@14/binary>>/binary, "\" to find its coverage:ignore markers."/utf8>>, <<<<"coverage reads the markers of each measured file and of each file that a merged LCOV file covers, but this file cannot be read ("/utf8, (dream_test@file:error_to_string(Error@11))/binary>>/binary, ")."/utf8>>, ~"make the file readable by the user that runs the tests."};

        {ignore_start_without_end, Source_path@5, Line_number@1} ->
            {error_message, <<<<"The coverage:ignore-start marker at "/utf8, (source_location(Source_path@5, Line_number@1))/binary>>/binary, " has no coverage:ignore-end marker after it."/utf8>>, ~"an ignored block runs from a coverage:ignore-start marker to the next coverage:ignore-end marker, so this block has no last line.", ~"add a coverage:ignore-end marker on its own line after the last line to ignore."};

        {ignore_end_without_start, Source_path@6, Line_number@2} ->
            {error_message, <<<<"The coverage:ignore-end marker at "/utf8, (source_location(Source_path@6, Line_number@2))/binary>>/binary, " has no coverage:ignore-start marker before it."/utf8>>, ~"a coverage:ignore-end marker closes the block that a coverage:ignore-start marker opened, and no block is open at this line.", ~"add a coverage:ignore-start marker on its own line before the first line to ignore, or remove this marker."};

        {nested_ignore_start, Source_path@7, Line_number@3, Open_line_number} ->
            {error_message, <<<<<<<<"The coverage:ignore-start marker at "/utf8, (source_location(Source_path@7, Line_number@3))/binary>>/binary, " is inside the ignored block that starts at line "/utf8>>/binary, (erlang:integer_to_binary(Open_line_number))/binary>>/binary, "."/utf8>>, ~"ignored blocks cannot be nested, so each coverage:ignore-start marker needs a coverage:ignore-end marker before the next coverage:ignore-start marker.", <<<<"add a coverage:ignore-end marker before line "/utf8, (erlang:integer_to_binary(Line_number@3))/binary>>/binary, ", or remove one of the two coverage:ignore-start markers."/utf8>>};

        {ignore_function_without_function, Source_path@8, Line_number@4} ->
            {error_message, <<<<"The coverage:ignore-function marker at "/utf8, (source_location(Source_path@8, Line_number@4))/binary>>/binary, " is not followed by a complete function."/utf8>>, ~"a coverage:ignore-function marker ignores the whole function after it, but the code after this marker is not a function, or the file ends before the function ends.", ~"put the marker on its own line directly above a function (doc comments and attributes can be between them), or use coverage:ignore-start and coverage:ignore-end for other code."};

        {ignore_line_without_code, Source_path@9, Line_number@5} ->
            {error_message, <<<<"The coverage:ignore marker at "/utf8, (source_location(Source_path@9, Line_number@5))/binary>>/binary, " is not followed by a line of code."/utf8>>, ~"a coverage:ignore marker ignores the next line that holds code, but another marker comes before that line, or the file ends first.", ~"put the marker on its own line directly above the line to ignore, or remove it."};

        {exclude_without_reason, Pattern@2} ->
            {error_message, <<<<"The exclude pattern \""/utf8, Pattern@2/binary>>/binary, "\" has no reason."/utf8>>, ~"coverage.require_exclusion_reasons() is on, so every exclude pattern must say why its files are left out of coverage.", <<<<"replace coverage.exclude(...) with coverage.exclude_with_reason(pattern: \""/utf8, Pattern@2/binary>>/binary, "\", reason: \"...\")."/utf8>>};

        {ignore_marker_without_reason, Source_path@10, Line_number@6, Marker} ->
            {error_message, <<<<<<<<"The "/utf8, Marker/binary>>/binary, " marker at "/utf8>>/binary, (source_location(Source_path@10, Line_number@6))/binary>>/binary, " has no reason."/utf8>>, ~"coverage.require_exclusion_reasons() is on, so every coverage:ignore marker must say why its lines are left out of coverage.", <<<<"write the reason after the marker on the same line, for example \""/utf8, Marker/binary>>/binary, " debug only\"."/utf8>>}
    end.

-spec error_to_string(dream_test@coverage:coverage_error()) -> binary().
error_to_string(Error) ->
    Message = error_message(Error),
    <<<<<<<<(erlang:element(2, Message))/binary, "\nReason: "/utf8>>/binary, (erlang:element(3, Message))/binary>>/binary, "\nFix: "/utf8>>/binary, (erlang:element(4, Message))/binary>>.

-spec render_failure(dream_test@coverage:coverage_error(), run_outcome()) -> binary().
-doc(~" Render a coverage failure as a block that is easy to see after the
 test results.

 The block has a `Coverage failed` heading; three indented lines that say
 what failed and where, the likely reason (with the raw Erlang term in
 brackets, when there is one), and how to fix it; and a last line that says
 how the tests ended and why the exit status is what it is.

 ## Parameters

 - `error`: the coverage error
 - `outcome`: how the test run ended

 ## Returns

 The block, starting with a blank line and ending with a newline.

 ## Example

 ### Render a coverage failure <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/coverage/render_failure.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{NoSourceFiles}
 import dream_test/reporters/coverage.{RunOutcome} as coverage_reporter

 pub fn no_source_files_block() -> String {
   coverage_reporter.render_failure(
     error: NoSourceFiles(\"lib\"),
     outcome: RunOutcome(
       passed: 3,
       failed: 0,
       teardown_failed: 0,
       setup_stopped: 0,
       reporters_crashed: 0,
       no_tests_ran: False,
       exit_on_failure: True,
     ),
   )
   // -> \"\\nCoverage failed\\n\"
   //    <> \"  Found no .gleam or .erl files in the source directory \\\"lib\\\".\\n\"
   //    <> \"  Reason: the directory exists, but coverage has nothing in it to measure.\\n\"
   //    <> \"  Fix: set the directory that holds your code with coverage.source_directory(...).\\n\"
   //    <> \"\\nTests: 3 passed. Exit status 1, because coverage was requested and did not complete.\\n\"
 }
 ```").
render_failure(Error, Outcome) ->
    Body = begin
        _pipe = error_to_string(Error),
        _pipe@1 = gleam@string:split(_pipe, ~"\n"),
        _pipe@2 = gleam@list:map(_pipe@1, fun indent_line/1),
        erlang:list_to_binary(_pipe@2)
    end,
    <<<<<<<<"\nCoverage failed\n"/utf8, Body/binary>>/binary, "\n"/utf8>>/binary, (outcome_line(Outcome, exit_reason(Error)))/binary>>/binary, "\n"/utf8>>.

