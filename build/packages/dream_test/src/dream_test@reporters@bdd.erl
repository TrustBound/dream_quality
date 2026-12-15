-module(dream_test@reporters@bdd).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, color/1, summary_only/1, failures_only/1, render/2, format/1, report/2, format_incremental/2, format_incremental_with_test_indent/3, format_incremental_parts_with_test_indent/3, format_summary_only/1]).
-export_type([format_incremental_result/0, format_incremental_parts_result/0]).
-moduledoc(~" BDD-style test report formatting.

 This module formats `TestResult` values in a hierarchical, spec-like layout
 that mirrors your `describe` / `it` structure. It’s primarily used by
 the end-of-run BDD results reporter (`runner.results_reporters([bdd.new()])`),
 but it’s also useful directly when you want formatted output as a `String`
 (e.g. snapshot tests) or when you’re formatting results incrementally in a
 custom runner.").

-type format_incremental_result() :: {format_incremental_result, binary(), list(binary())}.

-type format_incremental_parts_result() :: {format_incremental_parts_result, binary(), binary(), list(binary())}.

-spec new() -> dream_test@reporters@types:results_reporter().
-doc(~" Create a BDD results reporter.

 This reporter prints at the end of the run, using the traversal-ordered results
 provided by the runner.

 ## Example

 ### Print the bdd report at the end of the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([bdd.new()])
   |> runner.run()
 }
 ```").
new() ->
    {bdd, {bdd_reporter_config, false, bdd_full}}.

-spec color(dream_test@reporters@types:results_reporter()) -> dream_test@reporters@types:results_reporter().
-doc(~" Enable ANSI color output for the BDD report.

 ## Example

 ### Print the bdd report in colour <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/color.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([bdd.new() |> bdd.color()])
   |> runner.run()
 }
 ```").
color(Reporter) ->
    case Reporter of
        {bdd, {bdd_reporter_config, _, Mode}} ->
            {bdd, {bdd_reporter_config, true, Mode}};

        Other ->
            Other
    end.

-spec summary_only(dream_test@reporters@types:results_reporter()) -> dream_test@reporters@types:results_reporter().
-doc(~" Print only the summary line at the end of the run, after the
 `Setup and teardown failures:` section when a teardown hook failed or
 a setup stopped.

 ## Example

 ### Print only the summary line <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/summary_only.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
       it(\"adds an item\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([bdd.new() |> bdd.summary_only()])
   |> runner.run()
 }
 ```").
summary_only(Reporter) ->
    case Reporter of
        {bdd, {bdd_reporter_config, Color, _}} ->
            {bdd, {bdd_reporter_config, Color, bdd_summary_only}};

        Other ->
            Other
    end.

-spec failures_only(dream_test@reporters@types:results_reporter()) -> dream_test@reporters@types:results_reporter().
-doc(~" Print only the failed tests, the setup and teardown failures section
 (when there is one), and the summary line at the end of the run.
 A failed test here is one with the status `Failed`, `TimedOut` or
 `SetupFailed` (see `types.is_failure`).

 ## Example

 ### Print only the failed tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/failures_only.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should, succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
       it(\"counts two items\", fn() {
         1
         |> should
         |> be_equal(2)
         |> or_fail_with(\"expected two items\")
       }),
     ]),
   ])
   |> runner.results_reporters([bdd.new() |> bdd.failures_only()])
   |> runner.run()
 }
 ```").
failures_only(Reporter) ->
    case Reporter of
        {bdd, {bdd_reporter_config, Color, _}} ->
            {bdd, {bdd_reporter_config, Color, bdd_failures_only}};

        Other ->
            Other
    end.

-spec build_indent_recursive(integer(), binary()) -> binary().
build_indent_recursive(Level, Accumulated) ->
    case Level of
        0 ->
            Accumulated;

        N ->
            build_indent_recursive(N - 1, erlang:list_to_binary([Accumulated, ~"  "]))
    end.

-spec build_indent(integer()) -> binary().
build_indent(Level) ->
    build_indent_recursive(Level, ~"").

-spec format_run_alone(boolean(), dream_test@types:test_result(), integer()) -> binary().
-doc(~" The `Run it alone:` line of a failed test: the command that runs only
 this test.").
format_run_alone(Color, Result, Indent_level) ->
    erlang:list_to_binary([build_indent(Indent_level), ~"  ", dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"Run it alone: "), dream_test@internal@only:command(dream_test@types:full_name(erlang:element(3, Result), erlang:element(2, Result))), ~"\n"]).

-spec step_cause(gleam@option:option(dream_test@types:failure_payload())) -> gleam@option:option(dream_test@types:failure_payload()).
-doc(~" The payload to show under the message: the payload inside a step
 failure, or the payload itself.").
step_cause(Payload) ->
    case Payload of
        {some, {step_failure, _, _, _, _, Cause}} ->
            Cause;

        _ ->
            Payload
    end.

-spec labelled_line(boolean(), binary(), binary(), fun((binary()) -> binary()), binary()) -> binary().
-doc(~" One labelled value of a failure: `base_indent`, the label in dim, and
 the value in `style`. Each line of the value after the first starts at
 the column of the value, under its first line.").
labelled_line(Color, Base_indent, Label, Style, Value) ->
    Margin = <<Base_indent/binary, (dream_test@internal@lines:margin_after(Label))/binary>>,
    erlang:list_to_binary([Base_indent, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, Label), dream_test@reporters@ansi:apply_if(Color, Style, dream_test@internal@lines:continue_under(Value, Margin)), ~"\n"]).

-spec format_expected_actual_lines(boolean(), binary(), binary(), binary()) -> binary().
format_expected_actual_lines(Color, Base_indent, Expected, Actual) ->
    Expected_label = dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Expected: "),
    Actual_label = dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Actual:   "),
    erlang:list_to_binary([Base_indent, Expected_label, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:green/1, Expected), ~"\n", Base_indent, Actual_label, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Actual), ~"\n"]).

-spec format_expected_actual(boolean(), binary(), binary(), binary()) -> binary().
format_expected_actual(Color, Base_indent, Expected, Actual) ->
    case dream_test@reporters@diff:should_diff(Expected, Actual) of
        true ->
            dream_test@reporters@diff:format(Expected, Actual, <<Base_indent/binary, "    "/utf8>>, Color);

        false ->
            format_expected_actual_lines(Color, Base_indent, Expected, Actual)
    end.

-spec format_snapshot_failure(boolean(), binary(), binary(), binary(), boolean(), binary()) -> binary().
format_snapshot_failure(Color, Actual, Expected, Snapshot_path, Is_missing, Base_indent) ->
    case Is_missing of
        true ->
            erlang:list_to_binary([Base_indent, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Snapshot missing: "), dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:yellow/1, Snapshot_path), ~"\n"]);

        false ->
            erlang:list_to_binary([Base_indent, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Snapshot: "), dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, Snapshot_path), ~"\n", format_expected_actual(Color, Base_indent, Expected, Actual)])
    end.

-spec format_failure_payload(boolean(), gleam@option:option(dream_test@types:failure_payload()), binary()) -> binary().
format_failure_payload(Color, Payload, Base_indent) ->
    case Payload of
        {some, {boolean_failure, Actual, Expected}} ->
            Expected_text = case Expected of
                true ->
                    ~"True";

                false ->
                    ~"False"
            end,
            Actual_text = case Actual of
                true ->
                    ~"True";

                false ->
                    ~"False"
            end,
            format_expected_actual(Color, Base_indent, Expected_text, Actual_text);

        {some, {equality_failure, Actual@1, Expected@1}} ->
            format_expected_actual(Color, Base_indent, Expected@1, Actual@1);

        {some, {option_failure, Actual@2, Expected_some}} ->
            Expected_text@1 = case Expected_some of
                true ->
                    ~"Some(_)";

                false ->
                    ~"None"
            end,
            format_expected_actual(Color, Base_indent, Expected_text@1, Actual@2);

        {some, {result_failure, Actual@3, Expected_ok}} ->
            Expected_text@2 = case Expected_ok of
                true ->
                    ~"Ok(_)";

                false ->
                    ~"Error(_)"
            end,
            format_expected_actual(Color, Base_indent, Expected_text@2, Actual@3);

        {some, {collection_failure, Actual@4, Expected@2, Operation}} ->
            Op_line = <<<<<<Base_indent/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Operation: "))/binary>>/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, Operation))/binary>>/binary, "\n"/utf8>>,
            <<Op_line/binary, (format_expected_actual(Color, Base_indent, Expected@2, Actual@4))/binary>>;

        {some, {comparison_failure, Actual@5, Expected@3, Operator}} ->
            Op_line@1 = <<<<<<Base_indent/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Operator: "))/binary>>/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, Operator))/binary>>/binary, "\n"/utf8>>,
            <<Op_line@1/binary, (format_expected_actual(Color, Base_indent, Expected@3, Actual@5))/binary>>;

        {some, {string_match_failure, Actual@6, Pattern, Operation@1}} ->
            Op_line@2 = <<<<<<Base_indent/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"    Operation: "))/binary>>/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, Operation@1))/binary>>/binary, "\n"/utf8>>,
            Pat_line = labelled_line(Color, Base_indent, ~"    Pattern:   ", fun dream_test@reporters@ansi:green/1, Pattern),
            Actual_line = labelled_line(Color, Base_indent, ~"    Actual:    ", fun dream_test@reporters@ansi:red/1, Actual@6),
            <<<<Op_line@2/binary, Pat_line/binary>>/binary, Actual_line/binary>>;

        {some, {snapshot_failure, Actual@7, Expected@4, Snapshot_path, Is_missing}} ->
            format_snapshot_failure(Color, Actual@7, Expected@4, Snapshot_path, Is_missing, Base_indent);

        {some, {custom_matcher_failure, Actual@8, Description}} ->
            Desc_line = labelled_line(Color, Base_indent, ~"    Description: ", fun dream_test@reporters@ansi:cyan/1, Description),
            Actual_line@1 = labelled_line(Color, Base_indent, ~"    Actual:      ", fun dream_test@reporters@ansi:red/1, Actual@8),
            <<Desc_line/binary, Actual_line@1/binary>>;

        _ ->
            ~""
    end.

-spec format_failure_message(boolean(), binary(), binary()) -> binary().
format_failure_message(Color, Message, Base_indent) ->
    case Message of
        ~"" ->
            ~"";

        _ ->
            labelled_line(Color, Base_indent, ~"    Message: ", fun dream_test@reporters@ansi:red/1, Message)
    end.

-spec step_place(gleam@option:option(binary()), gleam@option:option(integer())) -> binary().
-doc(~" The place of a step after its text: ` (file:line)`, ` (file)`,
 ` (line N)`, or `\"\"` when neither is known.").
step_place(File, Line) ->
    case {File, Line} of
        {{some, File@1}, {some, Line@1}} ->
            <<<<<<<<" ("/utf8, File@1/binary>>/binary, ":"/utf8>>/binary, (erlang:integer_to_binary(Line@1))/binary>>/binary, ")"/utf8>>;

        {{some, File@2}, none} ->
            <<<<" ("/utf8, File@2/binary>>/binary, ")"/utf8>>;

        {none, {some, Line@2}} ->
            <<<<" (line "/utf8, (erlang:integer_to_binary(Line@2))/binary>>/binary, ")"/utf8>>;

        {none, none} ->
            ~""
    end.

-spec format_step_line(boolean(), gleam@option:option(dream_test@types:failure_payload()), binary()) -> binary().
-doc(~" The `Step:` line of a failure in a Gherkin step, or `\"\"`.").
format_step_line(Color, Payload, Base_indent) ->
    case Payload of
        {some, {step_failure, Keyword, Text, File, Line, _}} ->
            labelled_line(Color, Base_indent, ~"    Step: ", fun dream_test@reporters@ansi:cyan/1, <<<<<<Keyword/binary, " "/utf8>>/binary, Text/binary>>/binary, (step_place(File, Line))/binary>>);

        _ ->
            ~""
    end.

-spec format_one_failure(boolean(), dream_test@types:assertion_failure(), integer()) -> binary().
format_one_failure(Color, Failure, Indent_level) ->
    Base_indent = build_indent(Indent_level),
    Operator_text = dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:bold/1, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:magenta/1, erlang:element(2, Failure))),
    Header = erlang:list_to_binary([Base_indent, ~"  ", Operator_text, ~"\n"]),
    Step_text = format_step_line(Color, erlang:element(4, Failure), Base_indent),
    Message_text = format_failure_message(Color, erlang:element(3, Failure), Base_indent),
    Payload_text = format_failure_payload(Color, step_cause(erlang:element(4, Failure)), Base_indent),
    erlang:list_to_binary([Header, Step_text, Message_text, Payload_text]).

-spec format_all_failures(boolean(), list(dream_test@types:assertion_failure()), integer(), binary()) -> binary().
format_all_failures(Color, Failures, Indent_level, Accumulated) ->
    case Failures of
        [] ->
            Accumulated;

        [Failure | Rest] ->
            Formatted = format_one_failure(Color, Failure, Indent_level),
            Updated = erlang:list_to_binary([Accumulated, Formatted]),
            format_all_failures(Color, Rest, Indent_level, Updated)
    end.

-spec format_failure_details(boolean(), dream_test@types:test_result(), integer()) -> binary().
format_failure_details(Color, Result, Indent_level) ->
    case dream_test@types:is_failure(erlang:element(4, Result)) of
        true ->
            <<(format_all_failures(Color, erlang:element(7, Result), Indent_level, ~""))/binary, (format_run_alone(Color, Result, Indent_level))/binary>>;

        false ->
            ~""
    end.

-spec format_duration(integer()) -> binary().
format_duration(Duration_ms) ->
    case Duration_ms of
        Ms when Ms =< 0 ->
            ~"";

        Ms@1 ->
            <<<<" ("/utf8, (dream_test@timing:format_duration_ms(Ms@1))/binary>>/binary, ")"/utf8>>
    end.

-spec status_marker(boolean(), dream_test@types:status()) -> binary().
status_marker(Color, Status) ->
    case Status of
        passed ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:green/1, ~"✓");

        failed ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"✗");

        skipped ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:yellow/1, ~"-");

        pending ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:yellow/1, ~"~");

        timed_out ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"!");

        setup_failed ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"⚠")
    end.

-spec format_test_line_with_indent_for_kind(boolean(), dream_test@types:test_result(), integer(), boolean()) -> binary().
format_test_line_with_indent_for_kind(Color, Result, Extra_indent, Is_gherkin) ->
    Depth = erlang:length(erlang:element(3, Result)),
    Indent = build_indent(Depth + Extra_indent),
    Marker = status_marker(Color, erlang:element(4, Result)),
    Name = case Is_gherkin of
        true ->
            <<"Scenario: "/utf8, (erlang:element(2, Result))/binary>>;

        false ->
            erlang:element(2, Result)
    end,
    Duration = format_duration(erlang:element(5, Result)),
    Colored_name = case erlang:element(4, Result) of
        passed ->
            Name;

        failed ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Name);

        setup_failed ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Name);

        timed_out ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Name);

        skipped ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:yellow/1, Name);

        pending ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:yellow/1, Name)
    end,
    Test_line = erlang:list_to_binary([Indent, Marker, ~" ", Colored_name, Duration, ~"\n"]),
    Failure_text = format_failure_details(Color, Result, Depth + Extra_indent),
    erlang:list_to_binary([Test_line, Failure_text]).

-spec feature_depth(dream_test@types:test_result()) -> gleam@option:option(integer()).
-doc(~" The depth of the Feature group of a result: the group before its Rule
 group, or its last group outside a Rule. `None` when the result is in
 no Feature group: a unit test, or a scenario with `feature: None`.").
feature_depth(Result) ->
    Depth = erlang:length(erlang:element(3, Result)),
    case erlang:element(8, Result) of
        {gherkin_scenario, _, {some, _}, {some, _}} ->
            {some, Depth - 2};

        {gherkin_scenario, _, {some, _}, none} ->
            {some, Depth - 1};

        _ ->
            none
    end.

-spec format_header_segments_for_kind(boolean(), list(binary()), integer(), gleam@option:option(integer()), binary()) -> binary().
format_header_segments_for_kind(Color, Segments, Depth, Feature_depth, Accumulated) ->
    case Segments of
        [] ->
            Accumulated;

        [Segment | Rest] ->
            Indent = build_indent(Depth),
            Label = case Feature_depth =:= {some, Depth} of
                true ->
                    <<"Feature: "/utf8, Segment/binary>>;

                false ->
                    Segment
            end,
            Styled = dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:bold/1, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:cyan/1, Label)),
            Header = erlang:list_to_binary([Indent, Styled, ~"\n"]),
            Updated = erlang:list_to_binary([Accumulated, Header]),
            format_header_segments_for_kind(Color, Rest, Depth + 1, Feature_depth, Updated)
    end.

-spec count_common_prefix_check(binary(), binary(), list(binary()), list(binary()), integer()) -> integer().
count_common_prefix_check(Prev_head, Curr_head, Prev_rest, Curr_rest, Depth) ->
    case Prev_head =:= Curr_head of
        true ->
            count_common_prefix(Prev_rest, Curr_rest, Depth + 1);

        false ->
            Depth
    end.

-spec count_common_prefix(list(binary()), list(binary()), integer()) -> integer().
count_common_prefix(Previous, Current, Depth) ->
    case {Previous, Current} of
        {[Prev_head | Prev_rest], [Curr_head | Curr_rest]} ->
            count_common_prefix_check(Prev_head, Curr_head, Prev_rest, Curr_rest, Depth);

        {_, _} ->
            Depth
    end.

-spec format_one_result_parts_with_test_indent(boolean(), dream_test@types:test_result(), list(binary()), integer()) -> {binary(), binary()}.
format_one_result_parts_with_test_indent(Color, Result, Previous_path, Extra_test_indent) ->
    Current_path = erlang:element(3, Result),
    Common_depth = count_common_prefix(Previous_path, Current_path, 0),
    New_segments = gleam@list:drop(Current_path, Common_depth),
    Is_gherkin = dream_test@reporters@gherkin:is_gherkin_result(Result),
    Headers = format_header_segments_for_kind(Color, New_segments, Common_depth, feature_depth(Result), ~""),
    Test_line = format_test_line_with_indent_for_kind(Color, Result, Extra_test_indent, Is_gherkin),
    {Headers, Test_line}.

-spec format_one_result_with_test_indent(boolean(), dream_test@types:test_result(), list(binary()), integer()) -> binary().
format_one_result_with_test_indent(Color, Result, Previous_path, Extra_test_indent) ->
    {Headers, Test_line} = format_one_result_parts_with_test_indent(Color, Result, Previous_path, Extra_test_indent),
    erlang:list_to_binary([Headers, Test_line]).

-spec format_one_result(boolean(), dream_test@types:test_result(), list(binary())) -> binary().
format_one_result(Color, Result, Previous_path) ->
    format_one_result_with_test_indent(Color, Result, Previous_path, 0).

-spec format_all_results(boolean(), list(dream_test@types:test_result()), list(binary()), binary()) -> binary().
format_all_results(Color, Results, Previous_path, Accumulated) ->
    case Results of
        [] ->
            Accumulated;

        [Result | Rest] ->
            Formatted = format_one_result(Color, Result, Previous_path),
            Updated = erlang:list_to_binary([Accumulated, Formatted]),
            New_path = erlang:element(3, Result),
            format_all_results(Color, Rest, New_path, Updated)
    end.

-spec format_failures_header(boolean()) -> binary().
format_failures_header(Color) ->
    dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:bold/1, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"Failures:")).

-spec filter_failures(list(dream_test@types:test_result()), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
filter_failures(Results, Acc_rev) ->
    case Results of
        [] ->
            lists:reverse(Acc_rev);

        [Result | Rest] ->
            case dream_test@types:is_failure(erlang:element(4, Result)) of
                true ->
                    filter_failures(Rest, [Result | Acc_rev]);

                false ->
                    filter_failures(Rest, Acc_rev)
            end
    end.

-spec summary_with_teardown(binary(), binary()) -> binary().
-doc(~" The summary line, after the teardown section when it has text.").
summary_with_teardown(Teardown_text, Summary) ->
    case Teardown_text of
        ~"" ->
            Summary;

        _ ->
            <<<<Teardown_text/binary, "\n"/utf8>>/binary, Summary/binary>>
    end.

-spec format_teardown_section(boolean(), dream_test@types:run_report()) -> binary().
-doc(~" The teardown section with a blank line before it, or `\"\"` when no
 teardown hook failed.").
format_teardown_section(Color, Report) ->
    case {dream_test@types:report_hook_failures(Report), Color} of
        {[], _} ->
            ~"";

        {_, true} ->
            <<"\n"/utf8, (dream_test@reporters@hook_failures:format_in_color(dream_test@types:report_hook_failures(Report)))/binary>>;

        {_, false} ->
            <<"\n"/utf8, (dream_test@reporters@hook_failures:format(dream_test@types:report_hook_failures(Report)))/binary>>
    end.

-spec format_summary(boolean(), dream_test@types:run_report()) -> binary().
format_summary(Color, Report) ->
    case Color of
        true ->
            dream_test@reporters@summary:format_in_color(Report);

        false ->
            dream_test@reporters@summary:format(Report)
    end.

-spec render_bdd_sections(boolean(), dream_test@reporters@types:bdd_output_mode(), dream_test@types:run_report()) -> binary().
render_bdd_sections(Color, Mode, Report) ->
    Summary = format_summary(Color, Report),
    Results = dream_test@types:report_tests(Report),
    Teardown_text = format_teardown_section(Color, Report),
    case Mode of
        bdd_summary_only ->
            summary_with_teardown(Teardown_text, Summary);

        bdd_failures_only ->
            Failures = filter_failures(Results, []),
            Failures_text = format_all_results(Color, Failures, [], ~""),
            erlang:list_to_binary([Failures_text, Teardown_text, ~"\n", Summary]);

        bdd_full ->
            Results_text = format_all_results(Color, Results, [], ~""),
            Failures@1 = filter_failures(Results, []),
            Failures_text@1 = case Failures@1 of
                [] ->
                    ~"";

                _ ->
                    <<<<<<"\n"/utf8, (format_failures_header(Color))/binary>>/binary, "\n"/utf8>>/binary, (format_all_results(Color, Failures@1, [], ~""))/binary>>
            end,
            erlang:list_to_binary([Results_text, Failures_text@1, Teardown_text, ~"\n", Summary])
    end.

-spec render(dream_test@reporters@types:bdd_reporter_config(), dream_test@types:run_report()) -> binary().
-doc(~" Render the end-of-run BDD output for a run report.

 The output has the test results, then the failures (full mode), then a
 `Setup and teardown failures:` section when a teardown hook failed or
 a setup stopped (all modes), then the summary line.

 ## Example

 ### Render the summary line of a report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/bdd
 import dream_test/reporters/types as reporter_types
 import dream_test/types.{Passed, TestResult, Unit}

 pub fn summary_of_one_passed_test() -> String {
   let report =
     types.run_report(
       tests: [
         TestResult(
           name: \"starts empty\",
           groups: [\"Cart\"],
           status: Passed,
           duration_ms: 3,
           tags: [],
           failures: [],
           kind: Unit,
         ),
       ],
       hook_failures: [],
       reporter_crashes: [],
     )
   bdd.render(
     config: reporter_types.BddReporterConfig(
       color: False,
       mode: reporter_types.BddSummaryOnly,
     ),
     report: report,
   )
 }
 ```").
render(Config, Report) ->
    {bdd_reporter_config, Color, Mode} = Config,
    render_bdd_sections(Color, Mode, Report).

-spec compare_string_lists(list(binary()), list(binary())) -> gleam@order:order().
compare_string_lists(A, B) ->
    case {A, B} of
        {[], []} ->
            eq;

        {[], _} ->
            lt;

        {_, []} ->
            gt;

        {[Head_a | Rest_a], [Head_b | Rest_b]} ->
            case gleam@string:compare(Head_a, Head_b) of
                eq ->
                    compare_string_lists(Rest_a, Rest_b);

                Other ->
                    Other
            end
    end.

-spec compare_by_full_name(dream_test@types:test_result(), dream_test@types:test_result()) -> gleam@order:order().
compare_by_full_name(A, B) ->
    compare_string_lists(dream_test@types:full_name(erlang:element(3, A), erlang:element(2, A)), dream_test@types:full_name(erlang:element(3, B), erlang:element(2, B))).

-spec format_unit_results(boolean(), list(dream_test@types:test_result())) -> binary().
format_unit_results(Color, Results) ->
    case Results of
        [] ->
            ~"";

        _ ->
            Sorted = gleam@list:sort(Results, fun compare_by_full_name/2),
            format_all_results(Color, Sorted, [], ~"")
    end.

-spec partition_by_kind(list(dream_test@types:test_result())) -> {list(dream_test@types:test_result()), list(dream_test@types:test_result())}.
partition_by_kind(Results) ->
    gleam@list:partition(Results, fun dream_test@reporters@gherkin:is_gherkin_result/1).

-spec format(dream_test@types:run_report()) -> binary().
-doc(~" Format test results as a BDD-style report string.

 Returns the complete report including:
 - Hierarchical test results with status markers
 - Failure details with messages and diffs
 - Summary line with counts

 Gherkin tests are automatically formatted using the Gherkin reporter style.

 Use this when you need the report as a string (e.g., for testing the
 reporter itself or writing to a file).

 ## Parameters

 - `report`: The run report to format: the test results and the
   hook failures

 ## Returns

 A single `String` containing the formatted report and trailing summary line.

 ## Example

 ### Format a report as text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn report_lists_the_passing_test() -> Result(AssertionResult, String) {
   let report =
     bdd.format(
       types.run_report(
         tests: [passing_result()],
         hook_failures: [],
         reporter_crashes: [],
       ),
     )

   report
   |> should
   |> be_equal(
     \"Example Suite\\n  ✓ passes\\n\\nSummary: 1 run, 0 failed, 1 passed in 0ms\\n\",
   )
   |> or_fail_with(\"expected the formatted report\")
 }
 ```
").
format(Report) ->
    {Gherkin_results, Unit_results} = partition_by_kind(dream_test@types:report_tests(Report)),
    Unit_text = format_unit_results(false, Unit_results),
    Gherkin_text = dream_test@reporters@gherkin:format_scenarios(Gherkin_results),
    Summary_text = dream_test@reporters@summary:format(Report),
    Teardown_text = format_teardown_section(false, Report),
    erlang:list_to_binary([Unit_text, Gherkin_text, Teardown_text, ~"\n", Summary_text]).

-spec report(dream_test@types:run_report(), fun((binary()) -> nil)) -> dream_test@types:run_report().
-doc(~" Print test results using a provided writer function.

 This is the main entry point for most test runs. The writer function
 receives the formatted report string and can print it, log it, or
 handle it however needed.

 ## Example

 ### Write a report with a writer function <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/report.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }
 import gleam/erlang/process
 import gleam/result

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn report_writes_the_text() -> Result(AssertionResult, String) {
   let subject = process.new_subject()
   let _report =
     bdd.report(
       types.run_report(
         tests: [passing_result()],
         hook_failures: [],
         reporter_crashes: [],
       ),
       process.send(subject, _),
     )

   use text <- result.try(
     process.receive(subject, within: 100)
     |> result.replace_error(\"expected the report to write its text\"),
   )

   text
   |> should
   |> be_equal(
     \"Example Suite\\n  ✓ passes\\n\\nSummary: 1 run, 0 failed, 1 passed in 0ms\\n\",
   )
   |> or_fail_with(\"expected the written report\")
 }
 ```

 ## Parameters

 - `report`: The run report from `runner.run`
 - `write`: Function that handles the formatted output string

 ## Returns

 Returns the input report unchanged, enabling pipeline composition.
").
report(Report, Write) ->
    Write(format(Report)),
    Report.

-spec format_incremental(dream_test@types:test_result(), list(binary())) -> format_incremental_result().
-doc(~" Format a single test result as BDD output, suitable for streaming.

 Call it with each `TestResult` as the test finishes, so that BDD output
 can be printed as tests complete.

 - `previous_path` should be the describe-path (all but the leaf test name)
   of the previously printed result.
 - Returns the formatted output for this result, and the updated
   describe-path to use as `previous_path` for the next call.

 ## Parameters

 - `result`: The test result to format
 - `previous_path`: The previous describe/group path (from the prior call)

 ## Returns

 A `FormatIncrementalResult` containing the text to print and the new
 describe/group path to pass as `previous_path` for the next call.

 ## Example

 ### Get the describe path of a result <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/format_incremental.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn new_path_is_the_describe_path() -> Result(AssertionResult, String) {
   let bdd.FormatIncrementalResult(text: _text, new_path: new_path) =
     bdd.format_incremental(passing_result(), [])

   new_path
   |> should
   |> be_equal([\"Example Suite\"])
   |> or_fail_with(\"expected new_path to be the describe path\")
 }
 ```").
format_incremental(Result, Previous_path) ->
    Text = format_one_result_with_test_indent(false, Result, Previous_path, 0),
    New_path = erlang:element(3, Result),
    {format_incremental_result, Text, New_path}.

-spec format_incremental_with_test_indent(dream_test@types:test_result(), list(binary()), integer()) -> format_incremental_result().
-doc(~" Format a single test result as BDD output, allowing an extra indent level
 for the test line.

 ## Parameters

 - `result`: The test result to format
 - `previous_path`: The previous describe/group path (from the prior call)
 - `extra_test_indent`: Additional indentation to apply to the test line

 ## Returns

 A `FormatIncrementalResult` containing the text to print and the new
 describe/group path to pass as `previous_path` for the next call.

 ## Example

 ### Format one result as it finishes <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/format_incremental_with_test_indent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn first_result_prints_its_group() -> Result(AssertionResult, String) {
   let result = passing_result()
   let bdd.FormatIncrementalResult(text: text, new_path: _new_path) =
     bdd.format_incremental_with_test_indent(result, [], 0)

   text
   |> should
   |> be_equal(\"Example Suite\\n  ✓ passes\\n\")
   |> or_fail_with(\"expected the incremental output\")
 }
 ```").
format_incremental_with_test_indent(Result, Previous_path, Extra_test_indent) ->
    Text = format_one_result_with_test_indent(false, Result, Previous_path, Extra_test_indent),
    New_path = erlang:element(3, Result),
    {format_incremental_result, Text, New_path}.

-spec format_incremental_parts_with_test_indent(dream_test@types:test_result(), list(binary()), integer()) -> format_incremental_parts_result().
-doc(~" Format a single incremental result as two parts:
 - `headers`: any new describe/group lines required for this result
 - `test_line`: the test line (and any failure details)

 This allows callers to insert additional lines (like lifecycle hooks)
 between headers and the test line while maintaining correct ordering.

 ## Parameters

 - `result`: The test result to format
 - `previous_path`: The previous describe/group path (from the prior call)
 - `extra_test_indent`: Additional indentation to apply to the test line

 ## Returns

 A `FormatIncrementalPartsResult` containing:
 - `headers`: any new describe/group lines required for this result
 - `test_line`: the test line (and any failure details)
 - `new_path`: the updated describe/group path to pass as `previous_path` for the next call

 ## Example

 ### Format the header and the test line apart <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/format_incremental_parts_with_test_indent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn parts_hold_the_header_and_the_test_line() -> Result(
   AssertionResult,
   String,
 ) {
   let result = passing_result()
   let bdd.FormatIncrementalPartsResult(
     headers: headers,
     test_line: test_line,
     new_path: _new_path,
   ) = bdd.format_incremental_parts_with_test_indent(result, [], 0)

   #(headers, test_line)
   |> should
   |> be_equal(#(\"Example Suite\\n\", \"  ✓ passes\\n\"))
   |> or_fail_with(\"expected the incremental parts\")
 }
 ```").
format_incremental_parts_with_test_indent(Result, Previous_path, Extra_test_indent) ->
    {Headers, Test_line} = format_one_result_parts_with_test_indent(false, Result, Previous_path, Extra_test_indent),
    New_path = erlang:element(3, Result),
    {format_incremental_parts_result, Headers, Test_line, New_path}.

-spec format_summary_only(dream_test@types:run_report()) -> binary().
-doc(~" Format only the trailing summary line (no per-test output).

 This gives the same line as `summary.format` from
 `dream_test/reporters/summary`.

 ## Parameters

 - `report`: The run report to summarize

 ## Returns

 A single summary line as a `String` (including a trailing newline).

 ## Example

 ### Format only the summary line <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/bdd/format_summary_only.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/types.{
   type AssertionResult, type TestResult, Passed, TestResult, Unit,
 }

 pub fn passing_result() -> TestResult {
   TestResult(
     name: \"passes\",
     groups: [\"Example Suite\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: Unit,
   )
 }

 pub fn summary_counts_the_passing_test() -> Result(AssertionResult, String) {
   let summary =
     bdd.format_summary_only(
       types.run_report(
         tests: [passing_result()],
         hook_failures: [],
         reporter_crashes: [],
       ),
     )

   summary
   |> should
   |> be_equal(\"Summary: 1 run, 0 failed, 1 passed in 0ms\\n\")
   |> or_fail_with(\"expected the summary line\")
 }
 ```").
format_summary_only(Report) ->
    dream_test@reporters@summary:format(Report).

