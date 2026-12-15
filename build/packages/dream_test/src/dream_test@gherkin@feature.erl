-module(dream_test@gherkin@feature).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([feature/3, scenario/2, with_tags/2, given/1, 'when'/1, then/1, 'and'/1, but/1, asterisk/1, background/1, feature_with_background/4]).
-export_type([inline_scenario/0, inline_step/0]).
-moduledoc(~" Build Gherkin features inline in Gleam code.

 Use this module when you do not want to keep `.feature` files on disk.
 `feature` and `feature_with_background` make a `TestSuite` whose
 top-level group is the Feature, as `steps.feature_suite` does.

 To run a parsed `.feature` file, use `steps.feature_suite`. To load
 `.feature` files by a pattern, use `gherkin/discover`.

 ## Example (inline DSL)

 ### Build a feature with a background <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/feature_with_background.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{
   and, background, feature_with_background, given, scenario, then, when,
   with_tags,
 }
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

 pub fn shopping_cart_feature() -> TestSuite {
   let steps =
     steps.new(initial: Cart(server_running: False, items: 0))
     |> steps.given(\"the server is running\", step_server_running)
     |> steps.given(\"the cart is empty\", step_empty_cart)
     |> steps.when(\"I add {int} items\", step_add_items)
     |> steps.then(\"the cart should have {int} items\", step_verify_count)

   let bg = background([given(\"the server is running\")])

   feature_with_background(\"Shopping Cart\", steps, bg, [
     scenario(\"Adding items\", [
       given(\"the cart is empty\"),
       when(\"I add 3 items\"),
       then(\"the cart should have 3 items\"),
     ])
       |> with_tags([\"smoke\"]),
     scenario(\"Adding more items\", [
       given(\"the cart is empty\"),
       when(\"I add 2 items\"),
       and(\"I add 3 items\"),
       then(\"the cart should have 5 items\"),
     ]),
   ])
 }
 ```").

-type inline_scenario() :: {inline_scenario, binary(), list(inline_step()), list(binary())}.

-type inline_step() :: {inline_step, dream_test@gherkin@types:step_keyword(), binary()}.

-spec inline_to_parsed_step(inline_step()) -> dream_test@gherkin@types:step().
inline_to_parsed_step(Inline) ->
    {step, erlang:element(2, Inline), erlang:element(3, Inline), none, none, none}.

-spec inline_to_parsed_scenario(inline_scenario()) -> dream_test@gherkin@types:scenario().
inline_to_parsed_scenario(Inline) ->
    Parsed_steps = gleam@list:map(erlang:element(3, Inline), fun inline_to_parsed_step/1),
    {scenario, keyword_scenario, erlang:element(2, Inline), none, erlang:element(4, Inline), Parsed_steps, []}.

-spec feature(binary(), dream_test@gherkin@steps:step_registry(any()), list(inline_scenario())) -> dream_test@suite:test_suite().
-doc(~" Define a feature inline in Gleam code.

 Creates a TestSuite from inline scenario definitions without needing
 a `.feature` file.

 ## Parameters

 - `name`: Feature name
 - `registry`: Step registry with step definitions
 - `scenarios`: List of inline scenarios

 ## Returns

 A TestSuite that can be run with `runner.new([suite]) |> runner.run()`.

 ## Example

 ### Build an inline feature <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/feature.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{but, feature, given, scenario, then, when}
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

 pub fn shopping_cart_feature() -> TestSuite {
   let steps =
     steps.new(initial: 0)
     |> steps.given(\"I have {int} items in my cart\", step_have_items)
     |> steps.when(\"I add {int} more items\", step_add_items)
     |> steps.then(\"I should have {int} items total\", step_should_have)

   feature(\"Shopping Cart\", steps, [
     scenario(\"Adding items to cart\", [
       given(\"I have 3 items in my cart\"),
       when(\"I add 2 more items\"),
       then(\"I should have 5 items total\"),
       but(\"I should have 5 items total\"),
     ]),
   ])
 }
 ```").
feature(Name, Registry, Scenarios) ->
    Parsed_scenarios = gleam@list:map(Scenarios, fun inline_to_parsed_scenario/1),
    Parsed_feature = {feature, Name, none, none, [], none, Parsed_scenarios, []},
    dream_test@gherkin@steps:feature_suite(Registry, Parsed_feature).

-spec scenario(binary(), list(inline_step())) -> inline_scenario().
-doc(~" Define an inline scenario.

 ## Parameters

 - `name`: Scenario name
 - `steps`: List of inline steps

 ## Example

 ### Build an inline scenario <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/scenario.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{
   type InlineScenario, but, given, scenario, then, when,
 }

 pub fn adding_items_scenario() -> InlineScenario {
   scenario(\"Adding items to cart\", [
     given(\"I have 3 items in my cart\"),
     when(\"I add 2 more items\"),
     then(\"I should have 5 items total\"),
     but(\"I should have 5 items total\"),
   ])
 }
 ```
").
scenario(Name, Inline_steps) ->
    {inline_scenario, Name, Inline_steps, []}.

-spec with_tags(inline_scenario(), list(binary())) -> inline_scenario().
-doc(~" Add tags to a Gherkin scenario for filtering.

 ## Example

 ### Tag a scenario <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/with_tags.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{
   type InlineScenario, given, scenario, then, when, with_tags,
 }

 pub fn smoke_scenario() -> InlineScenario {
   scenario(\"Adding items\", [
     given(\"the cart is empty\"),
     when(\"I add 3 items\"),
     then(\"the cart should have 3 items\"),
   ])
   |> with_tags([\"smoke\"])
 }
 ```

 ## Note

 This function is for Gherkin scenarios. For unit tests (`it`), use
 `dream_test/unit.with_tags` instead.
").
with_tags(Inline_scenario, Tags) ->
    {inline_scenario, erlang:element(2, Inline_scenario), erlang:element(3, Inline_scenario), Tags}.

-spec given(binary()) -> inline_step().
-doc(~" Create a Given step for inline DSL.

 ## Example

 ### Write a Given step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/given.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, given}

 pub fn empty_cart_step() -> InlineStep {
   given(\"the cart is empty\")
 }
 ```
").
given(Text) ->
    {inline_step, given, Text}.

-spec 'when'(binary()) -> inline_step().
-doc(~" Create a When step for inline DSL.

 ## Example

 ### Write a When step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/when.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, when}

 pub fn add_items_step() -> InlineStep {
   when(\"I add 3 items\")
 }
 ```
").
'when'(Text) ->
    {inline_step, 'when', Text}.

-spec then(binary()) -> inline_step().
-doc(~" Create a Then step for inline DSL.

 ## Example

 ### Write a Then step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/then.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, then}

 pub fn cart_count_step() -> InlineStep {
   then(\"the cart should have 3 items\")
 }
 ```
").
then(Text) ->
    {inline_step, then, Text}.

-spec 'and'(binary()) -> inline_step().
-doc(~" Create an And step for inline DSL.

 ## Example

 ### Write an And step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/and.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, and}

 pub fn add_more_items_step() -> InlineStep {
   and(\"I add 3 items\")
 }
 ```
").
'and'(Text) ->
    {inline_step, 'and', Text}.

-spec but(binary()) -> inline_step().
-doc(~" Create a But step for inline DSL.

 ## Example

 ### Write a But step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/but.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, but}

 pub fn total_step() -> InlineStep {
   but(\"I should have 5 items total\")
 }
 ```
").
but(Text) ->
    {inline_step, but, Text}.

-spec asterisk(binary()) -> inline_step().
-doc(~" Create a `*` step for inline DSL.

 A `*` step takes the phase of the step before it, like `and` and `but`.
 Use it for a list of steps where Given, When or Then reads badly.

 ## Example

 ### Write an asterisk step <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/asterisk.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{type InlineStep, asterisk}

 pub fn pack_passport_step() -> InlineStep {
   asterisk(\"I pack a passport\")
 }
 ```
").
asterisk(Text) ->
    {inline_step, asterisk, Text}.

-spec background(list(inline_step())) -> list(dream_test@gherkin@types:step()).
-doc(~" Define a background for inline features.

 Background steps run before each scenario.

 ## Example

 ### Build background steps <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/background.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{background, given}
 import dream_test/gherkin/types.{type Step}

 pub fn server_background() -> List(Step) {
   background([given(\"the server is running\")])
 }
 ```
").
background(Inline_steps) ->
    gleam@list:map(Inline_steps, fun inline_to_parsed_step/1).

-spec feature_with_background(binary(), dream_test@gherkin@steps:step_registry(any()), list(dream_test@gherkin@types:step()), list(inline_scenario())) -> dream_test@suite:test_suite().
-doc(~" Define a feature with a background.

 ## Parameters

 - `name`: Feature name
 - `registry`: Step registry
 - `background_steps`: Steps to run before each scenario
 - `scenarios`: List of inline scenarios

 ## Example

 ### Build a feature with a background <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/feature/feature_with_background.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/feature.{
   and, background, feature_with_background, given, scenario, then, when,
   with_tags,
 }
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

 pub fn shopping_cart_feature() -> TestSuite {
   let steps =
     steps.new(initial: Cart(server_running: False, items: 0))
     |> steps.given(\"the server is running\", step_server_running)
     |> steps.given(\"the cart is empty\", step_empty_cart)
     |> steps.when(\"I add {int} items\", step_add_items)
     |> steps.then(\"the cart should have {int} items\", step_verify_count)

   let bg = background([given(\"the server is running\")])

   feature_with_background(\"Shopping Cart\", steps, bg, [
     scenario(\"Adding items\", [
       given(\"the cart is empty\"),
       when(\"I add 3 items\"),
       then(\"the cart should have 3 items\"),
     ])
       |> with_tags([\"smoke\"]),
     scenario(\"Adding more items\", [
       given(\"the cart is empty\"),
       when(\"I add 2 items\"),
       and(\"I add 3 items\"),
       then(\"the cart should have 5 items\"),
     ]),
   ])
 }
 ```").
feature_with_background(Name, Registry, Background_steps, Scenarios) ->
    Parsed_scenarios = gleam@list:map(Scenarios, fun inline_to_parsed_scenario/1),
    Parsed_feature = {feature, Name, none, none, [], {some, {background, ~"", none, Background_steps}}, Parsed_scenarios, []},
    dream_test@gherkin@steps:feature_suite(Registry, Parsed_feature).

