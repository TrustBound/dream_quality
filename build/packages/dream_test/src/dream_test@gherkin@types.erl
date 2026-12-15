-module(dream_test@gherkin@types).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([scenario_keyword_to_string/1, keyword_to_string/1, keyword_from_string/1, resolve_phase/2, phase_to_string/1, empty_examples/0, empty_background/0]).
-export_type([step_keyword/0, step_phase/0, doc_string/0, data_table/0, step/0, background/0, examples_table/0, examples/0, scenario_keyword/0, scenario/0, rule/0, feature/0]).
-moduledoc(~" Gherkin types for dream_test.

 These are the data structures produced by the Gherkin parser and consumed
 by the feature/discovery APIs. Most users won’t construct them directly,
 but they’re useful when you’re integrating your own parser or tooling.

 ## Example

 Use this when building BDD suites (e.g. in a snippet `tests()` function).

 ### Turn a step keyword into text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/keyword_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{Given, keyword_to_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types

 pub fn given_reads_as_given() -> Result(dream_types.AssertionResult, String) {
   keyword_to_string(Given)
   |> should
   |> be_equal(\"Given\")
   |> or_fail_with(\"expected Given\")
 }
 ```").

-type step_keyword() :: given | 'when' | then | 'and' | but | asterisk.

-type step_phase() :: given_phase | when_phase | then_phase.

-type doc_string() :: {doc_string, binary(), gleam@option:option(binary())}.

-type data_table() :: {data_table, list(list(binary()))}.

-type step() :: {step, step_keyword(), binary(), gleam@option:option(doc_string()), gleam@option:option(data_table()), gleam@option:option(integer())}.

-type background() :: {background, binary(), gleam@option:option(binary()), list(step())}.

-type examples_table() :: {examples_table, list(binary()), list(list(binary()))}.

-type examples() :: {examples, binary(), gleam@option:option(binary()), list(binary()), gleam@option:option(examples_table())}.

-type scenario_keyword() :: keyword_scenario | keyword_example | keyword_scenario_outline | keyword_scenario_template.

-type scenario() :: {scenario, scenario_keyword(), binary(), gleam@option:option(binary()), list(binary()), list(step()), list(examples())}.

-type rule() :: {rule, binary(), gleam@option:option(binary()), list(binary()), gleam@option:option(background()), list(scenario())}.

-type feature() :: {feature, binary(), gleam@option:option(binary()), gleam@option:option(binary()), list(binary()), gleam@option:option(background()), list(scenario()), list(rule())}.

-spec scenario_keyword_to_string(scenario_keyword()) -> binary().
-doc(~" Convert a ScenarioKeyword to the keyword text used in a `.feature` file.

 ## Example

 ### Turn an Example keyword into text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/scenario_keyword_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{KeywordExample, scenario_keyword_to_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types

 pub fn example_reads_as_example() -> Result(dream_types.AssertionResult, String) {
   scenario_keyword_to_string(KeywordExample)
   |> should
   |> be_equal(\"Example\")
   |> or_fail_with(\"expected Example\")
 }
 ```
").
scenario_keyword_to_string(Keyword) ->
    case Keyword of
        keyword_scenario ->
            ~"Scenario";

        keyword_example ->
            ~"Example";

        keyword_scenario_outline ->
            ~"Scenario Outline";

        keyword_scenario_template ->
            ~"Scenario Template"
    end.

-spec keyword_to_string(step_keyword()) -> binary().
-doc(~" Convert a StepKeyword to its string representation.

 ## Example

 ### Turn a step keyword into text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/keyword_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{Given, keyword_to_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types

 pub fn given_reads_as_given() -> Result(dream_types.AssertionResult, String) {
   keyword_to_string(Given)
   |> should
   |> be_equal(\"Given\")
   |> or_fail_with(\"expected Given\")
 }
 ```
").
keyword_to_string(Keyword) ->
    case Keyword of
        given ->
            ~"Given";

        'when' ->
            ~"When";

        then ->
            ~"Then";

        'and' ->
            ~"And";

        but ->
            ~"But";

        asterisk ->
            ~"*"
    end.

-spec keyword_from_string(binary()) -> gleam@option:option(step_keyword()).
-doc(~" Parse a string to a StepKeyword.

 Returns the keyword if recognized, or None for unknown strings.

 ## Example

 ### Read a step keyword from text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/keyword_from_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{Then, keyword_from_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/option.{Some}

 pub fn then_text_reads_as_then() -> Result(dream_types.AssertionResult, String) {
   keyword_from_string(\"Then\")
   |> should
   |> be_equal(Some(Then))
   |> or_fail_with(\"expected Some(Then)\")
 }
 ```
").
keyword_from_string(Text) ->
    case Text of
        ~"Given" ->
            {some, given};

        ~"When" ->
            {some, 'when'};

        ~"Then" ->
            {some, then};

        ~"And" ->
            {some, 'and'};

        ~"But" ->
            {some, but};

        ~"*" ->
            {some, asterisk};

        _ ->
            none
    end.

-spec resolve_phase(step_keyword(), gleam@option:option(step_phase())) -> {ok, step_phase()} | {error, nil}.
-doc(~" Find the phase of a step from its keyword and the phase of the step
 before it.

 `Given`, `When` and `Then` give their own phase. `And`, `But` and `*` give
 the phase of the step before them, so they need a previous phase. With no
 previous phase (`None`), they give `Error(Nil)`: a scenario cannot start
 with `And`, `But` or `*` unless a Background step comes before it.

 ## Example

 ### Resolve the phase of an And step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/resolve_phase.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{And, GivenPhase, resolve_phase}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/option.{Some}

 pub fn and_after_given_is_a_given_step() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   resolve_phase(keyword: And, previous: Some(GivenPhase))
   |> should
   |> be_equal(Ok(GivenPhase))
   |> or_fail_with(\"expected And after Given to be a Given step\")
 }
 ```
").
resolve_phase(Keyword, Previous) ->
    case Keyword of
        given ->
            {ok, given_phase};

        'when' ->
            {ok, when_phase};

        then ->
            {ok, then_phase};

        'and' ->
            gleam@option:to_result(Previous, nil);

        but ->
            gleam@option:to_result(Previous, nil);

        asterisk ->
            gleam@option:to_result(Previous, nil)
    end.

-spec phase_to_string(step_phase()) -> binary().
-doc(~" Convert a StepPhase to the name of its keyword.

 ## Example

 ### Turn a phase into text <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/phase_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{WhenPhase, phase_to_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types

 pub fn when_phase_reads_as_when() -> Result(dream_types.AssertionResult, String) {
   phase_to_string(WhenPhase)
   |> should
   |> be_equal(\"When\")
   |> or_fail_with(\"expected When\")
 }
 ```
").
phase_to_string(Phase) ->
    case Phase of
        given_phase ->
            ~"Given";

        when_phase ->
            ~"When";

        then_phase ->
            ~"Then"
    end.

-spec empty_examples() -> examples_table().
-doc(~" Create an empty examples table.

 Useful as a default value or for testing.

 ## Example

 ### Make an empty examples table <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/empty_examples.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{ExamplesTable, empty_examples}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types

 pub fn empty_examples_have_no_rows() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   empty_examples()
   |> should
   |> be_equal(ExamplesTable(headers: [], rows: []))
   |> or_fail_with(\"expected empty examples table\")
 }
 ```
").
empty_examples() ->
    {examples_table, [], []}.

-spec empty_background() -> background().
-doc(~" Create an empty background.

 Useful as a default value or for testing.

 ## Example

 ### Make an empty background <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/types/empty_background.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/types.{Background, empty_background}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/option.{None}

 pub fn empty_background_has_no_steps() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   empty_background()
   |> should
   |> be_equal(Background(name: \"\", description: None, steps: []))
   |> or_fail_with(\"expected empty background\")
 }
 ```
").
empty_background() ->
    {background, ~"", none, []}.

