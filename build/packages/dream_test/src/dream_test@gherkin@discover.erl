-module(dream_test@gherkin@discover).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([features/1, with_registry/2, to_suite/2, load/1, list_files/1]).
-export_type([feature_discovery/0, runnable_discovery/1, load_result/0, missing_files/0, parse_failure/0, parsed_features/0]).
-moduledoc(~" Discover and load Gherkin `.feature` files.

 Use this module to:
 - find `.feature` files via a glob pattern
 - parse them (`load`) for inspection, or
 - convert them into runnable `TestSuite`s (`to_suite`) after you attach a
   step registry (your Given/When/Then handlers) with `with_registry`.

 ## Example

 ### Run all cart feature files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover
 import dream_test/gherkin/steps.{type StepContext, get_int}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 pub type Cart {
   Cart(server_running: Bool, items: Int)
 }

 fn step_server_running(
   cart: Cart,
   _context: StepContext,
 ) -> Result(Cart, String) {
   Ok(Cart(..cart, server_running: True))
 }

 fn step_empty_cart(cart: Cart, _context: StepContext) -> Result(Cart, String) {
   Ok(Cart(..cart, items: 0))
 }

 fn step_add_items(cart: Cart, context: StepContext) -> Result(Cart, String) {
   use added <- result.try(get_int(context.captures, 0))
   Ok(Cart(..cart, items: cart.items + added))
 }

 fn step_verify_count(
   cart: Cart,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   cart.items
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn cart_features() -> TestSuite {
   // Define the steps and the state each scenario starts from
   let steps =
     steps.new(initial: Cart(server_running: False, items: 0))
     |> steps.given(\"the server is running\", step_server_running)
     |> steps.given(\"the cart is empty\", step_empty_cart)
     |> steps.when(\"I add {int} items\", step_add_items)
     |> steps.then(\"the cart should have {int} items\", step_verify_count)

   // Discover and load all .feature files
   discover.features(\"test/*.feature\")
   |> discover.with_registry(steps)
   |> discover.to_suite(\"cart_features\")
 }
 ```").

-opaque feature_discovery() :: {feature_discovery, binary()}.

-opaque runnable_discovery(NYN) :: {runnable_discovery, binary(), dream_test@gherkin@steps:step_registry(NYN)}.

-type load_result() :: {load_result, list(dream_test@gherkin@types:feature()), list(dream_test@gherkin@parser:feature_file_error())}.

-type missing_files() :: {missing_files, dream_test@gherkin@parser:feature_file_error(), binary(), fun(() -> {ok, dream_test@types:assertion_result()} | {error, binary()})}.

-type parse_failure() :: {parse_failure, binary(), dream_test@gherkin@parser:feature_file_error()}.

-type parsed_features() :: {parsed_features, list(dream_test@gherkin@types:feature()), list(parse_failure())}.

-spec features(binary()) -> feature_discovery().
-doc(~" Start discovering features matching a glob pattern.

 The pattern uses the glob syntax of Erlang’s `filelib:wildcard/1`: `*`,
 `?`, `**`, `[...]` and `{a,b}`. A relative pattern is read from the
 current directory.

 ## Example

 ### Find feature files by a pattern <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/features.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover.{type FeatureDiscovery}

 pub fn feature_files() -> FeatureDiscovery {
   discover.features(\"test/*.feature\")
 }
 ```

 ## Parameters

 - `pattern`: glob pattern used to find `.feature` files

 ## Returns

 A `FeatureDiscovery` builder you can pipe into `with_registry`, `load`,
 or `list_files`.").
features(Pattern) ->
    {feature_discovery, Pattern}.

-spec with_registry(feature_discovery(), dream_test@gherkin@steps:step_registry(NYO)) -> runnable_discovery(NYO).
-doc(~" Attach a step registry to the discovery.

 The step registry is the set of step definitions (Given/When/Then steps)
 used to execute scenarios. `to_suite` takes the `RunnableDiscovery` that
 this function gives, so a suite cannot exist without step definitions.

 ## Example

 ### Attach steps and build a suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover
 import dream_test/gherkin/steps.{type StepContext, get_int}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 pub type Cart {
   Cart(server_running: Bool, items: Int)
 }

 fn step_server_running(
   cart: Cart,
   _context: StepContext,
 ) -> Result(Cart, String) {
   Ok(Cart(..cart, server_running: True))
 }

 fn step_empty_cart(cart: Cart, _context: StepContext) -> Result(Cart, String) {
   Ok(Cart(..cart, items: 0))
 }

 fn step_add_items(cart: Cart, context: StepContext) -> Result(Cart, String) {
   use added <- result.try(get_int(context.captures, 0))
   Ok(Cart(..cart, items: cart.items + added))
 }

 fn step_verify_count(
   cart: Cart,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   cart.items
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn cart_features() -> TestSuite {
   // Define the steps and the state each scenario starts from
   let steps =
     steps.new(initial: Cart(server_running: False, items: 0))
     |> steps.given(\"the server is running\", step_server_running)
     |> steps.given(\"the cart is empty\", step_empty_cart)
     |> steps.when(\"I add {int} items\", step_add_items)
     |> steps.then(\"the cart should have {int} items\", step_verify_count)

   // Discover and load all .feature files
   discover.features(\"test/*.feature\")
   |> discover.with_registry(steps)
   |> discover.to_suite(\"cart_features\")
 }
 ```

 ## Parameters

 - `discovery`: a `FeatureDiscovery` created with `features`
 - `registry`: step definitions used to execute scenarios

 ## Returns

 A `RunnableDiscovery` to pipe into `to_suite`.").
with_registry(Discovery, Registry) ->
    {runnable_discovery, erlang:element(2, Discovery), Registry}.

-spec missing_files_node(missing_files()) -> dream_test@types:node_(nil).
missing_files_node(Missing) ->
    {test, dream_test@gherkin@parser:feature_file_error_to_string(erlang:element(2, Missing)), [erlang:element(3, Missing)], unit, {no_input, erlang:element(4, Missing)}, none, none}.

-spec no_feature_files_test_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
no_feature_files_test_run() ->
    {ok, {assertion_failed, {assertion_failure, ~"discover", ~"No feature files found for the pattern (see test name for the cause)", none}}}.

-spec invalid_pattern_test_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
invalid_pattern_test_run() ->
    {ok, {assertion_failed, {assertion_failure, ~"discover", ~"The feature file pattern cannot be searched (see test name for the cause)", none}}}.

-spec missing_files(binary(), {ok, list(binary())} | {error, dream_test@gherkin@parser:feature_file_error()}) -> list(missing_files()).
-doc(~" A pattern that matches no files, or that cannot be searched, is an
 error, so a wrong pattern cannot give a run that passes with no tests.
 The failing test for a pattern that matches no files is tagged
 `no-feature-files`. The failing test for a pattern that cannot be
 searched is tagged `invalid-feature-pattern`.").
missing_files(Pattern, Found) ->
    case Found of
        {error, Error} ->
            [{missing_files, Error, ~"invalid-feature-pattern", fun invalid_pattern_test_run/0}];

        {ok, []} ->
            [{missing_files, {no_matching_feature_files, Pattern}, ~"no-feature-files", fun no_feature_files_test_run/0}];

        {ok, _} ->
            []
    end.

-spec missing_files_nodes(binary(), {ok, list(binary())} | {error, dream_test@gherkin@parser:feature_file_error()}) -> list(dream_test@types:node_(nil)).
missing_files_nodes(Pattern, Found) ->
    gleam@list:map(missing_files(Pattern, Found), fun missing_files_node/1).

-spec parse_error_assertion() -> dream_test@types:assertion_result().
parse_error_assertion() ->
    {assertion_failed, {assertion_failure, ~"parse", ~"Failed to parse feature file (see test name for details)", none}}.

-spec parse_error_test_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
parse_error_test_run() ->
    {ok, parse_error_assertion()}.

-spec format_parse_failure(parse_failure()) -> binary().
-doc(~" A parse error starts with the path, and a read error names the path, so
 the message is complete.").
format_parse_failure(Failure) ->
    dream_test@gherkin@parser:feature_file_error_to_string(erlang:element(3, Failure)).

-spec error_to_node(parse_failure()) -> dream_test@types:node_(nil).
error_to_node(Failure) ->
    {test, <<"Parse Error: "/utf8, (format_parse_failure(Failure))/binary>>, [~"parse-error"], unit, {no_input, fun parse_error_test_run/0}, none, {some, erlang:element(2, Failure)}}.

-spec errors_to_nodes(list(parse_failure()), list(dream_test@types:node_(nil))) -> list(dream_test@types:node_(nil)).
errors_to_nodes(Failures, Acc_rev) ->
    case Failures of
        [] ->
            lists:reverse(Acc_rev);

        [Failure | Rest] ->
            errors_to_nodes(Rest, [error_to_node(Failure) | Acc_rev])
    end.

-spec parse_into(parsed_features(), binary()) -> parsed_features().
-doc(~" Parse one file and put the result at the front of the matching list.").
parse_into(Parsed, Path) ->
    case dream_test@gherkin@parser:parse_file(Path) of
        {ok, Feature} ->
            {parsed_features, [Feature | erlang:element(2, Parsed)], erlang:element(3, Parsed)};

        {error, Error} ->
            {parsed_features, erlang:element(2, Parsed), [{parse_failure, Path, Error} | erlang:element(3, Parsed)]}
    end.

-spec parse_all_features(list(binary())) -> parsed_features().
parse_all_features(Files) ->
    Reversed = gleam@list:fold(Files, {parsed_features, [], []}, fun parse_into/2),
    {parsed_features, lists:reverse(erlang:element(2, Reversed)), lists:reverse(erlang:element(3, Reversed))}.

-spec discover_files(binary()) -> {ok, list(binary())} | {error, dream_test@gherkin@parser:feature_file_error()}.
discover_files(Pattern) ->
    case dream_test_gherkin_discover_ffi:wildcard(Pattern) of
        {ok, Files} ->
            {ok, Files};

        {error, Reason} ->
            {error, {invalid_feature_file_pattern, Pattern, Reason}}
    end.

-spec to_suite(runnable_discovery(any()), binary()) -> dream_test@suite:test_suite().
-doc(~" Build a TestSuite from discovered features.

 Parse errors are converted into failing unit tests tagged with
 `\"parse-error\"`. A pattern that matches no files gives one failing test
 tagged `\"no-feature-files\"`, named
 `No feature files match the pattern \"<pattern>\"`. A pattern that cannot
 be searched gives one failing test tagged `\"invalid-feature-pattern\"`,
 named
 `Cannot search for feature files with the pattern \"<pattern>\": <reason>`.

 ## What does this produce?

 The returned suite contains one test per scenario. Each test runs the
 scenario’s steps using the provided step registry.

 ## Example

 ### Build a suite from feature files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/to_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover
 import dream_test/gherkin/steps.{type StepRegistry}
 import dream_test/suite.{type TestSuite}

 pub fn cart_features(steps: StepRegistry(state)) -> TestSuite {
   // Discover and load all .feature files
   discover.features(\"test/*.feature\")
   |> discover.with_registry(steps)
   |> discover.to_suite(\"cart_features\")
 }
 ```

 ## Parameters

 - `discovery`: a `RunnableDiscovery` from `with_registry`
 - `suite_name`: name to show for the top-level suite/group in reports

 ## Returns

 A `TestSuite` containing one test per discovered scenario, plus failing
 tests for any parse errors (tagged `\"parse-error\"`), or one failing test
 when no file matches (tagged `\"no-feature-files\"`) or the pattern cannot
 be searched (tagged `\"invalid-feature-pattern\"`).").
to_suite(Discovery, Suite_name) ->
    Found = discover_files(erlang:element(2, Discovery)),
    Parsed = parse_all_features(gleam@result:unwrap(Found, [])),
    Features = gleam@list:map(erlang:element(2, Parsed), fun(_value) ->
        {feature, _value}
    end),
    Error_nodes = errors_to_nodes(erlang:element(3, Parsed), []),
    Missing_nodes = missing_files_nodes(erlang:element(2, Discovery), Found),
    dream_test@suite:join(Suite_name, [dream_test@suite:from_tree({tree, nil, Suite_name, [], lists:append(Error_nodes, Missing_nodes)}), dream_test@gherkin@steps:to_suite(erlang:element(3, Discovery), Suite_name, [], Features)]).

-spec failure_error(parse_failure()) -> dream_test@gherkin@parser:feature_file_error().
failure_error(Failure) ->
    erlang:element(3, Failure).

-spec missing_files_error(missing_files()) -> dream_test@gherkin@parser:feature_file_error().
missing_files_error(Missing) ->
    erlang:element(2, Missing).

-spec missing_files_errors(binary(), {ok, list(binary())} | {error, dream_test@gherkin@parser:feature_file_error()}) -> list(dream_test@gherkin@parser:feature_file_error()).
missing_files_errors(Pattern, Found) ->
    gleam@list:map(missing_files(Pattern, Found), fun missing_files_error/1).

-spec load(feature_discovery()) -> load_result().
-doc(~" Load features and return detailed results.

 This does **not** require a step registry because it only discovers files
 and parses Gherkin syntax. Step definitions are only needed when you want to
 execute scenarios (`to_suite`).

 ## Example

 ### Load and parse feature files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/load.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover
 import dream_test/matchers.{have_length, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn load_parses_one_feature() -> Result(AssertionResult, String) {
   let result = discover.features(\"test/*.feature\") |> discover.load()

   result.features
   |> should
   |> have_length(1)
   |> or_fail_with(\"expected one parsed feature\")
 }
 ```

 ## Parameters

 - `discovery`: a `FeatureDiscovery` created with `features`

 ## Returns

 A `LoadResult` containing parsed features and any parse errors. A pattern
 that matches no files gives the error
 `parser.NoMatchingFeatureFiles(pattern)`, and a pattern that cannot be
 searched gives `parser.InvalidFeatureFilePattern(pattern, reason)`.").
load(Discovery) ->
    Found = discover_files(erlang:element(2, Discovery)),
    Parsed = parse_all_features(gleam@result:unwrap(Found, [])),
    {load_result, erlang:element(2, Parsed), lists:append(missing_files_errors(erlang:element(2, Discovery), Found), gleam@list:map(erlang:element(3, Parsed), fun failure_error/1))}.

-spec list_files(feature_discovery()) -> {ok, list(binary())} | {error, dream_test@gherkin@parser:feature_file_error()}.
-doc(~" Get the list of files matching the discovery pattern.

 This is a pure discovery step; files are not parsed.

 ## Example

 ### List matching feature files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/discover/list_files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/discover
 import dream_test/matchers.{be_ok, contain, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_files_finds_the_cart_feature() -> Result(AssertionResult, String) {
   discover.features(\"test/*.feature\")
   |> discover.list_files()
   |> should
   |> be_ok()
   |> contain(\"test/cart.feature\")
   |> or_fail_with(\"expected list_files to include test/cart.feature\")
 }
 ```

 ## Parameters

 - `discovery`: a `FeatureDiscovery` created with `features`

 ## Returns

 `Ok` with the file paths that match the glob pattern. A pattern that
 matches no files gives `Ok([])`. A pattern that cannot be searched gives
 `Error(parser.InvalidFeatureFilePattern(pattern, reason))`.").
list_files(Discovery) ->
    discover_files(erlang:element(2, Discovery)).

