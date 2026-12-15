-module(dream_test@matchers@option).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([be_some/1, be_none/1]).
-moduledoc(~" Option matchers for dream_test.

 These matchers work with `Option(a)` values and are re-exported through
 `dream_test/matchers`.

 `be_some()` unwraps `Some(value)` so you can keep matching on the inner
 value. `be_none()` asserts the option is empty.

 ## Example

 ### Unwrap Some and check the inner value <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/option/be_some.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, be_some, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/option.{Some}

 pub fn some_holds_forty_two() -> Result(AssertionResult, String) {
   Some(42)
   |> should
   |> be_some()
   |> be_equal(42)
   |> or_fail_with(\"expected Some(42)\")
 }
 ```").

-spec check_is_some(gleam@option:option(OVO)) -> dream_test@types:match_result(OVO).
check_is_some(Actual) ->
    case Actual of
        {some, Value} ->
            {match_ok, Value};

        none ->
            Payload = {option_failure, ~"None", true},
            {match_failed, {assertion_failure, ~"be_some", ~"", {some, Payload}}}
    end.

-spec be_some(dream_test@types:match_result(gleam@option:option(OVK))) -> dream_test@types:match_result(OVK).
-doc(~" Assert that an `Option` is `Some` and extract its value.

 If the assertion passes, the inner value is passed to subsequent matchers.
 This enables chaining like `be_some() |> be_equal(42)`.

 ## Example

 ### Unwrap Some and check the inner value <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/option/be_some.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, be_some, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/option.{Some}

 pub fn some_holds_forty_two() -> Result(AssertionResult, String) {
   Some(42)
   |> should
   |> be_some()
   |> be_equal(42)
   |> or_fail_with(\"expected Some(42)\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Option(a))` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(a)`:
 - On `Some(value)`, the chain continues with the unwrapped `value`.
 - On `None`, the chain becomes failed and later matchers are skipped.
").
be_some(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_some(Actual)
    end.

-spec check_is_none(gleam@option:option(any())) -> dream_test@types:match_result(nil).
check_is_none(Actual) ->
    case Actual of
        none ->
            {match_ok, nil};

        {some, Value} ->
            Payload = {option_failure, <<<<"Some("/utf8, (gleam@string:inspect(Value))/binary>>/binary, ")"/utf8>>, false},
            {match_failed, {assertion_failure, ~"be_none", ~"", {some, Payload}}}
    end.

-spec be_none(dream_test@types:match_result(gleam@option:option(any()))) -> dream_test@types:match_result(nil).
-doc(~" Assert that an `Option` is `None`.

 ## Example

 ### Assert that an option is None <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/option/be_none.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_none, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/option.{None}

 pub fn none_is_empty() -> Result(AssertionResult, String) {
   None
   |> should
   |> be_none()
   |> or_fail_with(\"expected None\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Option(a))` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(Nil)` that continues the chain with `Nil` on success.
").
be_none(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_none(Actual)
    end.

