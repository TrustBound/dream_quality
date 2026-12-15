-module(dream_test@discover).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, from_path/2, tests/1, list_modules/1, load/1, to_suites/1, to_suite/2]).
-export_type([test_discovery/0, load_result/0]).
-moduledoc(~" Test module discovery for Dream Test.

 This module provides an ergonomic way to discover test modules at runtime
 (compiled `.beam` modules) and load their `tests/0` suites without having to
 manually import every module.

 ## Mental model

 - You provide one or more **module path globs** (e.g. `\"unit/**_test.gleam\"`).
 - Dream Test finds matching modules under `./test/` that export `tests/0`.
 - It calls `tests/0` to get `TestSuite` values.
 - A module can return any suite: from `unit`, from `unit_context` with
   its own context, or a Gherkin feature. Each suite keeps its own
   context and setup.

 ## Example

 ### Discover test modules and run them <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover.{from_path, to_suites}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suites =
     discover.new()
     |> from_path(\"snippets/unit/**.gleam\")
     |> to_suites()

   runner.new(suites)
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```

 <sub>Note: discovery requires compiled BEAM modules.</sub>").

-opaque test_discovery() :: {test_discovery, list(binary())}.

-type load_result() :: {load_result, list(dream_test@suite:test_suite()), list(binary())}.

-spec new() -> test_discovery().
-doc(~" Create an empty discovery builder.

 Most users will start with `tests(pattern)` instead.

 ## Returns

 A new empty `TestDiscovery`.

 ## Example

 ### Start an empty discovery and add a pattern <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover.{from_path, to_suites}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suites =
     discover.new()
     |> from_path(\"snippets/unit/**.gleam\")
     |> to_suites()

   runner.new(suites)
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```").
new() ->
    {test_discovery, []}.

-spec from_path(test_discovery(), binary()) -> test_discovery().
-doc(~" Add a glob pattern to the discovery set.

 You can call this multiple times to build up a list of globs.

 ## Parameters

 - `discovery`: The current discovery builder
 - `pattern`: A slash-separated module path glob (the `.gleam` extension is optional)

 ## Returns

 A new `TestDiscovery` with the pattern appended.

 ## Example

 ### Add a pattern to a discovery <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover.{from_path, to_suites}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suites =
     discover.new()
     |> from_path(\"snippets/unit/**.gleam\")
     |> to_suites()

   runner.new(suites)
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```").
from_path(Discovery, Pattern) ->
    {test_discovery, lists:append(erlang:element(2, Discovery), [Pattern])}.

-spec tests(binary()) -> test_discovery().
-doc(~" Start discovering tests matching a module path glob pattern.

 The pattern is written using slash-separated module paths and may include
 `*` / `**` globs. The `.gleam` extension is optional.

 Examples:
 - `\"unit/**_test.gleam\"`
 - `\"unit/errors/**_test.gleam\"`
 - `\"dream_test/**_test.gleam\"`

 ## Parameters

 - `pattern`: A slash-separated module path glob (the `.gleam` extension is optional)

 ## Returns

 A new `TestDiscovery` initialized with the pattern.

 ## Example

 ### Discover the tests of one pattern <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/tests_pattern.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suites =
     discover.tests(\"snippets/unit/**.gleam\")
     |> discover.to_suites()

   runner.new(suites)
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```").
tests(Pattern) ->
    _pipe = new(),
    from_path(_pipe, Pattern).

-spec format_discover_error(binary(), binary()) -> binary().
format_discover_error(Pattern, Message) ->
    <<<<Pattern/binary, ": "/utf8>>/binary, Message/binary>>.

-spec add_unique_error(list(binary()), binary()) -> list(binary()).
-doc(~" Add an error that is not in the list yet. Two patterns can match the
 same module, and its load error is reported one time, as the module is
 found one time.").
add_unique_error(Errors_rev, Error) ->
    case gleam@list:contains(Errors_rev, Error) of
        true ->
            Errors_rev;

        false ->
            [Error | Errors_rev]
    end.

-spec unloaded_modules(list({ok, binary()} | {error, binary()})) -> list(binary()).
-doc(~" The error of each found module that does not load.").
unloaded_modules(Found) ->
    case Found of
        [] ->
            [];

        [{ok, _} | Rest] ->
            unloaded_modules(Rest);

        [{error, Message} | Rest@1] ->
            [Message | unloaded_modules(Rest@1)]
    end.

-spec add_unique_modules_next(binary(), list(binary()), list(binary()), list(binary())) -> {list(binary()), list(binary())}.
add_unique_modules_next(Module_name, Rest, Seen, Acc_rev) ->
    case gleam@list:contains(Seen, Module_name) of
        true ->
            add_unique_modules(Rest, Seen, Acc_rev);

        false ->
            add_unique_modules(Rest, [Module_name | Seen], [Module_name | Acc_rev])
    end.

-spec add_unique_modules(list(binary()), list(binary()), list(binary())) -> {list(binary()), list(binary())}.
add_unique_modules(Modules, Seen, Acc_rev) ->
    case Modules of
        [] ->
            {Seen, Acc_rev};

        [M | Rest] ->
            add_unique_modules_next(M, Rest, Seen, Acc_rev)
    end.

-spec ensure_beam_extension(binary()) -> binary().
ensure_beam_extension(Path) ->
    case gleam_stdlib:string_ends_with(Path, ~".beam") of
        true ->
            Path;

        false ->
            <<Path/binary, ".beam"/utf8>>
    end.

-spec replace_gleam_extension(binary()) -> binary().
replace_gleam_extension(Path) ->
    _pipe = Path,
    gleam@string:replace(_pipe, ~".gleam", ~".beam").

-spec to_beam_glob(binary()) -> binary().
to_beam_glob(Pattern) ->
    Normalized = begin
        _pipe = Pattern,
        _pipe@1 = gleam@string:trim(_pipe),
        gleam@string:replace(_pipe@1, ~"/", ~"@")
    end,
    Flattened = begin
        _pipe@2 = Normalized,
        gleam@string:replace(_pipe@2, ~"**", ~"*")
    end,
    case gleam_stdlib:string_ends_with(Flattened, ~".gleam") of
        true ->
            replace_gleam_extension(Flattened);

        false ->
            ensure_beam_extension(Flattened)
    end.

-spec discover_all_modules_loop_next(binary(), list(binary()), list(binary()), list(binary()), list(binary())) -> {list(binary()), list(binary())}.
discover_all_modules_loop_next(Pattern, Rest, Seen, Acc_rev, Errors_rev) ->
    Beam_glob = to_beam_glob(Pattern),
    case dream_test_test_discovery_ffi:discover_test_modules(Beam_glob) of
        {ok, []} ->
            discover_all_modules_loop(Rest, Seen, Acc_rev, [format_discover_error(Pattern, ~"no test module matches the pattern") | Errors_rev]);

        {ok, Found} ->
            {Seen2, Acc2} = add_unique_modules(gleam@result:values(Found), Seen, Acc_rev),
            discover_all_modules_loop(Rest, Seen2, Acc2, gleam@list:fold(unloaded_modules(Found), Errors_rev, fun add_unique_error/2));

        {error, Message} ->
            discover_all_modules_loop(Rest, Seen, Acc_rev, [format_discover_error(Pattern, Message) | Errors_rev])
    end.

-spec discover_all_modules_loop(list(binary()), list(binary()), list(binary()), list(binary())) -> {list(binary()), list(binary())}.
discover_all_modules_loop(Patterns, Seen, Acc_rev, Errors_rev) ->
    case Patterns of
        [] ->
            {lists:reverse(Acc_rev), lists:reverse(Errors_rev)};

        [Pattern | Rest] ->
            discover_all_modules_loop_next(Pattern, Rest, Seen, Acc_rev, Errors_rev)
    end.

-spec discover_all_modules(list(binary())) -> {list(binary()), list(binary())}.
discover_all_modules(Patterns) ->
    discover_all_modules_loop(Patterns, [], [], []).

-spec list_modules(test_discovery()) -> {ok, list(binary())} | {error, binary()}.
-doc(~" List module names discovered for the configured pattern.

 This returns the discovered module names (as strings) or an aggregated error
 message if discovery failed. A pattern that matches no test module, and a
 test module that does not load, are errors (see `load` for the texts).

 ## Parameters

 - `discovery`: The configured discovery builder

 ## Returns

 - `Ok(modules)`: A list of discovered module names
 - `Error(message)`: A human-readable error message (may contain multiple causes)

 ## Example

 ### List the discovered modules <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/list_modules.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover

 pub fn main() -> Result(List(String), String) {
   discover.tests(\"snippets/unit/**.gleam\")
   |> discover.list_modules()
 }
 ```").
list_modules(Discovery) ->
    {Modules, Errors} = discover_all_modules(erlang:element(2, Discovery)),
    case Errors of
        [] ->
            {ok, Modules};

        _ ->
            {error, gleam@string:join(Errors, ~"; ")}
    end.

-spec format_load_error(binary(), binary()) -> binary().
format_load_error(Module_name, Message) ->
    <<<<Module_name/binary, ": "/utf8>>/binary, Message/binary>>.

-spec load_suites_from_modules_next(binary(), list(binary()), list(dream_test@suite:test_suite()), list(binary())) -> load_result().
load_suites_from_modules_next(Module_name, Rest, Suites_rev, Errors_rev) ->
    case dream_test_test_discovery_ffi:call_tests(Module_name) of
        {ok, Suite} ->
            load_suites_from_modules(Rest, [dream_test@suite:with_source(Suite, Module_name) | Suites_rev], Errors_rev);

        {error, Message} ->
            load_suites_from_modules(Rest, Suites_rev, [format_load_error(Module_name, Message) | Errors_rev])
    end.

-spec load_suites_from_modules(list(binary()), list(dream_test@suite:test_suite()), list(binary())) -> load_result().
load_suites_from_modules(Module_names, Suites_rev, Errors_rev) ->
    case Module_names of
        [] ->
            {load_result, lists:reverse(Suites_rev), lists:reverse(Errors_rev)};

        [Module_name | Rest] ->
            load_suites_from_modules_next(Module_name, Rest, Suites_rev, Errors_rev)
    end.

-spec load(test_discovery()) -> load_result().
-doc(~" Load discovered suites and return both suites and errors.

 This never panics; discovery errors are returned in `LoadResult.errors`.
 Each error starts with the pattern or the module name and `: `, then
 the cause:

 - `<pattern>: no test module matches the pattern` when no test module
   matches a pattern, so a wrong pattern never gives a run that passes
   with no tests;
 - `<pattern>: cannot search for test modules: <class>:<reason>` for a
   pattern that cannot be searched;
 - `<module>: cannot load the module: <reason>` for a test module whose
   beam file does not load;
 - `<module>: tests() crashed: <class>:<reason>` when `tests()` crashes;
 - `<module>: tests() did not return a test suite: <value>` when its
   value is not a test suite.

 ## Parameters

 - `discovery`: The configured discovery builder

 ## Returns

 A `LoadResult` with:
 - `suites`: successfully loaded `TestSuite` values
 - `errors`: discovery or load errors (as strings)

 ## Example

 ### Load the suites and the errors <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/load.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover.{type LoadResult}

 pub fn main() -> LoadResult {
   discover.tests(\"snippets/unit/**.gleam\")
   |> discover.load()
 }
 ```").
load(Discovery) ->
    {Module_names, Discover_errors} = discover_all_modules(erlang:element(2, Discovery)),
    {load_result, Suites, Load_errors} = load_suites_from_modules(Module_names, [], []),
    {load_result, Suites, lists:append(Discover_errors, Load_errors)}.

-spec discovery_error_assertion() -> dream_test@types:assertion_result().
discovery_error_assertion() ->
    {assertion_failed, {assertion_failure, ~"discover", ~"Failed to discover/load test modules (see test name for details)", none}}.

-spec discovery_error_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
discovery_error_run() ->
    {ok, discovery_error_assertion()}.

-spec error_to_node(binary()) -> dream_test@types:node_(nil).
error_to_node(Error) ->
    {test, <<"Discovery Error: "/utf8, Error/binary>>, [~"discovery-error"], unit, {no_input, fun discovery_error_run/0}, none, none}.

-spec errors_to_nodes(list(binary()), list(dream_test@types:node_(nil))) -> list(dream_test@types:node_(nil)).
errors_to_nodes(Errors, Acc_rev) ->
    case Errors of
        [] ->
            lists:reverse(Acc_rev);

        [Error | Rest] ->
            errors_to_nodes(Rest, [error_to_node(Error) | Acc_rev])
    end.

-spec errors_suite(list(binary())) -> dream_test@suite:test_suite().
errors_suite(Errors) ->
    dream_test@suite:from_tree({tree, nil, ~"Discovery Errors", [~"discovery-error"], errors_to_nodes(Errors, [])}).

-spec to_suites(test_discovery()) -> list(dream_test@suite:test_suite()).
-doc(~" Load discovered suites and return them as a list.

 Any discovery/load errors are converted into failing unit tests tagged with
 `\"discovery-error\"`, so missing coverage is visible.

 ## Parameters

 - `discovery`: The configured discovery builder

 ## Returns

 A list of suites. If any errors occurred, an additional failing suite tagged
 `\"discovery-error\"` is appended.

 ## Example

 ### Run the discovered suites <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover.{from_path, to_suites}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suites =
     discover.new()
     |> from_path(\"snippets/unit/**.gleam\")
     |> to_suites()

   runner.new(suites)
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```").
to_suites(Discovery) ->
    {load_result, Suites, Errors} = load(Discovery),
    case gleam@list:is_empty(Errors) of
        true ->
            Suites;

        false ->
            lists:append(Suites, [errors_suite(Errors)])
    end.

-spec errors_at_top(binary(), list(binary())) -> list(dream_test@suite:test_suite()).
-doc(~" The load errors as failing tests directly inside the suite `name`, or
 no suite when there is no error.").
errors_at_top(Name, Errors) ->
    case Errors of
        [] ->
            [];

        _ ->
            [dream_test@suite:from_tree({tree, nil, Name, [], errors_to_nodes(Errors, [])})]
    end.

-spec to_suite(test_discovery(), binary()) -> dream_test@suite:test_suite().
-doc(~" Build a single suite from discovered suites.

 Any discovery/load errors are converted into failing unit tests tagged with
 `\"discovery-error\"`.

 ## Parameters

 - `discovery`: The configured discovery builder
 - `suite_name`: Name to use for the outer group in the combined suite

 ## Returns

 A single `TestSuite` containing:
 - each discovered suite as a group inside it, with its own context and
   setup, and
 - any errors as failing tests tagged `\"discovery-error\"`.

 ## Example

 ### Run the discovered suites as one suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/discover/to_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/discover
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{
   exit_on_failure, progress_reporter, results_reporters, run,
 }
 import dream_test/types.{type RunReport}

 pub fn main() -> RunReport {
   let suite =
     discover.tests(\"snippets/unit/**.gleam\")
     |> discover.to_suite(\"discovered tests\")

   runner.new([suite])
   |> progress_reporter(progress.new())
   |> results_reporters([bdd.new()])
   |> exit_on_failure()
   |> run()
 }
 ```").
to_suite(Discovery, Suite_name) ->
    {load_result, Suites, Errors} = load(Discovery),
    dream_test@suite:join(Suite_name, lists:append(errors_at_top(Suite_name, Errors), [dream_test@suite:group(Suite_name, Suites)])).

