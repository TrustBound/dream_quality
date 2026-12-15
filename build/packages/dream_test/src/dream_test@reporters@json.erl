-module(dream_test@reporters@json).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, pretty/1, format/1, format_pretty/1, render/2, report/2, report_pretty/2]).
-moduledoc(~" JSON test reporter for dream_test.

 This reporter outputs test results as JSON for CI/CD integration,
 test aggregation, and tooling.

 The JSON object includes:

 - `version`: schema version
 - `timestamp_ms`: when the report was created
 - `duration_ms`: total duration (sum of test durations)
 - `system`: `os`, `otp_version`, and `gleam_stdlib_version`, the
   version of the `gleam_stdlib` package that the tests run with, or
   `\"unknown\"` when the `gleam_stdlib` application is not loaded. The
   report does not give the version of the Gleam compiler, because the
   compiled code does not record it.
 - `summary`: counts by status (`total`, `passed`, `failed`, `skipped`,
   `pending`, `timed_out`, `setup_failed`), `teardown_failed`, the
   number of teardown hooks that failed, and `setup_stopped`, the number
   of setups whose process stopped
 - `tests`: per-test details (name, full_name, only_path, run_alone,
   status, duration_ms, tags, kind, failures). `only_path` is the path
   of the test for `gleam test -- --only`, and `run_alone` is the
   command that runs only this test. `kind` is `\"unit\"` or `\"gherkin:<scenario id>\"`. The
   scenario id ends with a number that is unique in the run and changes
   from run to run, so do not compare `kind` of a Gherkin test between
   runs: use `full_name`. Only a Gherkin test has `feature` and `rule`,
   after `kind`. `feature` is the name of its Feature, for example
   `\"Cart\"`, or `null` for a scenario in no Feature group (the scenarios
   of `steps.Scenarios`). `rule` is the name of its Rule group, for
   example `\"Rule: Stock\"`, or `null` for a scenario outside a Rule.
 - `hook_failures`: one object for each teardown hook that failed
   and each setup that stopped, in the order that they happened. Each object
   has `kind`, `hook`, `path` and `message`:
   - `kind` `\"teardown_failed\"`: a teardown hook failed. `hook` is
     `\"after_each_test\"`, `\"after_each\"`, `\"after_all\"`,
     `\"after_each_suite\"`, `\"after_all_suites\"` or `\"context teardown\"`
     (the teardown of a tree with a context setup). `path` is a list of
     names: the group names from the top, and the test name last for
     a per-test hook. It is the full test name for `after_each` and
     `after_each_test`, the group path for `after_all`, the suite name
     for `after_each_suite`, the group path of the tree for
     `context teardown`, and `[]` for `after_all_suites`. `message` is
     the error message or the crash text.
   - `kind` `\"setup_stopped\"`: the process that keeps a setup alive
     exited while its tests ran. `hook` is the setup hook:
     `\"before_all\"`, `\"before_each_suite\"`, `\"before_all_suites\"` or
     `\"context setup\"`. `path` is the group path for `before_all`, the
     suite name for `before_each_suite`, the group path of the tree for
     `context setup`, `[]` for `before_all_suites`. `message` is the
     exit reason of the process. Only this kind has `not_run`: the
     tests that had not started when the setup stopped, so they were
     not run. Each one is its `full_name` list, as in `tests`.

 The schema version is `\"2.0\"`. Version `\"1.0\"` had no `teardown_failed`
 or `setup_stopped` count and no `hook_failures` list: a failed teardown hook was a
 test with a name such as `<after_all>` in `tests`.

 ## Usage

 ### Print a JSON report at the end of the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn tests() -> TestSuite {
   describe(\"JSON Reporter\", [
     it(\"outputs JSON format\", fn() {
       // The json reporter prints machine-readable JSON at the end of the run.
       Ok(succeed())
     }),
     it(\"includes test metadata\", fn() {
       // JSON output includes name, full_name, status, duration, tags
       Ok(succeed())
     }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([json.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```").

-spec new() -> dream_test@reporters@types:results_reporter().
-doc(~" Create a JSON results reporter (printed at the end of the run).

 ## Example

 ### Print the JSON report at the end of the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([json.new()])
   |> runner.run()
 }
 ```").
new() ->
    {json, {json_reporter_config, false}}.

-spec pretty(dream_test@reporters@types:results_reporter()) -> dream_test@reporters@types:results_reporter().
-doc(~" Enable pretty-printed JSON output.

 ## Example

 ### Print pretty JSON at the end of the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/pretty.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([json.new() |> json.pretty()])
   |> runner.run()
 }
 ```").
pretty(Reporter) ->
    case Reporter of
        {json, _} ->
            {json, {json_reporter_config, true}};

        Other ->
            Other
    end.

-spec full_name_json(list(binary())) -> gleam@json:json().
full_name_json(Full_name) ->
    gleam@json:array(Full_name, fun gleam@json:string/1).

-spec hook_failure_fields(binary(), binary(), list(binary()), binary()) -> list({binary(), gleam@json:json()}).
hook_failure_fields(Kind, Hook, Path, Message) ->
    [{~"kind", gleam@json:string(Kind)}, {~"hook", gleam@json:string(Hook)}, {~"path", gleam@json:array(Path, fun gleam@json:string/1)}, {~"message", gleam@json:string(Message)}].

-spec build_hook_failure_json(dream_test@types:hook_failure()) -> gleam@json:json().
build_hook_failure_json(Failure) ->
    case Failure of
        {teardown_failed, Hook, Path, Message} ->
            gleam@json:object(hook_failure_fields(~"teardown_failed", dream_test@types:teardown_hook_name(Hook), Path, Message));

        {setup_stopped, Setup, Path@1, Reason, Not_run} ->
            gleam@json:object(lists:append(hook_failure_fields(~"setup_stopped", dream_test@types:setup_hook_name(Setup), Path@1, Reason), [{~"not_run", gleam@json:array(Not_run, fun full_name_json/1)}]))
    end.

-spec build_payload_fields(gleam@option:option(dream_test@types:failure_payload())) -> list({binary(), gleam@json:json()}).
build_payload_fields(Payload) ->
    case Payload of
        none ->
            [];

        {some, {equality_failure, Actual, Expected}} ->
            [{~"expected", gleam@json:string(Expected)}, {~"actual", gleam@json:string(Actual)}];

        {some, {boolean_failure, Actual@1, Expected@1}} ->
            [{~"expected", gleam@json:bool(Expected@1)}, {~"actual", gleam@json:bool(Actual@1)}];

        {some, {option_failure, Actual@2, Expected_some}} ->
            [{~"expected_some", gleam@json:bool(Expected_some)}, {~"actual", gleam@json:string(Actual@2)}];

        {some, {result_failure, Actual@3, Expected_ok}} ->
            [{~"expected_ok", gleam@json:bool(Expected_ok)}, {~"actual", gleam@json:string(Actual@3)}];

        {some, {collection_failure, Actual@4, Expected@2, Operation}} ->
            [{~"expected", gleam@json:string(Expected@2)}, {~"actual", gleam@json:string(Actual@4)}, {~"operation", gleam@json:string(Operation)}];

        {some, {comparison_failure, Actual@5, Expected@3, Operator}} ->
            [{~"expected", gleam@json:string(Expected@3)}, {~"actual", gleam@json:string(Actual@5)}, {~"comparison_operator", gleam@json:string(Operator)}];

        {some, {string_match_failure, Actual@6, Pattern, Operation@1}} ->
            [{~"pattern", gleam@json:string(Pattern)}, {~"actual", gleam@json:string(Actual@6)}, {~"operation", gleam@json:string(Operation@1)}];

        {some, {snapshot_failure, Actual@7, Expected@4, Snapshot_path, Is_missing}} ->
            [{~"expected", gleam@json:string(Expected@4)}, {~"actual", gleam@json:string(Actual@7)}, {~"snapshot_path", gleam@json:string(Snapshot_path)}, {~"is_missing", gleam@json:bool(Is_missing)}];

        {some, {custom_matcher_failure, Actual@8, Description}} ->
            [{~"actual", gleam@json:string(Actual@8)}, {~"description", gleam@json:string(Description)}];

        {some, {step_failure, Keyword, Text, File, Line, Cause}} ->
            [{~"step", gleam@json:object([{~"keyword", gleam@json:string(Keyword)}, {~"text", gleam@json:string(Text)}, {~"file", gleam@json:nullable(File, fun gleam@json:string/1)}, {~"line", gleam@json:nullable(Line, fun gleam@json:int/1)}])} | build_payload_fields(Cause)]
    end.

-spec build_failure_json(dream_test@types:assertion_failure()) -> gleam@json:json().
build_failure_json(Failure) ->
    Base_fields = [{~"operator", gleam@json:string(erlang:element(2, Failure))}, {~"message", gleam@json:string(erlang:element(3, Failure))}],
    Payload_fields = build_payload_fields(erlang:element(4, Failure)),
    gleam@json:object(lists:append(Base_fields, Payload_fields)).

-spec gherkin_fields(dream_test@types:test_kind()) -> list({binary(), gleam@json:json()}).
-doc(~" Only a Gherkin scenario has `feature` and `rule`: the name of its
 Feature, or `null` for a scenario in no Feature group, and the name of
 its Rule group, or `null` for a scenario outside a Rule.").
gherkin_fields(Kind) ->
    case Kind of
        {gherkin_scenario, _, Feature, Rule} ->
            [{~"feature", gleam@json:nullable(Feature, fun gleam@json:string/1)}, {~"rule", gleam@json:nullable(Rule, fun gleam@json:string/1)}];

        _ ->
            []
    end.

-spec kind_to_string(dream_test@types:test_kind()) -> binary().
kind_to_string(Kind) ->
    case Kind of
        unit ->
            ~"unit";

        {gherkin_scenario, Id, _, _} ->
            <<"gherkin:"/utf8, Id/binary>>
    end.

-spec status_to_string(dream_test@types:status()) -> binary().
status_to_string(Status) ->
    case Status of
        passed ->
            ~"passed";

        failed ->
            ~"failed";

        skipped ->
            ~"skipped";

        pending ->
            ~"pending";

        timed_out ->
            ~"timed_out";

        setup_failed ->
            ~"setup_failed"
    end.

-spec build_test_json(dream_test@types:test_result()) -> gleam@json:json().
build_test_json(Result) ->
    Names = dream_test@types:full_name(erlang:element(3, Result), erlang:element(2, Result)),
    gleam@json:object(lists:append([[{~"name", gleam@json:string(erlang:element(2, Result))}, {~"full_name", gleam@json:array(Names, fun gleam@json:string/1)}, {~"only_path", gleam@json:string(dream_test@internal@only:path(Names))}, {~"run_alone", gleam@json:string(dream_test@internal@only:command(Names))}, {~"status", gleam@json:string(status_to_string(erlang:element(4, Result)))}, {~"duration_ms", gleam@json:int(erlang:element(5, Result))}, {~"tags", gleam@json:array(erlang:element(6, Result), fun gleam@json:string/1)}, {~"kind", gleam@json:string(kind_to_string(erlang:element(8, Result)))}], gherkin_fields(erlang:element(8, Result)), [{~"failures", gleam@json:array(erlang:element(7, Result), fun build_failure_json/1)}]])).

-spec build_summary_json(dream_test@reporters@summary:counts()) -> gleam@json:json().
build_summary_json(Counts) ->
    gleam@json:object([{~"total", gleam@json:int(erlang:element(2, Counts))}, {~"passed", gleam@json:int(erlang:element(3, Counts))}, {~"failed", gleam@json:int(erlang:element(4, Counts))}, {~"skipped", gleam@json:int(erlang:element(5, Counts))}, {~"pending", gleam@json:int(erlang:element(6, Counts))}, {~"timed_out", gleam@json:int(erlang:element(7, Counts))}, {~"setup_failed", gleam@json:int(erlang:element(8, Counts))}, {~"teardown_failed", gleam@json:int(erlang:element(9, Counts))}, {~"setup_stopped", gleam@json:int(erlang:element(10, Counts))}]).

-spec build_system_json() -> gleam@json:json().
build_system_json() ->
    gleam@json:object([{~"os", gleam@json:string(dream_test_reporter_json_ffi:get_os())}, {~"otp_version", gleam@json:string(dream_test_reporter_json_ffi:get_otp_version())}, {~"gleam_stdlib_version", gleam@json:string(dream_test_reporter_json_ffi:get_gleam_stdlib_version())}]).

-spec build_report_json(dream_test@types:run_report()) -> gleam@json:json().
build_report_json(Report) ->
    Counts = dream_test@reporters@summary:count(Report),
    gleam@json:object([{~"version", gleam@json:string(~"2.0")}, {~"timestamp_ms", gleam@json:int(dream_test_reporter_json_ffi:get_timestamp_ms())}, {~"duration_ms", gleam@json:int(erlang:element(11, Counts))}, {~"system", build_system_json()}, {~"summary", build_summary_json(Counts)}, {~"tests", gleam@json:array(dream_test@types:report_tests(Report), fun build_test_json/1)}, {~"hook_failures", gleam@json:array(dream_test@types:report_hook_failures(Report), fun build_hook_failure_json/1)}]).

-spec format(dream_test@types:run_report()) -> binary().
-doc(~" Format test results as a compact JSON string.

 Returns the JSON on one line, with a newline at the end.

 ## Parameters

 - `report`: The run report to encode into the JSON report

 ## Returns

 A compact JSON string: one line, with a newline at the end.

 ## Example

 ### Format a report as JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}

 pub fn example_suite() -> TestSuite {
   describe(\"Example Suite\", [
     it(\"passes\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> String {
   let report = runner.new([example_suite()]) |> runner.run()
   json.format(report)
 }
 ```
").
format(Report) ->
    <<(begin
        _pipe = build_report_json(Report),
        gleam@json:to_string(_pipe)
    end)/binary, "\n"/utf8>>.

-spec codepoint_string(integer()) -> binary().
codepoint_string(Codepoint) ->
    gleam_stdlib:utf_codepoint_list_to_string([Codepoint]).

-spec codepoint_strings(binary()) -> list(binary()).
-doc(~" The code points of `input`, each one as a string. Graphemes would join
 a quote with a combining mark after it, so the quote would not open or
 close the JSON string.").
codepoint_strings(Input) ->
    gleam@list:map(gleam@string:to_utf_codepoints(Input), fun codepoint_string/1).

-spec spaces(integer()) -> binary().
spaces(Count) ->
    gleam@string:repeat(~" ", Count).

-spec prettify_chars(list(binary()), integer(), boolean(), binary()) -> binary().
prettify_chars(Chars, Indent, In_string, Acc) ->
    case Chars of
        [] ->
            Acc;

        [~"\\", Escaped | Rest] when In_string ->
            prettify_chars(Rest, Indent, true, <<<<Acc/binary, "\\"/utf8>>/binary, Escaped/binary>>);

        [~"\"" | Rest@1] ->
            prettify_chars(Rest@1, Indent, not In_string, <<Acc/binary, "\""/utf8>>);

        [Char | Rest@2] when In_string ->
            prettify_chars(Rest@2, Indent, true, <<Acc/binary, Char/binary>>);

        [~"{" | Rest@3] ->
            New_indent = Indent + 2,
            prettify_chars(Rest@3, New_indent, false, <<<<Acc/binary, "{\n"/utf8>>/binary, (spaces(New_indent))/binary>>);

        [~"}" | Rest@4] ->
            New_indent@1 = Indent - 2,
            prettify_chars(Rest@4, New_indent@1, false, <<<<<<Acc/binary, "\n"/utf8>>/binary, (spaces(New_indent@1))/binary>>/binary, "}"/utf8>>);

        [~"[", ~"]" | Rest@5] ->
            prettify_chars(Rest@5, Indent, false, <<Acc/binary, "[]"/utf8>>);

        [~"[" | Rest@6] ->
            New_indent@2 = Indent + 2,
            prettify_chars(Rest@6, New_indent@2, false, <<<<Acc/binary, "[\n"/utf8>>/binary, (spaces(New_indent@2))/binary>>);

        [~"]" | Rest@7] ->
            New_indent@3 = Indent - 2,
            prettify_chars(Rest@7, New_indent@3, false, <<<<<<Acc/binary, "\n"/utf8>>/binary, (spaces(New_indent@3))/binary>>/binary, "]"/utf8>>);

        [~"," | Rest@8] ->
            prettify_chars(Rest@8, Indent, false, <<<<Acc/binary, ",\n"/utf8>>/binary, (spaces(Indent))/binary>>);

        [~":" | Rest@9] ->
            prettify_chars(Rest@9, Indent, false, <<Acc/binary, ": "/utf8>>);

        [Char@1 | Rest@10] ->
            prettify_chars(Rest@10, Indent, false, <<Acc/binary, Char@1/binary>>)
    end.

-spec prettify_json(binary()) -> binary().
prettify_json(Input) ->
    prettify_chars(codepoint_strings(Input), 0, false, ~"").

-spec format_pretty(dream_test@types:run_report()) -> binary().
-doc(~" Format test results as pretty-printed JSON.

 Returns an indented, human-readable JSON string with 2-space indentation.

 ## Parameters

 - `report`: The run report to encode into the JSON report

 ## Returns

 A pretty-printed JSON string with 2-space indentation and a newline at
 the end.

 ## Example

 ### Format a report as indented JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/format_pretty.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}

 pub fn example_suite() -> TestSuite {
   describe(\"Example Suite\", [
     it(\"passes\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> String {
   let report = runner.new([example_suite()]) |> runner.run()
   json.format_pretty(report)
 }
 ```
").
format_pretty(Report) ->
    <<(begin
        _pipe = build_report_json(Report),
        _pipe@1 = gleam@json:to_string(_pipe),
        prettify_json(_pipe@1)
    end)/binary, "\n"/utf8>>.

-spec render(dream_test@reporters@types:json_reporter_config(), dream_test@types:run_report()) -> binary().
-doc(~" Render JSON output for a completed run.

 ## Example

 ### Render a report as compact JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/json
 import dream_test/reporters/types as reporter_types
 import dream_test/types.{type RunReport}

 pub fn render_compact_json(report: RunReport) -> String {
   json.render(
     config: reporter_types.JsonReporterConfig(pretty: False),
     report: report,
   )
 }
 ```").
render(Config, Report) ->
    {json_reporter_config, Pretty} = Config,
    case Pretty of
        true ->
            format_pretty(Report);

        false ->
            format(Report)
    end.

-spec report(dream_test@types:run_report(), fun((binary()) -> nil)) -> dream_test@types:run_report().
-doc(~" Print test results as JSON using a provided writer function.

 This is the main entry point for JSON reporting. The writer function
 receives the JSON string and can print it, log it, or write it to a file.

 ## Parameters

 - `report`: The run report to encode and write
 - `write`: Output sink for the JSON string (for example `io.print`)

 ## Returns

 Returns the input `report` unchanged, enabling pipeline composition.

 ## Example

 ### Print a report as JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/report.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn example_suite() -> TestSuite {
   describe(\"Example Suite\", [
     it(\"passes\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   let report = runner.new([example_suite()]) |> runner.run()
   report |> json.report(io.print)
 }
 ```").
report(Report, Write) ->
    Write(format(Report)),
    Report.

-spec report_pretty(dream_test@types:run_report(), fun((binary()) -> nil)) -> dream_test@types:run_report().
-doc(~" Print test results as pretty-printed JSON using a provided writer function.

 Same as `report` but with indented, human-readable output.

 ## Parameters

 - `report`: The run report to encode and write
 - `write`: Output sink for the JSON string (for example `io.print`)

 ## Returns

 Returns the input `report` unchanged, enabling pipeline composition.

 ## Example

 ### Print a report as indented JSON <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/json/report_pretty.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/json
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn example_suite() -> TestSuite {
   describe(\"Example Suite\", [
     it(\"passes\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   let report = runner.new([example_suite()]) |> runner.run()
   report |> json.report_pretty(io.print)
 }
 ```
").
report_pretty(Report, Write) ->
    Write(format_pretty(Report)),
    Report.

