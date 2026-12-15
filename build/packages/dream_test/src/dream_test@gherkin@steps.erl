-module(dream_test@gherkin@steps).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1, new_with_setup/2, validate/1, find_step/3, to_suite/4, feature_suite/2, given/3, 'when'/3, then/3, get_int/2, get_float/2, get_string/2, get_word/2, capture_count/1]).
-export_type([step_context/0, step_definition/1, step_registry/1, suite_test/1, scenario_scope/1, unique_integer_option/0, scenario_run/0, example_rows/0, scenario_execution/1, step_outcome/1, definition_call/1]).
-moduledoc(~" Step definition registry for Gherkin scenarios.

 Use this module to:

 - Build a `StepRegistry(state)` with the state type of your feature, its
   initial value, and one step definition for each pattern.
 - Match step text against registered patterns (including typed placeholders).
 - Extract typed captures (`{int}`, `{float}`, `{string}`, `{word}`, `{}`).

 ## Scenario state

 Each feature has one state type that you choose, for example a record with
 a cart and a checkout result. `new(initial:)` gets its initial value. Each
 scenario starts from the initial value in its own process. The steps of the
 scenario then pass the value from one step to the next:

 - A `given` or `when` step is an action. It gets the state and returns the
   new state, or an error.
 - A `then` step is a check. It gets the state and returns an assertion
   result. It cannot change the state.

 The state is an immutable value, so two scenarios cannot share it, and
 nothing needs cleanup after a scenario.

 ## When a step fails

 A scenario stops at its first step that fails: a check that fails, an
 `Error` from a step function, an undefined step, or a crash in a step
 function (the operator `crash`). The failure has the payload
 `types.StepFailure`, which names the step, its `.feature` file and its
 line when the parser read them, and holds the payload of the failure
 inside the step as `cause`. The reporters print the step on a `Step:`
 line.

 ## Example

 ### Register cart steps <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_int, given, new, then, when,
 }
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 fn step_have_items(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 fn step_add_items(count: Int, context: StepContext) -> Result(Int, String) {
   use added <- result.try(get_int(context.captures, 0))
   Ok(count + added)
 }

 fn step_should_have(
   count: Int,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   count
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn cart_steps() -> StepRegistry(Int) {
   new(initial: 0)
   |> given(\"I have {int} items in my cart\", step_have_items)
   |> when(\"I add {int} more items\", step_add_items)
   |> then(\"I should have {int} items total\", step_should_have)
 }
 ```

 ## Phases

 Every step definition belongs to exactly one phase: `given` (Arrange),
 `when` (Act) or `then` (Assert). A step matches only the definitions of
 its phase. `And`, `But` and `*` steps take the phase of the step before
 them. The phase sets what a definition can do: a `given` or `when`
 definition is an action that changes the state, and a `then` definition
 is a check that cannot change it.

 Each pattern can have one definition for each phase. A second definition
 of the same pattern in the same phase is an error: `find_step` and
 `validate` return it, and every scenario that uses the registry fails with
 it.

 ## Placeholder types

 Step patterns use typed placeholders:

 - `{int}`: integers (e.g. `42`, `-5`)
 - `{float}`: numbers as Cucumber reads them (e.g. `3.14`, `-0.5`, `20`, `1e5`)
 - `{string}`: double-quoted strings (e.g. `\"hello world\"`)
 - `{word}`: a run of characters with no space (e.g. `alice`, `user42`)
 - `{}`: any text in one word

 Placeholders can include literal prefixes/suffixes. For example, `${float}`
 matches `$19.99` but captures `19.99` as a `Float`.

 Step text and patterns are split into words in the same way: at spaces,
 with a double-quoted run kept in one word. So a pattern without
 placeholders always matches its own text. When more than one pattern
 matches, a literal word wins over a placeholder. See
 `dream_test/gherkin/step_trie` for the full priority rules.

 ## Capture errors

 The capture helpers return a `Result`. Pass the error on with
 `result.try`, so the scenario fails with a message that names the capture,
 for example `Capture 0 is the word \"apples\", not an integer`. Do not hide
 the error with `result.unwrap`: the scenario then runs with a wrong value.").

-type step_context() :: {step_context, list(dream_test@gherkin@step_trie:captured_value()), gleam@option:option(list(list(binary()))), gleam@option:option(binary()), binary()}.

-type step_definition(MYV) :: {action, fun((MYV, step_context()) -> {ok, MYV} | {error, binary()})} | {check, fun((MYV, step_context()) -> {ok, dream_test@types:assertion_result()} | {error, binary()})}.

-opaque step_registry(MYW) :: {step_registry, dream_test@types:suite_context(MYW), dream_test@gherkin@step_trie:step_trie(fun((MYW, step_context()) -> {ok, MYW} | {error, binary()})), dream_test@gherkin@step_trie:step_trie(fun((MYW, step_context()) -> {ok, dream_test@types:assertion_result()} | {error, binary()})), list(binary())}.

-type suite_test(MYX) :: {feature, dream_test@gherkin@types:feature()} | {scenarios, dream_test@gherkin@types:feature()} | {group, binary(), list(binary()), list(suite_test(MYX))} | {node, dream_test@types:node_(MYX)}.

-type scenario_scope(MYY) :: {scenario_scope, binary(), gleam@option:option(binary()), gleam@option:option(binary()), step_registry(MYY), gleam@option:option(binary()), list(dream_test@gherkin@types:step())}.

-type unique_integer_option() :: positive | monotonic.

-type scenario_run() :: {scenario_run, binary(), list(binary()), list(dream_test@gherkin@types:step())}.

-type example_rows() :: {example_rows, dream_test@gherkin@types:scenario(), dream_test@gherkin@types:examples(), list(binary())}.

-type scenario_execution(MYZ) :: {scenario_execution, binary(), gleam@option:option(binary()), step_registry(MYZ)}.

-type step_outcome(MZA) :: {continue, MZA} | {stop, dream_test@types:assertion_result()}.

-type definition_call(MZB) :: {definition_call, step_definition(MZB), step_context(), MZB}.

-spec new(MZI) -> step_registry(MZI).
-doc(~" Create an empty step registry with the initial scenario state.

 Each scenario that runs with this registry starts from `initial`. Chain
 `given`, `when` and `then` calls to add steps.

 ## Example

 ### Make a registry with two steps <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_int, given, new, then,
 }
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 fn step_have_items(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 fn step_should_have(
   count: Int,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   count
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn item_steps() -> StepRegistry(Int) {
   new(initial: 0)
   |> given(\"I have {int} items\", step_have_items)
   |> then(\"I should have {int} items\", step_should_have)
 }
 ```
").
new(Initial) ->
    {step_registry, {fixed_context, Initial}, dream_test@gherkin@step_trie:new(), dream_test@gherkin@step_trie:new(), []}.

-spec new_with_setup(fun(() -> {ok, MZK} | {error, binary()}), fun((MZK) -> {ok, nil} | {error, binary()})) -> step_registry(MZK).
-doc(~" Create an empty step registry whose scenarios start from the value of
 a setup.

 `setup` runs once for each tree that the registry builds, that is for
 each suite that `feature_suite`, `to_suite` or
 `gherkin/discover.to_suite` makes from it. It runs before the first
 scenario of that tree, and only when at least one of its scenarios
 runs. `gherkin/discover.to_suite` makes one tree for the scenarios of
 all the files, so the setup runs once for all of them. Each scenario starts from its value, so a change that one
 scenario makes to its state does not reach the next one. `teardown`
 gets the same value after the last scenario.

 The setup and the teardown run in one process that lives while the
 scenarios run, so a server that the setup starts and links stays
 alive. When `setup` returns `Error`, crashes or times out, each
 scenario is `SetupFailed` with the operator `context setup` and `teardown`
 does not run. See `context.setup` for the other
 cases.

 ## Example

 ### Start each scenario from a setup <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/new_with_setup.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_string, given, new_with_setup, then,
   when,
 }
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 pub type Server {
   Server(running: Bool, reply: String)
 }

 fn start_server() -> Result(Server, String) {
   Ok(Server(running: True, reply: \"\"))
 }

 fn stop_server(_server: Server) -> Result(Nil, String) {
   Ok(Nil)
 }

 fn step_server_running(
   server: Server,
   _context: StepContext,
 ) -> Result(Server, String) {
   case server.running {
     True -> Ok(server)
     False -> Error(\"the server is not running\")
   }
 }

 fn step_ping(server: Server, _context: StepContext) -> Result(Server, String) {
   Ok(Server(..server, reply: \"pong\"))
 }

 fn step_reply_is(
   server: Server,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_string(context.captures, 0))
   server.reply
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"unexpected reply\")
 }

 pub fn server_steps() -> StepRegistry(Server) {
   new_with_setup(setup: start_server, teardown: stop_server)
   |> given(\"the server is running\", step_server_running)
   |> when(\"I ping the server\", step_ping)
   |> then(\"the reply is {string}\", step_reply_is)
 }
 ```
").
new_with_setup(Setup, Teardown) ->
    {step_registry, {context_from_setup, Setup, Teardown}, dream_test@gherkin@step_trie:new(), dream_test@gherkin@step_trie:new(), []}.

-spec step_failure(binary()) -> dream_test@types:assertion_result().
step_failure(Message) ->
    {assertion_failed, {assertion_failure, ~"step", Message, none}}.

-spec in_step(dream_test@types:assertion_result(), gleam@option:option(binary()), dream_test@gherkin@types:step()) -> dream_test@types:assertion_result().
-doc(~" A failed result with the step in its payload: a `StepFailure` that holds
 the payload of the failure. Other results stay the same.").
in_step(Result, Source, Step) ->
    case Result of
        {assertion_failed, Failure} ->
            {assertion_failed, {assertion_failure, erlang:element(2, Failure), erlang:element(3, Failure), {some, {step_failure, dream_test@gherkin@types:keyword_to_string(erlang:element(2, Step)), erlang:element(3, Step), Source, erlang:element(6, Step), erlang:element(4, Failure)}}}};

        _ ->
            Result
    end.

-spec located(step_outcome(NHP), gleam@option:option(binary()), dream_test@gherkin@types:step()) -> step_outcome(NHP).
-doc(~" The outcome with the step named in its failure, if it failed.").
located(Outcome, Source, Step) ->
    case Outcome of
        {stop, Result} ->
            {stop, in_step(Result, Source, Step)};

        {continue, _} ->
            Outcome
    end.

-spec extract_doc_string_from_step(dream_test@gherkin@types:step()) -> gleam@option:option(binary()).
extract_doc_string_from_step(Step) ->
    case erlang:element(4, Step) of
        {some, {doc_string, Content, _}} ->
            {some, Content};

        none ->
            none
    end.

-spec extract_table_from_step(dream_test@gherkin@types:step()) -> gleam@option:option(list(list(binary()))).
extract_table_from_step(Step) ->
    case erlang:element(5, Step) of
        {some, {data_table, Rows}} ->
            {some, Rows};

        none ->
            none
    end.

-spec build_step_context(scenario_execution(NIC), dream_test@gherkin@step_trie:step_match(step_definition(NIC)), dream_test@gherkin@types:step()) -> step_context().
build_step_context(Execution, Match, Step) ->
    {step_context, erlang:element(3, Match), extract_table_from_step(Step), extract_doc_string_from_step(Step), erlang:element(2, Execution)}.

-spec check_outcome({ok, dream_test@types:assertion_result()} | {error, binary()}, NIA) -> step_outcome(NIA).
check_outcome(Result, State) ->
    case Result of
        {ok, assertion_ok} ->
            {continue, State};

        {ok, Failure} ->
            {stop, Failure};

        {error, Message} ->
            {stop, step_failure(Message)}
    end.

-spec action_outcome({ok, NHU} | {error, binary()}) -> step_outcome(NHU).
action_outcome(Result) ->
    case Result of
        {ok, New_state} ->
            {continue, New_state};

        {error, Message} ->
            {stop, step_failure(Message)}
    end.

-spec call_definition(definition_call(NHM)) -> step_outcome(NHM).
call_definition(Call) ->
    case erlang:element(2, Call) of
        {action, Run} ->
            action_outcome(Run(erlang:element(4, Call), erlang:element(3, Call)));

        {check, Run@1} ->
            check_outcome(Run@1(erlang:element(4, Call), erlang:element(3, Call)), erlang:element(4, Call))
    end.

-spec run_definition(step_definition(NHJ), step_context(), NHJ) -> step_outcome(NHJ).
-doc(~" Run a step definition. A crash of the step function stops the scenario
 with the operator `crash`, so the failure can name the step.").
run_definition(Definition, Context, State) ->
    case sandbox_ffi:run_catching(fun call_definition/1, {definition_call, Definition, Context, State}) of
        {ok, Outcome} ->
            Outcome;

        {error, Reason} ->
            {stop, {assertion_failed, {assertion_failure, ~"crash", Reason, none}}}
    end.

-spec undefined_step_message(dream_test@gherkin@types:step_phase(), binary()) -> binary().
undefined_step_message(Phase, Text) ->
    <<<<<<"Undefined step: "/utf8, (dream_test@gherkin@types:phase_to_string(Phase))/binary>>/binary, " "/utf8>>/binary, Text/binary>>.

-spec lookup_action(step_registry(NBU), dream_test@gherkin@types:step_phase(), binary()) -> {ok, dream_test@gherkin@step_trie:step_match(step_definition(NBU))} | {error, binary()}.
lookup_action(Registry, Phase, Text) ->
    case dream_test@gherkin@step_trie:lookup(erlang:element(3, Registry), Phase, Text) of
        {some, {step_match, Action, Captures}} ->
            {ok, {step_match, {action, Action}, Captures}};

        none ->
            {error, undefined_step_message(Phase, Text)}
    end.

-spec lookup_check(step_registry(NCA), binary()) -> {ok, dream_test@gherkin@step_trie:step_match(step_definition(NCA))} | {error, binary()}.
lookup_check(Registry, Text) ->
    case dream_test@gherkin@step_trie:lookup(erlang:element(4, Registry), then_phase, Text) of
        {some, {step_match, Check, Captures}} ->
            {ok, {step_match, {check, Check}, Captures}};

        none ->
            {error, undefined_step_message(then_phase, Text)}
    end.

-spec lookup_step(step_registry(NBO), dream_test@gherkin@types:step_phase(), binary()) -> {ok, dream_test@gherkin@step_trie:step_match(step_definition(NBO))} | {error, binary()}.
lookup_step(Registry, Phase, Text) ->
    case Phase of
        then_phase ->
            lookup_check(Registry, Text);

        given_phase ->
            lookup_action(Registry, Phase, Text);

        when_phase ->
            lookup_action(Registry, Phase, Text)
    end.

-spec validate(step_registry(any())) -> {ok, nil} | {error, binary()}.
-doc(~" Check a registry for duplicate step definitions.

 Registering the same pattern twice in one phase (for example two `given`
 calls with `\"I have {int} items\"`) is an error. The builder functions keep
 the first definition and record the error. `validate` returns the
 recorded errors, one per line. Every scenario that runs with a registry
 that has errors fails with this message, so a duplicate cannot be missed.

 The same pattern in different phases (for example `given` and `then`) is
 not a duplicate.

 ## Returns

 - `Ok(Nil)`: The registry has no duplicate step definitions
 - `Error(String)`: One line for each duplicate step definition

 ## Example

 ### Find a duplicate step definition <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/validate.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{type StepContext, get_int, given, new, validate}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 fn step_count(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 pub fn duplicate_pattern_is_an_error() -> Result(AssertionResult, String) {
   new(initial: 0)
   |> given(\"I have {int} items\", step_count)
   |> given(\"I have {int} items\", step_count)
   |> validate
   |> should
   |> be_equal(Error(
     \"Duplicate step definition: Given \\\"I have {int} items\\\" is already defined. Each pattern can have one definition for each of Given, When and Then.\",
   ))
   |> or_fail_with(\"expected a duplicate step definition error\")
 }
 ```
").
validate(Registry) ->
    case erlang:element(5, Registry) of
        [] ->
            {ok, nil};

        Errors ->
            {error, gleam@string:join(lists:reverse(Errors), ~"\n")}
    end.

-spec find_step(step_registry(NBI), dream_test@gherkin@types:step_phase(), binary()) -> {ok, dream_test@gherkin@step_trie:step_match(step_definition(NBI))} | {error, binary()}.
-doc(~" Find a matching step definition.

 Searches the registry for a definition of the given phase that matches
 the text. Returns the definition (as `handler`) and captured values on
 success, or an error
 message. A registry with duplicate step definitions gives the error of
 `validate`.

 ## Performance

 Lookup follows the words of the step text through a trie, so its cost
 depends on the number of words in the step text, not on the number of
 registered steps. When a branch of the trie does not match, lookup goes
 back and tries the next branch. Each branch that it tries adds to the
 cost.

 Words are separated by spaces. A double-quoted string is one word:
 - `\"I add 2 items\"` → 4 words (`[\"I\", \"add\", \"2\", \"items\"]`)
 - `\"the message is \\\"hello world\\\"\"` → 4 words (`[\"the\", \"message\", \"is\", \"\\\"hello world\\\"\"]`)

 ## Parameters

 - `registry`: The registry to search
 - `phase`: The phase of the step (`GivenPhase`, `WhenPhase` or
   `ThenPhase`). Resolve `And`, `But` and `*` steps with
   `types.resolve_phase` first.
 - `text`: Step text to match

 ## Returns

 - `Ok(StepMatch)`: Contains the matched definition and captured values
 - `Error(String)`: Error message if no match found

 ## Example

 ### Find the definition for a step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/find_step.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, capture_count, find_step, get_int, given, new,
 }
 import dream_test/gherkin/types.{GivenPhase}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/result

 fn step_count(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 pub fn item_count_step_has_one_capture() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   let registry = new(initial: 0) |> given(\"I have {int} items\", step_count)

   use matched <- result.try(find_step(registry, GivenPhase, \"I have 3 items\"))

   capture_count(matched.captures)
   |> should
   |> be_equal(1)
   |> or_fail_with(\"expected exactly one capture\")
 }
 ```
").
find_step(Registry, Phase, Text) ->
    case validate(Registry) of
        {ok, nil} ->
            lookup_step(Registry, Phase, Text);

        {error, Message} ->
            {error, Message}
    end.

-spec execute_step(scenario_execution(NHG), dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase(), NHG) -> step_outcome(NHG).
execute_step(Execution, Step, Phase, State) ->
    _pipe = case find_step(erlang:element(4, Execution), Phase, erlang:element(3, Step)) of
        {ok, Match} ->
            run_definition(erlang:element(2, Match), build_step_context(Execution, Match, Step), State);

        {error, Message} ->
            {stop, step_failure(Message)}
    end,
    located(_pipe, erlang:element(3, Execution), Step).

-spec continue_after(scenario_execution(NHC), step_outcome(NHC), list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()})) -> dream_test@types:assertion_result().
continue_after(Execution, Outcome, Rest) ->
    case Outcome of
        {continue, State} ->
            execute_steps(Execution, Rest, State);

        {stop, Result} ->
            Result
    end.

-spec execute_steps(scenario_execution(NGZ), list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()}), NGZ) -> dream_test@types:assertion_result().
execute_steps(Execution, Phased_steps, State) ->
    case Phased_steps of
        [] ->
            assertion_ok;

        [{Step, Phase} | Rest] ->
            continue_after(Execution, execute_step(Execution, Step, Phase, State), Rest)
    end.

-spec no_previous_step_message(dream_test@gherkin@types:step()) -> binary().
no_previous_step_message(Step) ->
    <<<<<<<<"\""/utf8, (dream_test@gherkin@types:keyword_to_string(erlang:element(2, Step)))/binary>>/binary, " "/utf8>>/binary, (erlang:element(3, Step))/binary>>/binary, "\" has no step before it. And, But and * take the phase of the step before them, so the first step of a Background, or of a Scenario with no Background steps, must use Given, When or Then."/utf8>>.

-spec resolve_step_phase(dream_test@gherkin@types:step(), list(dream_test@gherkin@types:step()), gleam@option:option(dream_test@gherkin@types:step_phase()), list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()})) -> {ok, list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()})} | {error, {dream_test@gherkin@types:step(), binary()}}.
resolve_step_phase(Step, Rest, Previous, Phased_newest_first) ->
    case dream_test@gherkin@types:resolve_phase(erlang:element(2, Step), Previous) of
        {ok, Phase} ->
            resolve_phases(Rest, {some, Phase}, [{Step, Phase} | Phased_newest_first]);

        {error, nil} ->
            {error, {Step, no_previous_step_message(Step)}}
    end.

-spec resolve_phases(list(dream_test@gherkin@types:step()), gleam@option:option(dream_test@gherkin@types:step_phase()), list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()})) -> {ok, list({dream_test@gherkin@types:step(), dream_test@gherkin@types:step_phase()})} | {error, {dream_test@gherkin@types:step(), binary()}}.
resolve_phases(Steps, Previous, Phased_newest_first) ->
    case Steps of
        [] ->
            {ok, lists:reverse(Phased_newest_first)};

        [Step | Rest] ->
            resolve_step_phase(Step, Rest, Previous, Phased_newest_first)
    end.

-spec resolve_and_execute(scenario_execution(NGK), list(dream_test@gherkin@types:step()), NGK) -> dream_test@types:assertion_result().
resolve_and_execute(Execution, Steps, Start) ->
    case resolve_phases(Steps, none, []) of
        {ok, Phased_steps} ->
            execute_steps(Execution, Phased_steps, Start);

        {error, {Step, Message}} ->
            in_step(step_failure(Message), erlang:element(3, Execution), Step)
    end.

-spec execute_scenario(scenario_execution(NGF), list(dream_test@gherkin@types:step()), NGF) -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
execute_scenario(Execution, Steps, Start) ->
    case validate(erlang:element(4, Execution)) of
        {ok, nil} ->
            {ok, resolve_and_execute(Execution, Steps, Start)};

        {error, Message} ->
            {ok, step_failure(Message)}
    end.

-spec with_background(list(dream_test@gherkin@types:step()), list(dream_test@gherkin@types:step())) -> list(dream_test@gherkin@types:step()).
-doc(~" The steps of a test: the Background steps, then the scenario steps. A
 scenario with no steps runs no Background steps, as in the official
 Gherkin compiler.").
with_background(Background_steps, Scenario_steps) ->
    case Scenario_steps of
        [] ->
            [];

        _ ->
            lists:append(Background_steps, Scenario_steps)
    end.

-spec scenario_number() -> binary().
-doc(~" A number that no other scenario in the BEAM instance gets: each call
 gives a new, larger number. It makes the scenario id unique in the run,
 also across separately built suites.").
scenario_number() ->
    erlang:integer_to_binary(erlang:unique_integer([positive, monotonic])).

-spec scenario_node(scenario_scope(NEH), scenario_run()) -> dream_test@types:node_(NEH).
scenario_node(Scope, Run) ->
    Full_name = lists:append([[erlang:element(2, Scope)], gleam@option:values([erlang:element(6, Scope)]), [erlang:element(2, Run)]]),
    Scenario_id = <<<<(gleam@string:join(Full_name, ~"::"))/binary, "#"/utf8>>/binary, (scenario_number())/binary>>,
    All_steps = with_background(erlang:element(7, Scope), erlang:element(4, Run)),
    Registry = erlang:element(5, Scope),
    {test, erlang:element(2, Run), erlang:element(3, Run), {gherkin_scenario, Scenario_id, erlang:element(3, Scope), erlang:element(6, Scope)}, {with_input, fun(Start) ->
        execute_scenario({scenario_execution, Scenario_id, erlang:element(4, Scope), Registry}, All_steps, Start)
    end}, none, erlang:element(4, Scope)}.

-spec substitute_placeholders(binary(), list({binary(), binary()})) -> binary().
substitute_placeholders(Text, Substitutions) ->
    case Substitutions of
        [] ->
            Text;

        [{Header, Value} | Rest] ->
            substitute_placeholders(gleam@string:replace(Text, <<<<"<"/utf8, Header/binary>>/binary, ">"/utf8>>, Value), Rest)
    end.

-spec substitute_cells(list(binary()), list({binary(), binary()}), list(binary())) -> list(binary()).
substitute_cells(Cells, Substitutions, Cells_newest_first) ->
    case Cells of
        [] ->
            lists:reverse(Cells_newest_first);

        [Cell | Rest] ->
            substitute_cells(Rest, Substitutions, [substitute_placeholders(Cell, Substitutions) | Cells_newest_first])
    end.

-spec substitute_rows(list(list(binary())), list({binary(), binary()}), list(list(binary()))) -> list(list(binary())).
substitute_rows(Rows, Substitutions, Rows_newest_first) ->
    case Rows of
        [] ->
            lists:reverse(Rows_newest_first);

        [Row | Rest] ->
            substitute_rows(Rest, Substitutions, [substitute_cells(Row, Substitutions, []) | Rows_newest_first])
    end.

-spec substitute_data_table(gleam@option:option(dream_test@gherkin@types:data_table()), list({binary(), binary()})) -> gleam@option:option(dream_test@gherkin@types:data_table()).
substitute_data_table(Data_table, Substitutions) ->
    case Data_table of
        {some, {data_table, Rows}} ->
            {some, {data_table, substitute_rows(Rows, Substitutions, [])}};

        none ->
            none
    end.

-spec substitute_content_type(gleam@option:option(binary()), list({binary(), binary()})) -> gleam@option:option(binary()).
substitute_content_type(Content_type, Substitutions) ->
    case Content_type of
        {some, Media_type} ->
            {some, substitute_placeholders(Media_type, Substitutions)};

        none ->
            none
    end.

-spec substitute_doc_string(gleam@option:option(dream_test@gherkin@types:doc_string()), list({binary(), binary()})) -> gleam@option:option(dream_test@gherkin@types:doc_string()).
substitute_doc_string(Doc_string, Substitutions) ->
    case Doc_string of
        {some, {doc_string, Content, Content_type}} ->
            {some, {doc_string, substitute_placeholders(Content, Substitutions), substitute_content_type(Content_type, Substitutions)}};

        none ->
            none
    end.

-spec substitute_step(dream_test@gherkin@types:step(), list({binary(), binary()})) -> dream_test@gherkin@types:step().
substitute_step(Step, Substitutions) ->
    {step, erlang:element(2, Step), substitute_placeholders(erlang:element(3, Step), Substitutions), substitute_doc_string(erlang:element(4, Step), Substitutions), substitute_data_table(erlang:element(5, Step), Substitutions), erlang:element(6, Step)}.

-spec substitute_steps_loop(list(dream_test@gherkin@types:step()), list({binary(), binary()}), list(dream_test@gherkin@types:step())) -> list(dream_test@gherkin@types:step()).
substitute_steps_loop(Steps, Substitutions, Acc_rev) ->
    case Steps of
        [] ->
            lists:reverse(Acc_rev);

        [Step | Rest] ->
            substitute_steps_loop(Rest, Substitutions, [substitute_step(Step, Substitutions) | Acc_rev])
    end.

-spec substitute_steps(list(dream_test@gherkin@types:step()), list({binary(), binary()})) -> list(dream_test@gherkin@types:step()).
substitute_steps(Steps, Substitutions) ->
    substitute_steps_loop(Steps, Substitutions, []).

-spec example_label(example_rows(), integer()) -> binary().
example_label(Rows, Index) ->
    case erlang:element(2, erlang:element(3, Rows)) of
        ~"" ->
            <<"Example "/utf8, (erlang:integer_to_binary(Index))/binary>>;

        Name ->
            <<<<Name/binary, ", Example "/utf8>>/binary, (erlang:integer_to_binary(Index))/binary>>
    end.

-spec rows_to_nodes(scenario_scope(NEU), example_rows(), list(list(binary())), integer(), list(dream_test@types:node_(NEU))) -> {integer(), list(dream_test@types:node_(NEU))}.
rows_to_nodes(Scope, Rows, Values, Index, Nodes_newest_first) ->
    case Values of
        [] ->
            {Index, Nodes_newest_first};

        [Row | Rest] ->
            Substitutions = gleam@list:zip(erlang:element(4, Rows), Row),
            Run = {scenario_run, <<<<<<(substitute_placeholders(erlang:element(3, erlang:element(2, Rows)), Substitutions))/binary, " ("/utf8>>/binary, (example_label(Rows, Index))/binary>>/binary, ")"/utf8>>, lists:append(erlang:element(5, erlang:element(2, Rows)), erlang:element(4, erlang:element(3, Rows))), substitute_steps(erlang:element(6, erlang:element(2, Rows)), Substitutions)},
            rows_to_nodes(Scope, Rows, Rest, Index + 1, [scenario_node(Scope, Run) | Nodes_newest_first])
    end.

-spec examples_to_nodes(scenario_scope(NEN), dream_test@gherkin@types:scenario(), list(dream_test@gherkin@types:examples()), integer(), list(dream_test@types:node_(NEN))) -> list(dream_test@types:node_(NEN)).
-doc(~" Build the tests of every row of every Examples table. `index` counts the
 rows of all tables of the scenario, from 1.").
examples_to_nodes(Scope, Scenario, Examples, Index, Nodes_newest_first) ->
    case Examples of
        [] ->
            lists:reverse(Nodes_newest_first);

        [{examples, _, _, _, none} | Rest] ->
            examples_to_nodes(Scope, Scenario, Rest, Index, Nodes_newest_first);

        [{examples, _, _, _, {some, Table}} = Section | Rest@1] ->
            Rows = {example_rows, Scenario, Section, erlang:element(2, Table)},
            {Next_index, Nodes} = rows_to_nodes(Scope, Rows, erlang:element(3, Table), Index, Nodes_newest_first),
            examples_to_nodes(Scope, Scenario, Rest@1, Next_index, Nodes)
    end.

-spec scenario_to_nodes(scenario_scope(NEC), dream_test@gherkin@types:scenario()) -> list(dream_test@types:node_(NEC)).
scenario_to_nodes(Scope, Scenario) ->
    case erlang:element(7, Scenario) of
        [] ->
            [scenario_node(Scope, {scenario_run, erlang:element(3, Scenario), erlang:element(5, Scenario), erlang:element(6, Scenario)})];

        Examples ->
            examples_to_nodes(Scope, Scenario, Examples, 1, [])
    end.

-spec reverse_append(list(NDY), list(NDY)) -> list(NDY).
reverse_append(Items, Acc) ->
    case Items of
        [] ->
            Acc;

        [Item | Rest] ->
            reverse_append(Rest, [Item | Acc])
    end.

-spec scenarios_to_nodes(scenario_scope(NDR), list(dream_test@gherkin@types:scenario()), list(dream_test@types:node_(NDR))) -> list(dream_test@types:node_(NDR)).
scenarios_to_nodes(Scope, Scenarios, Nodes_newest_first) ->
    case Scenarios of
        [] ->
            lists:reverse(Nodes_newest_first);

        [Scenario | Rest] ->
            scenarios_to_nodes(Scope, Rest, reverse_append(scenario_to_nodes(Scope, Scenario), Nodes_newest_first))
    end.

-spec background_steps(gleam@option:option(dream_test@gherkin@types:background())) -> list(dream_test@gherkin@types:step()).
background_steps(Background) ->
    case Background of
        {some, Background@1} ->
            erlang:element(4, Background@1);

        none ->
            []
    end.

-spec rule_to_node(scenario_scope(NDO), dream_test@gherkin@types:rule()) -> dream_test@types:node_(NDO).
rule_to_node(Scope, Rule) ->
    Group_name = gleam@string:trim_end(<<"Rule: "/utf8, (erlang:element(2, Rule))/binary>>),
    Rule_scope = {scenario_scope, erlang:element(2, Scope), erlang:element(3, Scope), erlang:element(4, Scope), erlang:element(5, Scope), {some, Group_name}, lists:append(erlang:element(7, Scope), background_steps(erlang:element(5, Rule)))},
    {group, Group_name, erlang:element(4, Rule), scenarios_to_nodes(Rule_scope, erlang:element(6, Rule), [])}.

-spec rules_to_nodes(scenario_scope(NDH), list(dream_test@gherkin@types:rule()), list(dream_test@types:node_(NDH))) -> list(dream_test@types:node_(NDH)).
rules_to_nodes(Scope, Rules, Nodes_newest_first) ->
    case Rules of
        [] ->
            lists:reverse(Nodes_newest_first);

        [Rule | Rest] ->
            rules_to_nodes(Scope, Rest, [rule_to_node(Scope, Rule) | Nodes_newest_first])
    end.

-spec feature_tests(dream_test@gherkin@types:feature(), step_registry(NDA), gleam@option:option(binary())) -> list(dream_test@types:node_(NDA)).
-doc(~" The tests of the scenarios of `feature`, and a group for each Rule.
 `feature_group` is the name of the Feature when these nodes go into the
 group of the Feature, and `None` when they go into another group.").
feature_tests(Feature, Registry, Feature_group) ->
    Scope = {scenario_scope, erlang:element(2, Feature), Feature_group, erlang:element(3, Feature), Registry, none, background_steps(erlang:element(6, Feature))},
    Scenario_nodes = scenarios_to_nodes(Scope, erlang:element(7, Feature), []),
    Rule_nodes = rules_to_nodes(Scope, erlang:element(8, Feature), []),
    lists:append(Scenario_nodes, Rule_nodes).

-spec suite_test_to_nodes(suite_test(NAD), step_registry(NAD)) -> list(dream_test@types:node_(NAD)).
suite_test_to_nodes(Suite_test, Registry) ->
    case Suite_test of
        {feature, Feature} ->
            [{group, erlang:element(2, Feature), erlang:element(5, Feature), feature_tests(Feature, Registry, {some, erlang:element(2, Feature)})}];

        {scenarios, Feature@1} ->
            feature_tests(Feature@1, Registry, none);

        {group, Name, Tags, Tests} ->
            [{group, Name, Tags, tests_to_nodes(Tests, Registry)}];

        {node, Node} ->
            [Node]
    end.

-spec tests_to_nodes(list(suite_test(MZX)), step_registry(MZX)) -> list(dream_test@types:node_(MZX)).
tests_to_nodes(Tests, Registry) ->
    case Tests of
        [] ->
            [];

        [Suite_test | Rest] ->
            lists:append(suite_test_to_nodes(Suite_test, Registry), tests_to_nodes(Rest, Registry))
    end.

-spec to_suite(step_registry(MZQ), binary(), list(binary()), list(suite_test(MZQ))) -> dream_test@suite:test_suite().
-doc(~" Make a suite whose tests start as the registry says: from the state of
 `new`, or from the value of the setup of `new_with_setup`. The setup
 runs one time for all the tests, and only when at least one of
 their tests runs.

 `gherkin/discover.to_suite` uses it. Use it
 to run several Features with one start, for example one server for all
 of them. The scenarios of every `Feature` and `Scenarios` test run with
 the steps of `registry`.

 ## Parameters

 - `registry`: the steps, and where each test starts
 - `name`: the name of the top-level group
 - `tags`: the tags of the top-level group
 - `tests`: the Features, groups, tests and hooks (see `SuiteTest`)

 ## Example

 ### Combine features, groups and unit tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/to_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepRegistry, Feature, Group, Node, to_suite,
 }
 import dream_test/gherkin/types as gherkin_types
 import dream_test/matchers.{succeed}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import dream_test/unit_context

 fn answers(_count: Int) -> Result(AssertionResult, String) {
   Ok(succeed())
 }

 pub fn shop_suite(
   steps steps: StepRegistry(Int),
   cart cart: gherkin_types.Feature,
   invoice invoice: gherkin_types.Feature,
 ) -> TestSuite {
   to_suite(registry: steps, name: \"Shop\", tags: [], tests: [
     Feature(cart),
     Group(name: \"Billing\", tags: [\"billing\"], tests: [
       Feature(invoice),
     ]),
     Node(unit_context.it(\"the server answers\", answers)),
   ])
 }
 ```
").
to_suite(Registry, Name, Tags, Tests) ->
    dream_test@suite:new(Name, Tags, tests_to_nodes(Tests, Registry), erlang:element(2, Registry)).

-spec feature_suite(step_registry(any()), dream_test@gherkin@types:feature()) -> dream_test@suite:test_suite().
-doc(~" Make a suite from one parsed Feature.

 The top-level group of the suite is the Feature. So the BDD and Gherkin
 reporters print `Feature: <name>` for it, and each scenario has
 `feature: Some(<name>)`. The suite has one test for each scenario, and one
 test for each example row of a scenario with `Examples`. Each Rule becomes
 a group named `Rule: <name>` (or `Rule:` when the Rule has no name). So the
 full name of a scenario in a Rule is `Feature > Rule: <name> > Scenario`.

 The steps of the Feature Background run first, then the steps of the Rule
 Background, then the scenario steps. So a scenario that starts with `And`,
 `But` or `*` takes the phase of the last Background step.

 An example row test is named `<scenario> (Example N)`, or
 `<scenario> (<examples name>, Example N)` when its `Examples` section has
 a name. N counts the rows of all `Examples` sections of the scenario, from
 1.

 Tags follow Gherkin: a scenario inherits the Feature tags and the Rule
 tags. The top-level group holds the Feature tags, a Rule group holds the
 Rule tags, and a test holds the scenario tags, then the `Examples` tags.
 The runner adds the tags of the groups of a test in front of its own tags.
 So the tags of a test result, and the tags that a `runner.filter_tests`
 predicate sees, are the Feature tags, then the Rule tags, then the
 scenario tags, then the `Examples` tags, each one time.

 Use `to_suite` to put several Features, groups and tests under one name
 with one start. Use `gherkin/discover.to_suite` to load `.feature` files
 by a pattern.

 ## Parameters

 - `registry`: the steps, and where each scenario starts
 - `feature`: the parsed Feature, for example from `parser.parse_file`

 ## Returns

 A `TestSuite` to run with `runner.new([suite]) |> runner.run()`.

 ## Example

 ### Run a parsed feature file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/feature_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/gherkin/steps.{type StepContext, get_int}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 fn step_have_items(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 fn step_add_items(count: Int, context: StepContext) -> Result(Int, String) {
   use added <- result.try(get_int(context.captures, 0))
   Ok(count + added)
 }

 fn step_should_have(
   count: Int,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   count
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn cart_feature_suite() -> TestSuite {
   let assert Ok(feature) =
     parser.parse_file(\"test/features/shopping_cart.feature\")

   let registry =
     steps.new(initial: 0)
     |> steps.given(\"I have {int} items in my cart\", step_have_items)
     |> steps.when(\"I add {int} more items\", step_add_items)
     |> steps.then(\"I should have {int} items total\", step_should_have)

   steps.feature_suite(registry: registry, feature: feature)
 }
 ```
").
feature_suite(Registry, Feature) ->
    dream_test@suite:new(erlang:element(2, Feature), erlang:element(5, Feature), feature_tests(Feature, Registry, {some, erlang:element(2, Feature)}), erlang:element(2, Registry)).

-spec record_error(step_registry(NBB), binary()) -> step_registry(NBB).
record_error(Registry, Message) ->
    {step_registry, erlang:element(2, Registry), erlang:element(3, Registry), erlang:element(4, Registry), [Message | erlang:element(5, Registry)]}.

-spec register_action(step_registry(NAX), dream_test@gherkin@types:step_phase(), binary(), fun((NAX, step_context()) -> {ok, NAX} | {error, binary()})) -> step_registry(NAX).
-doc(~" Add a Given or When step definition, or record a duplicate step
 definition error.").
register_action(Registry, Phase, Pattern, Action) ->
    case dream_test@gherkin@step_trie:insert(erlang:element(3, Registry), Phase, Pattern, Action) of
        {ok, Updated} ->
            {step_registry, erlang:element(2, Registry), Updated, erlang:element(4, Registry), erlang:element(5, Registry)};

        {error, Message} ->
            record_error(Registry, Message)
    end.

-spec given(step_registry(NAI), binary(), fun((NAI, step_context()) -> {ok, NAI} | {error, binary()})) -> step_registry(NAI).
-doc(~" Register a Given step definition.

 Given steps arrange the initial context. A Given step is an action: it
 gets the state and returns the new state.

 ## Parameters

 - `registry`: The registry to add to
 - `pattern`: Step pattern with placeholders
 - `action`: Gets the state and the step context, and returns the new
   state, or an error message that fails the scenario

 ## Returns

 A new registry containing the added step.

 ## Example

 ### Register a Given step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/given.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_int, given, new,
 }

 fn step_count(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 pub fn count_steps() -> StepRegistry(Int) {
   new(initial: 0) |> given(\"I have {int} items\", step_count)
 }
 ```
").
given(Registry, Pattern, Action) ->
    register_action(Registry, given_phase, Pattern, Action).

-spec 'when'(step_registry(NAN), binary(), fun((NAN, step_context()) -> {ok, NAN} | {error, binary()})) -> step_registry(NAN).
-doc(~" Register a When step definition.

 When steps do the action or event under test. A When step is an action:
 it gets the state and returns the new state.

 ## Parameters

 - `registry`: The registry to add to
 - `pattern`: Step pattern with placeholders
 - `action`: Gets the state and the step context, and returns the new
   state, or an error message that fails the scenario

 ## Returns

 A new registry containing the added step.

 ## Example

 ### Register a When step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/when.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_int, new, when,
 }
 import gleam/result

 fn step_add(count: Int, context: StepContext) -> Result(Int, String) {
   use added <- result.try(get_int(context.captures, 0))
   Ok(count + added)
 }

 pub fn add_steps() -> StepRegistry(Int) {
   new(initial: 0) |> when(\"I add {int} items\", step_add)
 }
 ```
").
'when'(Registry, Pattern, Action) ->
    register_action(Registry, when_phase, Pattern, Action).

-spec then(step_registry(NAS), binary(), fun((NAS, step_context()) -> {ok, dream_test@types:assertion_result()} | {error, binary()})) -> step_registry(NAS).
-doc(~" Register a Then step definition.

 Then steps assert the expected outcome. A Then step is a check: it gets
 the state and returns an assertion result. It cannot change the state,
 so the next step gets the same state.

 ## Parameters

 - `registry`: The registry to add to
 - `pattern`: Step pattern with placeholders
 - `check`: Gets the state and the step context, and returns an assertion
   result, or an error message that fails the scenario

 ## Returns

 A new registry containing the added step.

 ## Example

 ### Register a Then step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/then.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, type StepRegistry, get_int, new, then,
 }
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 fn step_should_have(
   count: Int,
   context: StepContext,
 ) -> Result(AssertionResult, String) {
   use expected <- result.try(get_int(context.captures, 0))
   count
   |> should
   |> be_equal(expected)
   |> or_fail_with(\"Cart count mismatch\")
 }

 pub fn count_check_steps() -> StepRegistry(Int) {
   new(initial: 0)
   |> then(\"I should have {int} items\", step_should_have)
 }
 ```
").
then(Registry, Pattern, Check) ->
    case dream_test@gherkin@step_trie:insert(erlang:element(4, Registry), then_phase, Pattern, Check) of
        {ok, Updated} ->
            {step_registry, erlang:element(2, Registry), erlang:element(3, Registry), Updated, erlang:element(5, Registry)};

        {error, Message} ->
            record_error(Registry, Message)
    end.

-spec capture_count_text(integer()) -> binary().
capture_count_text(Count) ->
    case Count of
        0 ->
            ~"no captures";

        1 ->
            ~"1 capture";

        _ ->
            <<(erlang:integer_to_binary(Count))/binary, " captures"/utf8>>
    end.

-spec missing_capture_message(list(dream_test@gherkin@step_trie:captured_value()), integer()) -> binary().
missing_capture_message(Captures, Index) ->
    <<<<<<"No capture at index "/utf8, (erlang:integer_to_binary(Index))/binary>>/binary, ": the step has "/utf8>>/binary, (capture_count_text(erlang:length(Captures)))/binary>>.

-spec describe_capture(dream_test@gherkin@step_trie:captured_value()) -> binary().
describe_capture(Captured) ->
    case Captured of
        {captured_int, Value} ->
            <<"the integer "/utf8, (erlang:integer_to_binary(Value))/binary>>;

        {captured_float, Value@1} ->
            <<"the float "/utf8, (gleam_stdlib:float_to_string(Value@1))/binary>>;

        {captured_string, Value@2} ->
            <<"the string "/utf8, (gleam@string:inspect(Value@2))/binary>>;

        {captured_word, Value@3} ->
            <<"the word "/utf8, (gleam@string:inspect(Value@3))/binary>>
    end.

-spec wrong_capture_message(integer(), dream_test@gherkin@step_trie:captured_value(), binary()) -> binary().
wrong_capture_message(Index, Captured, Expected) ->
    <<<<<<<<<<"Capture "/utf8, (erlang:integer_to_binary(Index))/binary>>/binary, " is "/utf8>>/binary, (describe_capture(Captured))/binary>>/binary, ", not "/utf8>>/binary, Expected/binary>>.

-spec list_at_loop(list(NCX), integer(), integer()) -> gleam@option:option(NCX).
list_at_loop(Items, Target, Current) ->
    case Items of
        [] ->
            none;

        [Head | Tail] ->
            case Current =:= Target of
                true ->
                    {some, Head};

                false ->
                    list_at_loop(Tail, Target, Current + 1)
            end
    end.

-spec list_at(list(NCU), integer()) -> gleam@option:option(NCU).
list_at(Items, Index) ->
    list_at_loop(Items, Index, 0).

-spec get_int(list(dream_test@gherkin@step_trie:captured_value()), integer()) -> {ok, integer()} | {error, binary()}.
-doc(~" Get an Int capture by index (0-based).

 Returns the captured integer value at the given index, or an error
 if the index is out of bounds or the value isn't an integer.

 ## Parameters

 - `captures`: List of captured values from StepContext
 - `index`: 0-based index of the capture to retrieve

 ## Example

 ### Read an integer capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/get_int.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{type StepContext, get_int}

 pub fn step_int(_value: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }
 ```
").
get_int(Captures, Index) ->
    case list_at(Captures, Index) of
        {some, {captured_int, Value}} ->
            {ok, Value};

        {some, Other} ->
            {error, wrong_capture_message(Index, Other, ~"an integer")};

        none ->
            {error, missing_capture_message(Captures, Index)}
    end.

-spec get_float(list(dream_test@gherkin@step_trie:captured_value()), integer()) -> {ok, float()} | {error, binary()}.
-doc(~" Get a Float capture by index (0-based).

 Returns the captured float value at the given index, or an error
 if the index is out of bounds or the value isn't a float.

 ## Parameters

 - `captures`: List of captured values from StepContext
 - `index`: 0-based index of the capture to retrieve

 ## Example

 ### Read a float capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/get_float.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{type StepContext, get_float}

 pub fn step_float(
   _value: Float,
   context: StepContext,
 ) -> Result(Float, String) {
   get_float(context.captures, 0)
 }
 ```
").
get_float(Captures, Index) ->
    case list_at(Captures, Index) of
        {some, {captured_float, Value}} ->
            {ok, Value};

        {some, Other} ->
            {error, wrong_capture_message(Index, Other, ~"a float")};

        none ->
            {error, missing_capture_message(Captures, Index)}
    end.

-spec get_string(list(dream_test@gherkin@step_trie:captured_value()), integer()) -> {ok, binary()} | {error, binary()}.
-doc(~" Get a String capture by index (0-based).

 Returns the captured string value at the given index. Works for
 both {string} (quoted) and {word} captures.

 ## Parameters

 - `captures`: List of captured values from StepContext
 - `index`: 0-based index of the capture to retrieve

 ## Example

 ### Read a string capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/get_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{type StepContext, get_string}

 pub fn step_string(
   _value: String,
   context: StepContext,
 ) -> Result(String, String) {
   get_string(context.captures, 0)
 }
 ```
").
get_string(Captures, Index) ->
    case list_at(Captures, Index) of
        {some, {captured_string, Value}} ->
            {ok, Value};

        {some, {captured_word, Value@1}} ->
            {ok, Value@1};

        {some, Other} ->
            {error, wrong_capture_message(Index, Other, ~"a string")};

        none ->
            {error, missing_capture_message(Captures, Index)}
    end.

-spec get_word(list(dream_test@gherkin@step_trie:captured_value()), integer()) -> {ok, binary()} | {error, binary()}.
-doc(~" Get a word capture by index (0-based).

 Returns the captured word value at the given index. Works for
 both {word} and {} (anonymous) captures.

 ## Parameters

 - `captures`: List of captured values from StepContext
 - `index`: 0-based index of the capture to retrieve

 ## Example

 ### Read a word capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/get_word.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{type StepContext, get_word}

 pub fn step_word(
   _value: String,
   context: StepContext,
 ) -> Result(String, String) {
   get_word(context.captures, 0)
 }
 ```
").
get_word(Captures, Index) ->
    case list_at(Captures, Index) of
        {some, {captured_word, Value}} ->
            {ok, Value};

        {some, {captured_string, Value@1}} ->
            {ok, Value@1};

        {some, Other} ->
            {error, wrong_capture_message(Index, Other, ~"a word")};

        none ->
            {error, missing_capture_message(Captures, Index)}
    end.

-spec capture_count(list(dream_test@gherkin@step_trie:captured_value())) -> integer().
-doc(~" Get the number of captures.

 Returns the total number of values captured from placeholders.

 ## Parameters

 - `captures`: List of captured values from StepContext

 ## Example

 ### Count the captures of a match <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/steps/find_step.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/steps.{
   type StepContext, capture_count, find_step, get_int, given, new,
 }
 import dream_test/gherkin/types.{GivenPhase}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/result

 fn step_count(_count: Int, context: StepContext) -> Result(Int, String) {
   get_int(context.captures, 0)
 }

 pub fn item_count_step_has_one_capture() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   let registry = new(initial: 0) |> given(\"I have {int} items\", step_count)

   use matched <- result.try(find_step(registry, GivenPhase, \"I have 3 items\"))

   capture_count(matched.captures)
   |> should
   |> be_equal(1)
   |> or_fail_with(\"expected exactly one capture\")
 }
 ```
").
capture_count(Captures) ->
    erlang:length(Captures).

