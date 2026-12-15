-module(dream_test@matchers@boolean).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([be_true/1, be_false/1]).
-moduledoc(~" Boolean matchers for dream_test.

 These matchers check boolean values and are re-exported through
 `dream_test/matchers`.

 Use them in a matcher chain when you want to assert a boolean condition.

 ## Example

 ### Assert that a value is true <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/boolean/be_true.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_true, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn true_is_true() -> Result(AssertionResult, String) {
   True
   |> should
   |> be_true()
   |> or_fail_with(\"expected True\")
 }
 ```").

-spec check_is_true(boolean()) -> dream_test@types:match_result(boolean()).
check_is_true(Actual) ->
    case Actual of
        true ->
            {match_ok, true};

        false ->
            Payload = {boolean_failure, false, true},
            {match_failed, {assertion_failure, ~"be_true", ~"", {some, Payload}}}
    end.

-spec be_true(dream_test@types:match_result(boolean())) -> dream_test@types:match_result(boolean()).
-doc(~" Assert that a value is `True`.

 Use this when your value is expected to be `True` and you want a useful
 failure payload when it isn't.

 ## Example

 ### Assert that a value is true <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/boolean/be_true.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_true, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn true_is_true() -> Result(AssertionResult, String) {
   True
   |> should
   |> be_true()
   |> or_fail_with(\"expected True\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Bool)` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(Bool)` preserving the boolean for further chaining.
").
be_true(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_true(Actual)
    end.

-spec check_is_false(boolean()) -> dream_test@types:match_result(boolean()).
check_is_false(Actual) ->
    case Actual of
        false ->
            {match_ok, false};

        true ->
            Payload = {boolean_failure, true, false},
            {match_failed, {assertion_failure, ~"be_false", ~"", {some, Payload}}}
    end.

-spec be_false(dream_test@types:match_result(boolean())) -> dream_test@types:match_result(boolean()).
-doc(~" Assert that a value is `False`.

 Use this when your value is expected to be `False` and you want a useful
 failure payload when it isn't.

 ## Example

 ### Assert that a value is false <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/boolean/be_false.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_false, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn false_is_false() -> Result(AssertionResult, String) {
   False
   |> should
   |> be_false()
   |> or_fail_with(\"expected False\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Bool)` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(Bool)` preserving the boolean for further chaining.
").
be_false(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_false(Actual)
    end.

