-module(dream_test@reporters@hook_failures).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([format/1, format_in_color/1]).
-moduledoc(~" The section of a report that lists the teardown hooks that failed and
 the setups that stopped.

 A hook failure is not a test result, so the BDD and Gherkin
 reporters show it in its own section, after the test results and before
 the summary line. Use this module in a custom reporter to show the same
 section.

 ### Format the hook failure section <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/hook_failures/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/hook_failures
 import dream_test/types.{type RunReport}

 pub fn hook_failure_section(report: RunReport) -> String {
   hook_failures.format(types.report_hook_failures(report))
   // -> \"Setup and teardown failures:\\n  after_all in Database\\n    could not drop the schema\\n\"
 }
 ```").

-spec not_run_name(list(binary())) -> binary().
-doc(~" The full name of a test that did not run, indented under its heading.").
not_run_name(Full_name) ->
    <<"  "/utf8, (gleam@string:join(Full_name, ~" > "))/binary>>.

-spec not_run_lines(list(list(binary()))) -> list(binary()).
-doc(~" The lines that name the tests that a stopped setup did not run, or no
 line when it did not skip a test.").
not_run_lines(Not_run) ->
    case Not_run of
        [] ->
            [];

        _ ->
            [~"These tests had not started and were not run:" | gleam@list:map(Not_run, fun not_run_name/1)]
    end.

-spec quoted_path(list(binary())) -> binary().
quoted_path(Path) ->
    case Path of
        [] ->
            ~"";

        _ ->
            <<<<" in \""/utf8, (gleam@string:join(Path, ~" > "))/binary>>/binary, "\""/utf8>>
    end.

-spec detail_line(binary()) -> binary().
-doc(~" One detail line of a failure, indented under its first line. Each line
 of a detail of more than one line keeps the indent.").
detail_line(Detail) ->
    <<<<"    "/utf8, (dream_test@internal@lines:continue_under(Detail, ~"    "))/binary>>/binary, "\n"/utf8>>.

-spec failure_lines(boolean(), binary(), list(binary())) -> binary().
-doc(~" The first line of a failure in red, then each detail line.").
failure_lines(Color, Title, Details) ->
    erlang:list_to_binary([~"  ", dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Title), ~"\n" | gleam@list:map(Details, fun detail_line/1)]).

-spec with_path(binary(), list(binary())) -> binary().
with_path(Name, Path) ->
    case Path of
        [] ->
            Name;

        _ ->
            <<<<Name/binary, " in "/utf8>>/binary, (gleam@string:join(Path, ~" > "))/binary>>
    end.

-spec format_failure(boolean(), dream_test@types:hook_failure()) -> binary().
format_failure(Color, Failure) ->
    case Failure of
        {teardown_failed, Hook, Path, Message} ->
            failure_lines(Color, with_path(dream_test@types:teardown_hook_name(Hook), Path), [Message]);

        {setup_stopped, Setup, Path@1, Reason, Not_run} ->
            failure_lines(Color, <<<<<<<<(dream_test@types:setup_hook_name(Setup))/binary, (quoted_path(Path@1))/binary>>/binary, " stopped: the process that keeps its setup alive exited with "/utf8>>/binary, Reason/binary>>/binary, "."/utf8>>, not_run_lines(Not_run))
    end.

-spec format_failures(boolean(), list(dream_test@types:hook_failure())) -> list(binary()).
-doc(~" The text of each failure, in order.").
format_failures(Color, Failures) ->
    case Failures of
        [] ->
            [];

        [Failure | Rest] ->
            [format_failure(Color, Failure) | format_failures(Color, Rest)]
    end.

-spec format_section(list(dream_test@types:hook_failure()), boolean()) -> binary().
format_section(Failures, Color) ->
    case Failures of
        [] ->
            ~"";

        _ ->
            erlang:list_to_binary([dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:bold/1, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, ~"Setup and teardown failures:")), ~"\n" | format_failures(Color, Failures)])
    end.

-spec format(list(dream_test@types:hook_failure())) -> binary().
-doc(~" Format the setup and teardown failures of a run without colour.

 A failed teardown hook has a line with the hook name and its path (the
 group names, and the test name last for a per-test hook; left out for a
 hook of the whole run), and a line with the message. A
 setup that stopped (`SetupStopped`) has the line
 `<setup hook> in \"<path>\" stopped: the process that keeps its setup
 alive exited with <reason>.` For the whole run, `in \"<path>\"` is left
 out. When the setup did not run some tests, the line
 `These tests had not started and were not run:` follows, then the full
 name of each test, with its names joined by ` > `.

 ## Parameters

 - `failures`: the hook failures of the run, for example from
   `types.report_hook_failures`

 ## Returns

 A header line and the lines of each failure, or `\"\"` when `failures` is
 empty.

 ## Example

 ### Format a setup that stopped <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/hook_failures/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/hook_failures
 import dream_test/types

 pub fn stopped_setup_section() -> String {
   hook_failures.format([
     types.SetupStopped(
       setup: types.BeforeAllHook,
       path: [\"root\"],
       reason: \"Boom\",
       not_run: [[\"root\", \"b\"], [\"root\", \"c\"]],
     ),
   ])
   // -> \"Setup and teardown failures:\\n  before_all in \\\"root\\\" stopped: the process that keeps its setup alive exited with Boom.\\n    These tests had not started and were not run:\\n      root > b\\n      root > c\\n\"
 }
 ```").
format(Failures) ->
    format_section(Failures, false).

-spec format_in_color(list(dream_test@types:hook_failure())) -> binary().
-doc(~" Format the setup and teardown failures of a run with ANSI colour codes.

 The header is bold red, and the first line of each failure is red. The
 text is the same as the text of `format`.

 ## Parameters

 - `failures`: the hook failures of the run

 ## Returns

 A header line and the lines of each failure, or `\"\"` when `failures` is
 empty.

 ## Example

 ### Print the hook failures in color <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/hook_failures/format_in_color.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/hook_failures
 import dream_test/types.{type RunReport}
 import gleam/io

 pub fn print_hook_failures_in_color(report: RunReport) -> Nil {
   io.print(hook_failures.format_in_color(types.report_hook_failures(report)))
 }
 ```").
format_in_color(Failures) ->
    format_section(Failures, true).

