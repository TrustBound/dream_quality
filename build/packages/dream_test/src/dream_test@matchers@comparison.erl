-module(dream_test@matchers@comparison).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([be_greater_than/2, be_less_than/2, be_at_least/2, be_at_most/2, be_between/3, be_in_range/3, be_greater_than_float/2, be_less_than_float/2]).
-moduledoc(~" Comparison matchers for dream_test.

 These matchers compare numeric values and are re-exported through
 `dream_test/matchers`.

 Use them to assert ordering relationships (greater-than, less-than, in a
 range, etc.) while preserving the numeric value for further chaining.

 ## Example

 ### Assert that an integer is greater than another <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_greater_than.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_greater_than, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_greater_than_zero() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_greater_than(0)
   |> or_fail_with(\"expected 10 to be greater than 0\")
 }
 ```").

-spec check_greater_than(integer(), integer()) -> dream_test@types:match_result(integer()).
check_greater_than(Actual, Threshold) ->
    case Actual > Threshold of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<"> "/utf8, (erlang:integer_to_binary(Threshold))/binary>>, ~"be_greater_than"},
            {match_failed, {assertion_failure, ~"be_greater_than", ~"", {some, Payload}}}
    end.

-spec be_greater_than(dream_test@types:match_result(integer()), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is greater than a threshold.

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `threshold`: the value the actual integer must be greater than

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is greater than another <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_greater_than.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_greater_than, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_greater_than_zero() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_greater_than(0)
   |> or_fail_with(\"expected 10 to be greater than 0\")
 }
 ```
").
be_greater_than(Value_or_result, Threshold) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_greater_than(Actual, Threshold)
    end.

-spec check_less_than(integer(), integer()) -> dream_test@types:match_result(integer()).
check_less_than(Actual, Threshold) ->
    case Actual < Threshold of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<"< "/utf8, (erlang:integer_to_binary(Threshold))/binary>>, ~"be_less_than"},
            {match_failed, {assertion_failure, ~"be_less_than", ~"", {some, Payload}}}
    end.

-spec be_less_than(dream_test@types:match_result(integer()), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is less than a threshold.

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `threshold`: the value the actual integer must be less than

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is less than another <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_less_than.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_less_than, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_less_than_one_hundred() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_less_than(100)
   |> or_fail_with(\"expected 10 to be less than 100\")
 }
 ```
").
be_less_than(Value_or_result, Threshold) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_less_than(Actual, Threshold)
    end.

-spec check_at_least(integer(), integer()) -> dream_test@types:match_result(integer()).
check_at_least(Actual, Minimum) ->
    case Actual >= Minimum of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<">= "/utf8, (erlang:integer_to_binary(Minimum))/binary>>, ~"be_at_least"},
            {match_failed, {assertion_failure, ~"be_at_least", ~"", {some, Payload}}}
    end.

-spec be_at_least(dream_test@types:match_result(integer()), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is at least a minimum value (>=).

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `minimum`: the minimum allowed value (inclusive)

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is at least a minimum <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_at_least.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_at_least, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_at_least_ten() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_at_least(10)
   |> or_fail_with(\"expected 10 to be at least 10\")
 }
 ```
").
be_at_least(Value_or_result, Minimum) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_at_least(Actual, Minimum)
    end.

-spec check_at_most(integer(), integer()) -> dream_test@types:match_result(integer()).
check_at_most(Actual, Maximum) ->
    case Actual =< Maximum of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<"<= "/utf8, (erlang:integer_to_binary(Maximum))/binary>>, ~"be_at_most"},
            {match_failed, {assertion_failure, ~"be_at_most", ~"", {some, Payload}}}
    end.

-spec be_at_most(dream_test@types:match_result(integer()), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is at most a maximum value (<=).

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `maximum`: the maximum allowed value (inclusive)

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is at most a maximum <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_at_most.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_at_most, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_at_most_ten() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_at_most(10)
   |> or_fail_with(\"expected 10 to be at most 10\")
 }
 ```
").
be_at_most(Value_or_result, Maximum) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_at_most(Actual, Maximum)
    end.

-spec check_between(integer(), integer(), integer()) -> dream_test@types:match_result(integer()).
check_between(Actual, Min, Max) ->
    case (Actual > Min) andalso (Actual < Max) of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<<<(erlang:integer_to_binary(Min))/binary, " < value < "/utf8>>/binary, (erlang:integer_to_binary(Max))/binary>>, ~"be_between"},
            {match_failed, {assertion_failure, ~"be_between", ~"", {some, Payload}}}
    end.

-spec be_between(dream_test@types:match_result(integer()), integer(), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is between two values (exclusive).

 The value must be strictly greater than `min` and strictly less than `max`.

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `min`: lower bound (exclusive)
 - `max`: upper bound (exclusive)

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is between two bounds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_between.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_between, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn five_is_between_one_and_ten() -> Result(AssertionResult, String) {
   5
   |> should
   |> be_between(1, 10)
   |> or_fail_with(\"expected 5 to be between 1 and 10\")
 }
 ```
").
be_between(Value_or_result, Min, Max) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_between(Actual, Min, Max)
    end.

-spec check_in_range(integer(), integer(), integer()) -> dream_test@types:match_result(integer()).
check_in_range(Actual, Min, Max) ->
    case (Actual >= Min) andalso (Actual =< Max) of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, erlang:integer_to_binary(Actual), <<<<(erlang:integer_to_binary(Min))/binary, " <= value <= "/utf8>>/binary, (erlang:integer_to_binary(Max))/binary>>, ~"be_in_range"},
            {match_failed, {assertion_failure, ~"be_in_range", ~"", {some, Payload}}}
    end.

-spec be_in_range(dream_test@types:match_result(integer()), integer(), integer()) -> dream_test@types:match_result(integer()).
-doc(~" Assert that an integer is within a range (inclusive).

 The value must be >= `min` and <= `max`.

 ## Parameters

 - `value_or_result`: the `MatchResult(Int)` produced by `should` (or a previous matcher)
 - `min`: lower bound (inclusive)
 - `max`: upper bound (inclusive)

 ## Returns

 A `MatchResult(Int)` preserving the integer for further chaining.

 ## Example

 ### Assert that an integer is in a range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_in_range.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_in_range, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn ten_is_in_range_zero_to_one_hundred() -> Result(AssertionResult, String) {
   10
   |> should
   |> be_in_range(0, 100)
   |> or_fail_with(\"expected 10 to be in range 0..100\")
 }
 ```
").
be_in_range(Value_or_result, Min, Max) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_in_range(Actual, Min, Max)
    end.

-spec check_greater_than_float(float(), float()) -> dream_test@types:match_result(float()).
check_greater_than_float(Actual, Threshold) ->
    case Actual > Threshold of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, gleam_stdlib:float_to_string(Actual), <<"> "/utf8, (gleam_stdlib:float_to_string(Threshold))/binary>>, ~"be_greater_than_float"},
            {match_failed, {assertion_failure, ~"be_greater_than_float", ~"", {some, Payload}}}
    end.

-spec be_greater_than_float(dream_test@types:match_result(float()), float()) -> dream_test@types:match_result(float()).
-doc(~" Assert that a float is greater than a threshold.

 ## Parameters

 - `value_or_result`: the `MatchResult(Float)` produced by `should` (or a previous matcher)
 - `threshold`: the value the actual float must be greater than

 ## Returns

 A `MatchResult(Float)` preserving the float for further chaining.

 ## Example

 ### Assert that a float is greater than another <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_greater_than_float.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_greater_than_float, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn half_is_greater_than_zero() -> Result(AssertionResult, String) {
   0.5
   |> should
   |> be_greater_than_float(0.0)
   |> or_fail_with(\"expected 0.5 to be greater than 0.0\")
 }
 ```
").
be_greater_than_float(Value_or_result, Threshold) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_greater_than_float(Actual, Threshold)
    end.

-spec check_less_than_float(float(), float()) -> dream_test@types:match_result(float()).
check_less_than_float(Actual, Threshold) ->
    case Actual < Threshold of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {comparison_failure, gleam_stdlib:float_to_string(Actual), <<"< "/utf8, (gleam_stdlib:float_to_string(Threshold))/binary>>, ~"be_less_than_float"},
            {match_failed, {assertion_failure, ~"be_less_than_float", ~"", {some, Payload}}}
    end.

-spec be_less_than_float(dream_test@types:match_result(float()), float()) -> dream_test@types:match_result(float()).
-doc(~" Assert that a float is less than a threshold.

 ## Parameters

 - `value_or_result`: the `MatchResult(Float)` produced by `should` (or a previous matcher)
 - `threshold`: the value the actual float must be less than

 ## Returns

 A `MatchResult(Float)` preserving the float for further chaining.

 ## Example

 ### Assert that a float is less than another <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/comparison/be_less_than_float.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_less_than_float, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn half_is_less_than_one() -> Result(AssertionResult, String) {
   0.5
   |> should
   |> be_less_than_float(1.0)
   |> or_fail_with(\"expected 0.5 to be less than 1.0\")
 }
 ```
").
be_less_than_float(Value_or_result, Threshold) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_less_than_float(Actual, Threshold)
    end.

