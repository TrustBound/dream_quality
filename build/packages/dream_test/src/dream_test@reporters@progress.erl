-module(dream_test@reporters@progress).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, render/2, line/2]).
-export_type([progress_reporter/0, progress_event/0]).
-moduledoc(~" Live progress bar reporter.

 This module renders a single-line progress bar that updates in-place using
 carriage returns, and adapts to the current terminal width.

 Because it uses `\\r` (carriage return) to rewrite the current line, it is
 best suited for interactive terminals. In CI logs (or when other output is
 printed concurrently), the output may be less readable.

 ## Terminal width

 Width is detected via Erlang `io:columns/0` with fallbacks:

 - if `io:columns/0` fails, it reads the `COLUMNS` environment variable
 - if that is missing/invalid, it defaults to 80 columns

 The runner gives it a `ProgressEvent` at the start of the run, after each
 test, and at the end of the run. Most users should not call it directly.
 Attach it with `runner.progress_reporter(progress.new())`.

 ## Example

 ### Show a progress bar during the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/reporters/progress_reporter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Progress reporter\", [
     it(\"passes\", fn() { Ok(succeed()) }),
     it(\"also passes\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```").

-opaque progress_reporter() :: progress_reporter.

-type progress_event() :: {run_started_progress, integer()} | {test_finished_progress, integer(), integer(), dream_test@types:test_result()} | {run_finished_progress, integer(), integer(), integer(), integer()}.

-spec new() -> progress_reporter().
-doc(~" Create a new progress reporter.

 ## Example

 ### Show a progress bar during the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/progress/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
       it(\"adds an item\", fn() { Ok(succeed()) }),
       it(\"removes an item\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.progress_reporter(progress.new())
   |> runner.run()
 }
 ```").
new() ->
    progress_reporter.

-spec count_label(integer(), binary()) -> binary().
-doc(~" `, <count><label>`, or `\"\"` for a count of 0.").
count_label(Count, Label) ->
    case Count of
        0 ->
            ~"";

        _ ->
            <<<<", "/utf8, (erlang:integer_to_binary(Count))/binary>>/binary, Label/binary>>
    end.

-spec done_label(integer(), integer()) -> binary().
-doc(~" `done` at the end of a run, with the number of teardown hooks that
 failed and of setups that stopped, when not zero.").
done_label(Teardown_failed, Setup_stopped) ->
    <<<<"done"/utf8, (count_label(Teardown_failed, ~" teardown failed"))/binary>>/binary, (count_label(Setup_stopped, ~" setup stopped"))/binary>>.

-spec pad_or_truncate(binary(), integer()) -> binary().
pad_or_truncate(Text, Width) ->
    Graphemes = gleam@string:to_graphemes(Text),
    Len = erlang:length(Graphemes),
    case Len =:= Width of
        true ->
            Text;

        false ->
            case Len < Width of
                true ->
                    <<Text/binary, (gleam@string:repeat(~" ", Width - Len))/binary>>;

                false ->
                    gleam@string:join(gleam@list:take(Graphemes, Width), ~"")
            end
    end.

-spec clamp_range(integer(), integer(), integer()) -> integer().
clamp_range(N, Min, Max) ->
    case N < Min of
        true ->
            Min;

        false ->
            case N > Max of
                true ->
                    Max;

                false ->
                    N
            end
    end.

-spec render_bar(integer(), integer()) -> binary().
render_bar(Width, Percent) ->
    Filled = (Width * clamp_range(Percent, 0, 100)) div 100,
    Empty = Width - Filled,
    <<(gleam@string:repeat(~"█", Filled))/binary, (gleam@string:repeat(~"░", Empty))/binary>>.

-spec percent_done(integer(), integer()) -> integer().
-doc(~" The percent of the tests that completed. With no tests, nothing is
 left to run, so it is 100.").
percent_done(Completed, Total) ->
    case Total of
        0 ->
            100;

        _ ->
            case Total of
                0 ->
                    0;

                _value ->
                    (Completed * 100) div _value
            end
    end.

-spec render_line(integer(), integer(), integer(), binary()) -> binary().
render_line(Columns, Completed, Total, Label) ->
    Safe_total = gleam@int:max(Total, 0),
    Safe_completed = clamp_range(Completed, 0, Safe_total),
    Percent = percent_done(Safe_completed, Safe_total),
    Counter = <<<<(erlang:integer_to_binary(Safe_completed))/binary, "/"/utf8>>/binary, (erlang:integer_to_binary(Safe_total))/binary>>,
    Percent_text = <<(erlang:integer_to_binary(Percent))/binary, "%"/utf8>>,
    Prefix = <<Counter/binary, " "/utf8>>,
    Suffix = case Label of
        ~"" ->
            <<" "/utf8, Percent_text/binary>>;

        _ ->
            <<<<<<" "/utf8, Percent_text/binary>>/binary, " "/utf8>>/binary, Label/binary>>
    end,
    Fixed = (string:length(Prefix) + 3) + string:length(Suffix),
    Bar_width = clamp_range(Columns - Fixed, 10, Columns),
    Bar = <<<<"["/utf8, (render_bar(Bar_width, Percent))/binary>>/binary, "]"/utf8>>,
    Raw = <<<<Prefix/binary, Bar/binary>>/binary, Suffix/binary>>,
    pad_or_truncate(Raw, Columns).

-spec format_result_name(dream_test@types:test_result()) -> binary().
format_result_name(Result) ->
    case lists:reverse(erlang:element(3, Result)) of
        [] ->
            erlang:element(2, Result);

        [Parent | _] ->
            <<<<Parent/binary, " › "/utf8>>/binary, (erlang:element(2, Result))/binary>>
    end.

-spec clamp_min(integer(), integer()) -> integer().
clamp_min(N, Min) ->
    case N < Min of
        true ->
            Min;

        false ->
            N
    end.

-spec render(integer(), progress_event()) -> binary().
-doc(~" Render a progress bar line for a given terminal width.

 This is pure and is intended for testing and for custom reporter work.

 Width is measured in **graphemes** (user-visible characters), so Unicode
 stays aligned. The width is clamped to a minimum of 20 so the bar remains
 readable.

 Note: The `columns` input is typically a *terminal column count* (from
 `io:columns/0`), but rendering is done by grapheme count so we can safely
 pad/truncate Unicode.

 ## Parameters

 - `columns`: terminal width (in columns)
 - `event`: the point of the run to render

 ## Returns

 A single line of text **exactly** `columns` graphemes wide (after clamping),
 with no carriage return and no newline. `progress.line` adds them.

 ## Example

 ### Render an empty bar <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/progress/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/progress
 import dream_test/types.{type AssertionResult}

 pub fn started_render_is_an_empty_bar() -> Result(AssertionResult, String) {
   progress.render(30, progress.RunStartedProgress(total: 10))
   |> should
   |> be_equal(\"0/10 [░░░░░░░░░░░░░░░░░░░] 0% \")
   |> or_fail_with(\"expected an empty bar for 10 tests\")
 }
 ```").
render(Columns, Event) ->
    Width = clamp_min(Columns, 20),
    case Event of
        {run_started_progress, Total} ->
            render_line(Width, 0, Total, ~"");

        {test_finished_progress, Completed, Total@1, Result} ->
            render_line(Width, Completed, Total@1, format_result_name(Result));

        {run_finished_progress, Completed@1, Total@2, Teardown_failed, Setup_stopped} ->
            render_line(Width, Completed@1, Total@2, done_label(Teardown_failed, Setup_stopped))
    end.

-spec line(progress_reporter(), progress_event()) -> binary().
-doc(~" The text that updates the progress bar for one point of a run.

 The text starts with a carriage return (`\\r`), so it writes over the
 previous bar. The bar is as wide as the terminal (at least 20 columns).
 The text for `RunFinishedProgress` ends with a newline.

 ## Parameters

 - `reporter`: the reporter from `progress.new()`
 - `event`: the point of the run

 ## Returns

 The text to write, without any other change.

 ## Example

 ### Start with an empty bar <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/progress/line.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/progress
 import dream_test/types.{type AssertionResult}
 import gleam/string

 pub fn started_line_shows_an_empty_bar() -> Result(AssertionResult, String) {
   progress.line(progress.new(), progress.RunStartedProgress(total: 4))
   |> string.starts_with(\"\\r0/4 [\")
   |> should
   |> be_equal(True)
   |> or_fail_with(\"expected an empty bar for 4 tests\")
 }
 ```").
line(Reporter, Event) ->
    _ = Reporter,
    Text = <<"\r"/utf8, (render(dream_test_reporter_progress_ffi:columns(), Event))/binary>>,
    case Event of
        {run_finished_progress, _, _, _, _} ->
            <<Text/binary, "\n"/utf8>>;

        {run_started_progress, _} ->
            Text;

        {test_finished_progress, _, _, _} ->
            Text
    end.

