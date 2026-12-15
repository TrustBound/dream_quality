-module(dream_test@matchers@result).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([be_ok/1, be_error/1]).
-moduledoc(~" Result matchers for dream_test.

 These matchers work with `Result(a, e)` values and are re-exported through
 `dream_test/matchers`.

 `be_ok()` unwraps `Ok(value)` so you can keep matching on the inner value.
 `be_error()` unwraps `Error(value)` so you can match on the error value.

 ## Example

 ### Unwrap Ok and check the value <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/result/be_ok.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ok_holds_hello() -> Result(AssertionResult, String) {
   Ok(\"hello\")
   |> should
   |> be_ok()
   |> be_equal(\"hello\")
   |> or_fail_with(\"expected Ok(\\\"hello\\\")\")
 }
 ```").

-spec check_is_ok({ok, OXC} | {error, any()}) -> dream_test@types:match_result(OXC).
check_is_ok(Actual) ->
    case Actual of
        {ok, Value} ->
            {match_ok, Value};

        {error, Error} ->
            Payload = {result_failure, <<<<"Error("/utf8, (gleam@string:inspect(Error))/binary>>/binary, ")"/utf8>>, true},
            {match_failed, {assertion_failure, ~"be_ok", ~"", {some, Payload}}}
    end.

-spec be_ok(dream_test@types:match_result({ok, OWW} | {error, any()})) -> dream_test@types:match_result(OWW).
-doc(~" Assert that a `Result` is `Ok` and extract its value.

 If the assertion passes, the `Ok` value is passed to subsequent matchers.
 This enables chaining like `be_ok() |> be_equal(\"...\")`.

 ## Example

 ### Unwrap Ok and check the value <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/result/be_ok.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ok_holds_hello() -> Result(AssertionResult, String) {
   Ok(\"hello\")
   |> should
   |> be_ok()
   |> be_equal(\"hello\")
   |> or_fail_with(\"expected Ok(\\\"hello\\\")\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Result(a, e))` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(a)`:
 - On `Ok(value)`, the chain continues with the unwrapped `value`.
 - On `Error(_)`, the chain becomes failed and later matchers are skipped.
").
be_ok(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_ok(Actual)
    end.

-spec check_is_error({ok, any()} | {error, OXO}) -> dream_test@types:match_result(OXO).
check_is_error(Actual) ->
    case Actual of
        {error, Error} ->
            {match_ok, Error};

        {ok, Value} ->
            Payload = {result_failure, <<<<"Ok("/utf8, (gleam@string:inspect(Value))/binary>>/binary, ")"/utf8>>, false},
            {match_failed, {assertion_failure, ~"be_error", ~"", {some, Payload}}}
    end.

-spec be_error(dream_test@types:match_result({ok, any()} | {error, OXI})) -> dream_test@types:match_result(OXI).
-doc(~" Assert that a `Result` is `Error` and extract the error value.

 If the assertion passes, the error value is passed to subsequent matchers.
 This enables chaining like `be_error() |> be_equal(\"...\")`.

 ## Example

 ### Unwrap Error and check the error value <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/result/be_error.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, be_error, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn error_holds_nope() -> Result(AssertionResult, String) {
   Error(\"nope\")
   |> should
   |> be_error()
   |> be_equal(\"nope\")
   |> or_fail_with(\"expected Error(\\\"nope\\\")\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(Result(a, e))` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(e)`:
 - On `Error(value)`, the chain continues with the unwrapped error `value`.
 - On `Ok(_)`, the chain becomes failed and later matchers are skipped.
").
be_error(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_is_error(Actual)
    end.

