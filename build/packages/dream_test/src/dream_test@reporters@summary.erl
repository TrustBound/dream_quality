-module(dream_test@reporters@summary).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([count/1, format/1, format_in_color/1]).
-export_type([counts/0, extra_count/0]).
-moduledoc(~" The summary line of a test run, and the counts behind it.

 The BDD and Gherkin reporters end their report with this line, and the
 JSON reporter writes the same counts. Use this module in a custom
 reporter to give the same summary as dream_test.

 ### Format the summary line <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/summary/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/summary
 import dream_test/types.{type RunReport}

 pub fn summary_line(report: RunReport) -> String {
   summary.format(report)
   // -> \"Summary: 3 run, 1 failed, 2 passed in 12ms\\n\"
 }
 ```

 The line always has the run, failed and passed counts. The failed count
 is the tests with the status `Failed` only. It adds the
 skipped, pending, timed out, setup failed, teardown failed and setup
 stopped counts, in that order, only when they are not zero.

 A run that ran no test fails (see `types.failed_with_no_tests`). For
 that run, a second line follows the summary line: `No tests ran. The
 filter or the suites selected no test. To allow an empty run, use
 runner.allow_no_tests().`").

-type counts() :: {counts, integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()}.

-type extra_count() :: {extra_count, integer(), binary(), fun((binary()) -> binary()), boolean()}.

-spec add_hook_failure(counts(), dream_test@types:hook_failure()) -> counts().
add_hook_failure(Counts, Failure) ->
    case Failure of
        {teardown_failed, _, _, _} ->
            {counts, erlang:element(2, Counts), erlang:element(3, Counts), erlang:element(4, Counts), erlang:element(5, Counts), erlang:element(6, Counts), erlang:element(7, Counts), erlang:element(8, Counts), erlang:element(9, Counts) + 1, erlang:element(10, Counts), erlang:element(11, Counts)};

        {setup_stopped, _, _, _, _} ->
            {counts, erlang:element(2, Counts), erlang:element(3, Counts), erlang:element(4, Counts), erlang:element(5, Counts), erlang:element(6, Counts), erlang:element(7, Counts), erlang:element(8, Counts), erlang:element(9, Counts), erlang:element(10, Counts) + 1, erlang:element(11, Counts)}
    end.

-spec add_result(counts(), dream_test@types:test_result()) -> counts().
add_result(Counts, Result) ->
    Counts@1 = {counts, erlang:element(2, Counts) + 1, erlang:element(3, Counts), erlang:element(4, Counts), erlang:element(5, Counts), erlang:element(6, Counts), erlang:element(7, Counts), erlang:element(8, Counts), erlang:element(9, Counts), erlang:element(10, Counts), erlang:element(11, Counts) + erlang:element(5, Result)},
    case erlang:element(4, Result) of
        passed ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1) + 1, erlang:element(4, Counts@1), erlang:element(5, Counts@1), erlang:element(6, Counts@1), erlang:element(7, Counts@1), erlang:element(8, Counts@1), erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)};

        failed ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1), erlang:element(4, Counts@1) + 1, erlang:element(5, Counts@1), erlang:element(6, Counts@1), erlang:element(7, Counts@1), erlang:element(8, Counts@1), erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)};

        skipped ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1), erlang:element(4, Counts@1), erlang:element(5, Counts@1) + 1, erlang:element(6, Counts@1), erlang:element(7, Counts@1), erlang:element(8, Counts@1), erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)};

        pending ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1), erlang:element(4, Counts@1), erlang:element(5, Counts@1), erlang:element(6, Counts@1) + 1, erlang:element(7, Counts@1), erlang:element(8, Counts@1), erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)};

        timed_out ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1), erlang:element(4, Counts@1), erlang:element(5, Counts@1), erlang:element(6, Counts@1), erlang:element(7, Counts@1) + 1, erlang:element(8, Counts@1), erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)};

        setup_failed ->
            {counts, erlang:element(2, Counts@1), erlang:element(3, Counts@1), erlang:element(4, Counts@1), erlang:element(5, Counts@1), erlang:element(6, Counts@1), erlang:element(7, Counts@1), erlang:element(8, Counts@1) + 1, erlang:element(9, Counts@1), erlang:element(10, Counts@1), erlang:element(11, Counts@1)}
    end.

-spec empty_counts() -> counts().
empty_counts() ->
    {counts, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}.

-spec count(dream_test@types:run_report()) -> counts().
-doc(~" Count the test results by status, count the teardown hooks that failed
 and the setups that stopped, and add up the test durations.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 The `Counts` of the report.

 ## Example

 ### Read the failed count <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/summary/count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/summary
 import dream_test/types.{type RunReport}

 pub fn failed_count(report: RunReport) -> Int {
   let counts = summary.count(report)
   counts.failed
   // -> 1
 }
 ```").
count(Report) ->
    Counts = gleam@list:fold(dream_test@types:report_tests(Report), empty_counts(), fun add_result/2),
    gleam@list:fold(dream_test@types:report_hook_failures(Report), Counts, fun add_hook_failure/2).

-spec format_no_tests(dream_test@types:run_report(), boolean()) -> binary().
-doc(~" The `No tests ran` line, or `\"\"` when the run did not fail that way.").
format_no_tests(Report, Color) ->
    case dream_test@types:failed_with_no_tests(Report) of
        true ->
            <<(dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"No tests ran. The filter or the suites selected no test. To allow an empty run, use runner.allow_no_tests()."))/binary, "\n"/utf8>>;

        false ->
            ~""
    end.

-spec join_extra_counts(list(binary())) -> binary().
join_extra_counts(Parts) ->
    case Parts of
        [] ->
            ~"";

        _ ->
            <<", "/utf8, (gleam@string:join(Parts, ~", "))/binary>>
    end.

-spec format_extra_count(extra_count()) -> binary().
format_extra_count(Extra) ->
    erlang:list_to_binary([dream_test@reporters@ansi:apply_if(erlang:element(5, Extra), erlang:element(4, Extra), erlang:integer_to_binary(erlang:element(2, Extra))), dream_test@reporters@ansi:apply_if(erlang:element(5, Extra), fun dream_test@reporters@ansi:dim/1, erlang:element(3, Extra))]).

-spec is_not_zero(extra_count()) -> boolean().
is_not_zero(Extra) ->
    erlang:element(2, Extra) /= 0.

-spec format_extra_counts(counts(), boolean()) -> binary().
-doc(~" The counts that show only when they are not zero, in status order.").
format_extra_counts(Counts, Color) ->
    _pipe = [{extra_count, erlang:element(5, Counts), ~" skipped", fun dream_test@reporters@ansi:yellow/1, Color}, {extra_count, erlang:element(6, Counts), ~" pending", fun dream_test@reporters@ansi:yellow/1, Color}, {extra_count, erlang:element(7, Counts), ~" timed out", fun dream_test@reporters@ansi:red/1, Color}, {extra_count, erlang:element(8, Counts), ~" setup failed", fun dream_test@reporters@ansi:red/1, Color}, {extra_count, erlang:element(9, Counts), ~" teardown failed", fun dream_test@reporters@ansi:red/1, Color}, {extra_count, erlang:element(10, Counts), ~" setup stopped", fun dream_test@reporters@ansi:red/1, Color}],
    _pipe@1 = gleam@list:filter(_pipe, fun is_not_zero/1),
    _pipe@2 = gleam@list:map(_pipe@1, fun format_extra_count/1),
    join_extra_counts(_pipe@2).

-spec format_counts(counts(), boolean()) -> binary().
format_counts(Counts, Color) ->
    erlang:list_to_binary([dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:bold/1, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, ~"Summary: ")), dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, erlang:integer_to_binary(erlang:element(2, Counts))), ~" run, ", dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, erlang:integer_to_binary(erlang:element(4, Counts))), ~" failed, ", dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:green/1, erlang:integer_to_binary(erlang:element(3, Counts))), ~" passed", format_extra_counts(Counts, Color), ~" in ", dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, dream_test@timing:format_duration_ms(erlang:element(11, Counts))), ~"\n"]).

-spec format(dream_test@types:run_report()) -> binary().
-doc(~" Format the summary line without colour.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 One line, with a trailing newline. When `types.failed_with_no_tests`
 is `True` for the report, a second line follows: the `No tests ran`
 line, with a trailing newline.

 ## Example

 ### Format a summary line with a skipped test <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/summary/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/summary
 import dream_test/types.{type RunReport}

 pub fn summary_line_with_skipped(report: RunReport) -> String {
   summary.format(report)
   // -> \"Summary: 4 run, 1 failed, 2 passed, 1 skipped in 12ms\\n\"
 }
 ```").
format(Report) ->
    <<(format_counts(count(Report), false))/binary, (format_no_tests(Report, false))/binary>>.

-spec format_in_color(dream_test@types:run_report()) -> binary().
-doc(~" Format the summary line with ANSI colour codes.

 The word `Summary:` is bold cyan. The run count and the duration are
 cyan, the failed count is red and the passed count is green. The skipped
 and pending counts are yellow, the timed out, setup failed, teardown
 failed and setup stopped counts are red, and their labels are dim. The
 `No tests ran` line is red.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 One line, with a trailing newline. When `types.failed_with_no_tests`
 is `True` for the report, a second line follows: the `No tests ran`
 line, with a trailing newline.

 ## Example

 ### Print the summary line in color <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/summary/format_in_color.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/summary
 import dream_test/types.{type RunReport}
 import gleam/io

 pub fn print_summary_in_color(report: RunReport) -> Nil {
   io.print(summary.format_in_color(report))
 }
 ```").
format_in_color(Report) ->
    <<(format_counts(count(Report), true))/binary, (format_no_tests(Report, true))/binary>>.

