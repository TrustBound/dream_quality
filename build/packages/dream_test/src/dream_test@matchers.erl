-module(dream_test@matchers).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([should/1, or_fail_with/2, fail_with/1, succeed/0]).
-moduledoc(~" Matcher API for Dream Test.

 Matchers are small functions you pipe values through to produce the value a
 Dream Test `it(...)` body returns: `Result(AssertionResult, String)`.

 You’ll typically:

 - Start with `should` (wrap a value for matching)
 - Apply one or more matchers (like `be_equal`, `be_some`, `contain_string`)
 - Finish with `or_fail_with(\"...\")` to produce the final test result

 ## Available Matchers

 | Category       | Matchers                                                    |
 |----------------|-------------------------------------------------------------|
 | **Equality**   | `be_equal`, `not_equal`                                     |
 | **Boolean**    | `be_true`, `be_false`                                       |
 | **Option**     | `be_some`, `be_none`                                        |
 | **Result**     | `be_ok`, `be_error`                                         |
 | **Collections**| `contain`, `not_contain`, `have_length`, `be_empty`         |
 | **Comparison** | `be_greater_than`, `be_less_than`, `be_at_least`, `be_at_most`, `be_between`, `be_in_range`, `be_greater_than_float`, `be_less_than_float` |
 | **String**     | `start_with`, `end_with`, `contain_string`, `match_regex`   |
 | **Snapshot**   | `match_snapshot`, `match_snapshot_inspect`                  |

 ## Chaining Matchers

 Some matchers “unwrap” values:
 - `be_some()` turns `Option(a)` into `a`
 - `be_ok()` turns `Result(a, e)` into `a`

 That’s why you can chain checks after them.

 ## Explicit failures

 Sometimes you need to explicitly return “pass” or “fail” from a branch of a
 `case` expression. Use `succeed()` / `fail_with(\"...\")` for that.

 ## Imports

 You can import individual matchers, or import the whole module and qualify
 with `matchers.`. The examples in these docs assume you imported the matcher
 functions you’re using.").

-spec should(PFK) -> dream_test@types:match_result(PFK).
-doc(~" Start a matcher chain.

 This wraps a value so it can be piped through matchers.
 Every matcher chain starts with `should`.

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

 - `value`: any value you want to make assertions about

 ## Returns

 A `MatchResult(a)` containing `value`. Subsequent matchers will either:
 - preserve this value (for “checking” matchers), or
 - transform it (for “unwrapping” matchers like `be_some` / `be_ok`).").
should(Value) ->
    {match_ok, Value}.

-spec or_fail_with_assertion(dream_test@types:match_result(any()), binary()) -> dream_test@types:assertion_result().
or_fail_with_assertion(Result, Message) ->
    case Result of
        {match_ok, _} ->
            assertion_ok;

        {match_failed, Failure} ->
            {assertion_failed, {assertion_failure, erlang:element(2, Failure), Message, erlang:element(4, Failure)}}
    end.

-spec or_fail_with(dream_test@types:match_result(any()), binary()) -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
-doc(~" Complete a matcher chain and provide a failure message.

 This is the **terminal operation** that ends every matcher chain. It
 converts the `MatchResult` into an `AssertionResult` that the test runner
 understands.

 If the matcher passed, returns `AssertionOk`. If it failed, returns
 `AssertionFailed` with the provided message.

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

 - `result`: the `MatchResult(a)` produced by `should` and matchers
 - `message`: message to show if the chain failed

 ## Returns

 A `Result(AssertionResult, String)` so test bodies can return it directly:

 - `Ok(AssertionOk)` when the chain passed
 - `Ok(AssertionFailed(...))` when the chain failed

 (This function currently never returns `Error`, but the `Result` shape keeps
 test bodies uniform for `dream_test/unit`: `fn() { ... } -> Result(AssertionResult, String)`.)

 ## Writing Good Messages

 Good failure messages explain **what should have happened**:
 - ✓ \"User should be authenticated after login\"
 - ✓ \"Cart total should include tax\"
 - ✗ \"wrong\"
 - ✗ \"failed\"
").
or_fail_with(Result, Message) ->
    {ok, or_fail_with_assertion(Result, Message)}.

-spec fail_with(binary()) -> dream_test@types:assertion_result().
-doc(~" Explicitly fail a test with a message.

 Use this when you need to fail a test in a conditional branch where
 the normal matcher chain doesn't apply.

 ## Example

 ### Fail or succeed in a case branch <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/fail_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{fail_with, succeed}
 import dream_test/types.{type AssertionResult}

 pub fn one_plus_one_is_two() -> Result(AssertionResult, String) {
   Ok(case 1 + 1 {
     2 -> succeed()
     _ -> fail_with(\"expected 1 + 1 to be 2\")
   })
 }
 ```

 ## When to Use

 - In `case` branches that represent unexpected states
 - When testing that something does NOT happen
 - As a placeholder for unimplemented test branches

 ## Returns

 An `AssertionResult` you can wrap in `Ok(...)` from a test body.

 If you want to abort a test immediately (rather than “failing a matcher”),
 return `Error(\"...\")` from the test body instead.
").
fail_with(Message) ->
    {assertion_failed, {assertion_failure, ~"fail_with", Message, none}}.

-spec succeed() -> dream_test@types:assertion_result().
-doc(~" Explicitly mark a matcher chain as successful.

 Use this when you need to explicitly succeed in a conditional branch,
 as the counterpart to `fail_with`.

 ## Example

 ### Fail or succeed in a case branch <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/fail_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{fail_with, succeed}
 import dream_test/types.{type AssertionResult}

 pub fn one_plus_one_is_two() -> Result(AssertionResult, String) {
   Ok(case 1 + 1 {
     2 -> succeed()
     _ -> fail_with(\"expected 1 + 1 to be 2\")
   })
 }
 ```

 ## When to Use

 - In `case` branches where success is the expected outcome
 - When all branches of a case must return an `AssertionResult`
 - To make intent explicit rather than relying on implicit success

 ## Returns

 `AssertionOk`.
").
succeed() ->
    assertion_ok.

