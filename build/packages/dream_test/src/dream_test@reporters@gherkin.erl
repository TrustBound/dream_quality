-module(dream_test@reporters@gherkin).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([format_scenarios/1, format/1, report/2, is_gherkin_result/1]).
-export_type([heading/0]).
-moduledoc(~" Gherkin-style report formatting.

 This module formats `TestResult` values with kind `GherkinScenario(..)` in a
 Cucumber-like layout (Feature → Scenario), so you can print or persist a
 human-readable report for BDD runs.

 Most users won’t call this module directly—`dream_test/reporters` wires it
 in automatically—but it’s useful when you want:

 - a Gherkin report as a `String` (`format`)
 - the feature and scenario lines without a summary (`format_scenarios`)
 - to write the report using a custom function (`report`)").

-type heading() :: {heading, gleam@option:option(binary()), gleam@option:option(binary())}.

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

-spec format_expected_actual(binary(), binary()) -> binary().
-doc(~" `Expected:` and `Actual:` lines, or a line diff when either text has more
 than one line.").
format_expected_actual(Expected, Actual) ->
    case dream_test@reporters@diff:should_diff(Expected, Actual) of
        true ->
            dream_test@reporters@diff:format(Expected, Actual, ~"        ", false);

        false ->
            erlang:list_to_binary([~"        Expected: ", Expected, ~"\n", ~"        Actual:   ", Actual, ~"\n"])
    end.

-spec format_failure_payload(gleam@option:option(dream_test@types:failure_payload())) -> binary().
format_failure_payload(Payload) ->
    case Payload of
        {some, {equality_failure, Actual, Expected}} ->
            format_expected_actual(Expected, Actual);

        {some, {snapshot_failure, _, _, Snapshot_path, true}} ->
            <<<<"        Snapshot missing: "/utf8, Snapshot_path/binary>>/binary, "\n"/utf8>>;

        {some, {snapshot_failure, Actual@1, Expected@1, Snapshot_path@1, false}} ->
            <<<<<<"        Snapshot: "/utf8, Snapshot_path@1/binary>>/binary, "\n"/utf8>>/binary, (format_expected_actual(Expected@1, Actual@1))/binary>>;

        _ ->
            ~""
    end.

-spec labelled_line(binary(), binary()) -> binary().
-doc(~" One labelled value of a failure. Each line of the value after the first
 starts at the column of the value, under its first line.").
labelled_line(Label, Value) ->
    <<<<Label/binary, (dream_test@internal@lines:continue_under(Value, dream_test@internal@lines:margin_after(Label)))/binary>>/binary, "\n"/utf8>>.

-spec format_failure_message(binary()) -> binary().
format_failure_message(Message) ->
    case Message of
        ~"" ->
            ~"";

        _ ->
            labelled_line(~"        Message: ", Message)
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

-spec format_step_line(gleam@option:option(dream_test@types:failure_payload())) -> binary().
-doc(~" The `Step:` line of a failure in a Gherkin step, or `\"\"`.").
format_step_line(Payload) ->
    case Payload of
        {some, {step_failure, Keyword, Text, File, Line, _}} ->
            labelled_line(~"        Step: ", <<<<<<Keyword/binary, " "/utf8>>/binary, Text/binary>>/binary, (step_place(File, Line))/binary>>);

        _ ->
            ~""
    end.

-spec format_one_failure(dream_test@types:assertion_failure()) -> binary().
format_one_failure(Failure) ->
    Header = erlang:list_to_binary([~"      ✗ ", erlang:element(2, Failure), ~"\n"]),
    Step_text = format_step_line(erlang:element(4, Failure)),
    Message_text = format_failure_message(erlang:element(3, Failure)),
    Payload_text = format_failure_payload(step_cause(erlang:element(4, Failure))),
    erlang:list_to_binary([Header, Step_text, Message_text, Payload_text]).

-spec format_all_failures(list(dream_test@types:assertion_failure()), binary()) -> binary().
format_all_failures(Failures, Accumulated) ->
    case Failures of
        [] ->
            Accumulated;

        [Failure | Rest] ->
            Formatted = format_one_failure(Failure),
            Updated = erlang:list_to_binary([Accumulated, Formatted]),
            format_all_failures(Rest, Updated)
    end.

-spec format_failure_details(dream_test@types:test_result()) -> binary().
format_failure_details(Result) ->
    case dream_test@types:is_failure(erlang:element(4, Result)) of
        true ->
            <<<<<<(format_all_failures(erlang:element(7, Result), ~""))/binary, "      Run it alone: "/utf8>>/binary, (dream_test@internal@only:command(dream_test@types:full_name(erlang:element(3, Result), erlang:element(2, Result))))/binary>>/binary, "\n"/utf8>>;

        false ->
            ~""
    end.

-spec title_indent(heading()) -> binary().
-doc(~" Two spaces under a title line, none when there is no title line.").
title_indent(Heading) ->
    case erlang:element(2, Heading) of
        {some, _} ->
            ~"  ";

        none ->
            ~""
    end.

-spec scenario_indent(heading()) -> binary().
-doc(~" Two more spaces under a Rule heading.").
scenario_indent(Heading) ->
    case erlang:element(3, Heading) of
        {some, _} ->
            <<(title_indent(Heading))/binary, "  "/utf8>>;

        none ->
            title_indent(Heading)
    end.

-spec format_duration(integer()) -> binary().
format_duration(Duration_ms) ->
    case Duration_ms of
        Ms when Ms =< 0 ->
            ~"";

        Ms@1 ->
            <<<<" ("/utf8, (dream_test@timing:format_duration_ms(Ms@1))/binary>>/binary, ")"/utf8>>
    end.

-spec status_marker(dream_test@types:status()) -> binary().
status_marker(Status) ->
    case Status of
        passed ->
            ~"✓";

        failed ->
            ~"✗";

        skipped ->
            ~"-";

        pending ->
            ~"~";

        timed_out ->
            ~"!";

        setup_failed ->
            ~"⚠"
    end.

-spec format_scenario(dream_test@types:test_result(), heading()) -> binary().
format_scenario(Result, Heading) ->
    Scenario_name = erlang:element(2, Result),
    Marker = status_marker(erlang:element(4, Result)),
    Duration = format_duration(erlang:element(5, Result)),
    Scenario_line = erlang:list_to_binary([scenario_indent(Heading), ~"Scenario: ", Scenario_name, ~" ", Marker, Duration, ~"\n"]),
    Failure_text = format_failure_details(Result),
    erlang:list_to_binary([Scenario_line, Failure_text]).

-spec format_rule_heading(heading()) -> binary().
format_rule_heading(Heading) ->
    case erlang:element(3, Heading) of
        {some, Rule} ->
            erlang:list_to_binary([title_indent(Heading), Rule, ~"\n"]);

        none ->
            ~""
    end.

-spec format_title(gleam@option:option(binary())) -> binary().
format_title(Title) ->
    case Title of
        {some, Title@1} ->
            <<Title@1/binary, "\n"/utf8>>;

        none ->
            ~""
    end.

-spec format_heading_if_new(heading(), gleam@option:option(heading())) -> binary().
format_heading_if_new(Current, Previous) ->
    case Previous of
        {some, Previous@1} when Previous@1 =:= Current ->
            ~"";

        {some, Previous@2} when erlang:element(2, Previous@2) =:= erlang:element(2, Current) ->
            format_rule_heading(Current);

        _ ->
            erlang:list_to_binary([format_title(erlang:element(2, Current)), format_rule_heading(Current)])
    end.

-spec heading_of(dream_test@types:test_result()) -> heading().
-doc(~" The headings of a result. The Feature and the Rule come from the result
 kind, never from the position of a group.").
heading_of(Result) ->
    {Groups, Rule} = case erlang:element(8, Result) of
        {gherkin_scenario, _, _, {some, Rule@1}} ->
            {gleam@list:take(erlang:element(3, Result), erlang:length(erlang:element(3, Result)) - 1), {some, Rule@1}};

        _ ->
            {erlang:element(3, Result), none}
    end,
    Title = case {erlang:element(8, Result), Groups} of
        {{gherkin_scenario, _, {some, Feature}, _}, _} ->
            {some, <<"Feature: "/utf8, Feature/binary>>};

        {_, []} ->
            none;

        {_, _} ->
            {some, gleam@string:join(Groups, ~" > ")}
    end,
    {heading, Title, Rule}.

-spec format_all_results(list(dream_test@types:test_result()), gleam@option:option(heading()), binary()) -> binary().
format_all_results(Results, Previous, Accumulated) ->
    case Results of
        [] ->
            Accumulated;

        [Result | Rest] ->
            Heading = heading_of(Result),
            Heading_text = format_heading_if_new(Heading, Previous),
            Scenario_text = format_scenario(Result, Heading),
            Updated = erlang:list_to_binary([Accumulated, Heading_text, Scenario_text]),
            format_all_results(Rest, {some, Heading}, Updated)
    end.

-spec format_scenarios(list(dream_test@types:test_result())) -> binary().
-doc(~" Format test results as Gherkin feature and scenario lines, with no
 summary.

 The headings come from the result kind, not from the place or the name
 of a group. A scenario in the group of its Feature
 (`GherkinScenario(feature: Some(name), ..)`) prints under the heading
 `Feature: <name>`. Any other result, such as a scenario of
 `steps.Scenarios` (`feature: None`) or a unit test, prints under
 its groups joined with ` > `, for example `Shop > Billing`, and under
 no heading when it has no group. For a scenario inside a Rule
 (`GherkinScenario(rule: Some(rule), ..)`), the Rule prints as a heading
 under the first heading, and the scenarios of the Rule indent two more
 spaces. So a Feature named `Rule: refunds` prints as
 `Feature: Rule: refunds`.

 `format` gives these lines, then an empty line and the summary line.
 Use `format_scenarios` when you write your own summary, for example in a
 reporter that shows unit tests and Gherkin scenarios together with one
 summary for all of them. The BDD reporter does this.

 ## Example

 ### Format only the scenario lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/gherkin/format_scenarios.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/gherkin as gherkin_reporter
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{GherkinScenario, Passed, TestResult}
 import dream_test/unit.{describe, it}
 import gleam/option.{None, Some}

 pub fn tests() -> TestSuite {
   describe(\"Gherkin scenario lines\", [
     it(\"format_scenarios gives the lines without a summary\", fn() {
       let result =
         TestResult(
           name: \"Adding items\",
           groups: [\"Shopping Cart\"],
           status: Passed,
           duration_ms: 0,
           tags: [],
           failures: [],
           kind: GherkinScenario(
             scenario_id: \"cart\",
             feature: Some(\"Shopping Cart\"),
             rule: None,
           ),
         )

       gherkin_reporter.format_scenarios([result])
       |> should
       |> be_equal(\"Feature: Shopping Cart\\n  Scenario: Adding items ✓\\n\")
       |> or_fail_with(\"expected one feature line and one scenario line\")
     }),
   ])
 }
 ```

 ## Parameters

 - `results`: The test results to format, in run order

 ## Returns

 The feature and scenario lines as a `String`. Each line ends with `\\n`.
 An empty list gives `\"\"`.").
format_scenarios(Results) ->
    format_all_results(Results, none, ~"").

-spec format(dream_test@types:run_report()) -> binary().
-doc(~" Format test results as a Gherkin-style report string.

 Returns the complete report including:
 - Feature name as header
 - Scenario names with status markers
 - Summary with scenario counts

 Use this when you need the report as a string.

 ## Example

 ### Format a Gherkin report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/gherkin/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/gherkin as gherkin_reporter
 import dream_test/types.{
   type AssertionResult, type TestResult, GherkinScenario, Passed, TestResult,
 }
 import gleam/option.{None, Some}

 pub fn scenario_result() -> TestResult {
   TestResult(
     name: \"Adding items\",
     groups: [\"Shopping Cart\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: GherkinScenario(
       scenario_id: \"cart\",
       feature: Some(\"Shopping Cart\"),
       rule: None,
     ),
   )
 }

 pub fn report_shows_the_feature_and_scenario() -> Result(
   AssertionResult,
   String,
 ) {
   gherkin_reporter.format(
     types.run_report(
       tests: [scenario_result()],
       hook_failures: [],
       reporter_crashes: [],
     ),
   )
   |> should
   |> be_equal(
     \"Feature: Shopping Cart\\n  Scenario: Adding items ✓\\n\\nSummary: 1 run, 0 failed, 1 passed in 0ms\\n\",
   )
   |> or_fail_with(\"expected the formatted report\")
 }
 ```

 ## Parameters

 - `report`: The run report to format: the test results and the
   hook failures

 ## Returns

 The formatted report as a `String`.").
format(Report) ->
    Summary_text = dream_test@reporters@summary:format(Report),
    Teardown_text = case dream_test@types:report_hook_failures(Report) of
        [] ->
            ~"";

        _ ->
            <<"\n"/utf8, (dream_test@reporters@hook_failures:format(dream_test@types:report_hook_failures(Report)))/binary>>
    end,
    erlang:list_to_binary([format_scenarios(dream_test@types:report_tests(Report)), Teardown_text, ~"\n", Summary_text]).

-spec report(dream_test@types:run_report(), fun((binary()) -> nil)) -> dream_test@types:run_report().
-doc(~" Print test results using a provided writer function.

 This is the main entry point for Gherkin test runs.

 ## Example

 ### Print a Gherkin report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/gherkin/report.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/gherkin as gherkin_reporter
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn tests() -> TestSuite {
   describe(\"Shopping Cart\", [
     it(\"adds items\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   let report = runner.new([tests()]) |> runner.run()
   gherkin_reporter.report(report, io.print)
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

-spec is_gherkin_result(dream_test@types:test_result()) -> boolean().
-doc(~" Check if a TestResult is from a Gherkin test.

 Useful for filtering or routing results to the appropriate reporter.

 ## Example

 ### Check that a result is a Gherkin scenario <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/gherkin/is_gherkin_result.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/gherkin as gherkin_reporter
 import dream_test/types.{
   type AssertionResult, type TestResult, GherkinScenario, Passed, TestResult,
 }
 import gleam/option.{None, Some}

 pub fn scenario_result() -> TestResult {
   TestResult(
     name: \"Adding items\",
     groups: [\"Shopping Cart\"],
     status: Passed,
     duration_ms: 0,
     tags: [],
     failures: [],
     kind: GherkinScenario(
       scenario_id: \"cart\",
       feature: Some(\"Shopping Cart\"),
       rule: None,
     ),
   )
 }

 pub fn scenario_is_a_gherkin_result() -> Result(AssertionResult, String) {
   gherkin_reporter.is_gherkin_result(scenario_result())
   |> should
   |> be_equal(True)
   |> or_fail_with(\"expected True for gherkin results\")
 }
 ```

 ## Parameters

 - `result`: A single `TestResult` to inspect

 ## Returns

 `True` when `result.kind` is `GherkinScenario(..)`, otherwise `False`.").
is_gherkin_result(Result) ->
    case erlang:element(8, Result) of
        {gherkin_scenario, _, _, _} ->
            true;

        _ ->
            false
    end.

