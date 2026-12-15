-module(dream_test@matchers@equality).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([be_equal/2, not_equal/2]).
-moduledoc(~" Equality matchers for dream_test.

 These matchers compare values using Gleam's structural equality and are
 re-exported through `dream_test/matchers`.

 ## Example

 ### Assert that two values are equal <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/equality/be_equal.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn sum_equals_five() -> Result(AssertionResult, String) {
   2 + 3
   |> should
   |> be_equal(5)
   |> or_fail_with(\"2 + 3 should equal 5\")
 }
 ```").

-spec inspect_value(any()) -> binary().
inspect_value(Value) ->
    gleam@string:inspect(Value).

-spec check_equal(OUE, OUE) -> dream_test@types:match_result(OUE).
check_equal(Actual, Expected) ->
    case Actual =:= Expected of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {equality_failure, inspect_value(Actual), inspect_value(Expected)},
            {match_failed, {assertion_failure, ~"be_equal", ~"", {some, Payload}}}
    end.

-spec be_equal(dream_test@types:match_result(OUB), OUB) -> dream_test@types:match_result(OUB).
-doc(~" Assert that a value equals the expected value.

 Uses Gleam's structural equality (`==`). Works with any type that
 supports equality comparison.

 ## Example

 ### Assert that two values are equal <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/equality/be_equal.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn sum_equals_five() -> Result(AssertionResult, String) {
   2 + 3
   |> should
   |> be_equal(5)
   |> or_fail_with(\"2 + 3 should equal 5\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(a)` produced by `should` (or a previous matcher)
 - `expected`: the value you expect the actual value to equal

 ## Returns

 A `MatchResult(a)`:
 - On success, preserves the original value for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
be_equal(Value_or_result, Expected) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_equal(Actual, Expected)
    end.

-spec check_not_equal(OUJ, OUJ) -> dream_test@types:match_result(OUJ).
check_not_equal(Actual, Unexpected) ->
    case Actual /= Unexpected of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {equality_failure, inspect_value(Actual), <<"not "/utf8, (inspect_value(Unexpected))/binary>>},
            {match_failed, {assertion_failure, ~"not_equal", ~"", {some, Payload}}}
    end.

-spec not_equal(dream_test@types:match_result(OUG), OUG) -> dream_test@types:match_result(OUG).
-doc(~" Assert that a value does not equal the unexpected value.

 Uses Gleam's structural inequality (`!=`).

 ## Example

 ### Assert that two values are not equal <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/equality/not_equal.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{not_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn sum_does_not_equal_three() -> Result(AssertionResult, String) {
   10 + 3
   |> should
   |> not_equal(3)
   |> or_fail_with(\"10 + 3 should not equal 3\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(a)` produced by `should` (or a previous matcher)
 - `unexpected`: the value you expect the actual value to *not* equal

 ## Returns

 A `MatchResult(a)`:
 - On success, preserves the original value for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
not_equal(Value_or_result, Unexpected) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_not_equal(Actual, Unexpected)
    end.

