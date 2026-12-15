-module(dream_test@matchers@collection).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([contain/2, not_contain/2, have_length/2, be_empty/1]).
-moduledoc(~" Collection matchers for dream_test.

 These matchers work with `List(a)` values and are re-exported through
 `dream_test/matchers`.

 Use them to assert collection properties like length, emptiness, and
 membership.

 ## Example

 ### Assert the length of a list <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/collection/have_length.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{have_length, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_has_three_items() -> Result(AssertionResult, String) {
   [1, 2, 3]
   |> should
   |> have_length(3)
   |> or_fail_with(\"expected list length 3\")
 }
 ```").

-spec check_contains(list(ONS), ONS) -> dream_test@types:match_result(list(ONS)).
check_contains(Actual_list, Expected_item) ->
    case gleam@list:contains(Actual_list, Expected_item) of
        true ->
            {match_ok, Actual_list};

        false ->
            Payload = {collection_failure, gleam@string:inspect(Actual_list), gleam@string:inspect(Expected_item), ~"contain"},
            {match_failed, {assertion_failure, ~"contain", ~"", {some, Payload}}}
    end.

-spec contain(dream_test@types:match_result(list(ONN)), ONN) -> dream_test@types:match_result(list(ONN)).
-doc(~" Assert that a list contains a specific item.

 Use this when you want to assert membership while preserving the original
 list for further checks.

 ## Example

 ### Assert that a list contains an item <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/collection/contain.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{contain, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_contains_two() -> Result(AssertionResult, String) {
   [1, 2, 3]
   |> should
   |> contain(2)
   |> or_fail_with(\"expected list to contain 2\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(List(a))` produced by `should` (or a previous matcher)
 - `expected_item`: the item that must be present in the list

 ## Returns

 A `MatchResult(List(a))`:
 - On success, preserves the list for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
contain(Value_or_result, Expected_item) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual_list} ->
            check_contains(Actual_list, Expected_item)
    end.

-spec check_not_contains(list(OOB), OOB) -> dream_test@types:match_result(list(OOB)).
check_not_contains(Actual_list, Unexpected_item) ->
    case gleam@list:contains(Actual_list, Unexpected_item) of
        false ->
            {match_ok, Actual_list};

        true ->
            Payload = {collection_failure, gleam@string:inspect(Actual_list), <<"not "/utf8, (gleam@string:inspect(Unexpected_item))/binary>>, ~"not_contain"},
            {match_failed, {assertion_failure, ~"not_contain", ~"", {some, Payload}}}
    end.

-spec not_contain(dream_test@types:match_result(list(ONW)), ONW) -> dream_test@types:match_result(list(ONW)).
-doc(~" Assert that a list does not contain a specific item.

 Use this when you want to assert absence while preserving the original list
 for further checks.

 ## Example

 ### Assert that a list does not contain an item <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/collection/not_contain.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{not_contain, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_does_not_contain_d() -> Result(AssertionResult, String) {
   [\"a\", \"b\", \"c\"]
   |> should
   |> not_contain(\"d\")
   |> or_fail_with(\"expected list to not contain \\\"d\\\"\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(List(a))` produced by `should` (or a previous matcher)
 - `unexpected_item`: the item that must *not* be present in the list

 ## Returns

 A `MatchResult(List(a))`:
 - On success, preserves the list for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
not_contain(Value_or_result, Unexpected_item) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual_list} ->
            check_not_contains(Actual_list, Unexpected_item)
    end.

-spec check_length(list(OOK), integer()) -> dream_test@types:match_result(list(OOK)).
check_length(Actual_list, Expected_length) ->
    Actual_length = erlang:length(Actual_list),
    case Actual_length =:= Expected_length of
        true ->
            {match_ok, Actual_list};

        false ->
            Payload = {collection_failure, <<"list with length "/utf8, (erlang:integer_to_binary(Actual_length))/binary>>, <<"list with length "/utf8, (erlang:integer_to_binary(Expected_length))/binary>>, ~"have_length"},
            {match_failed, {assertion_failure, ~"have_length", ~"", {some, Payload}}}
    end.

-spec have_length(dream_test@types:match_result(list(OOF)), integer()) -> dream_test@types:match_result(list(OOF)).
-doc(~" Assert that a list has a specific length.

 Use this when you need to assert exact list length while preserving the list
 for further checks.

 ## Example

 ### Assert the length of a list <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/collection/have_length.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{have_length, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_has_three_items() -> Result(AssertionResult, String) {
   [1, 2, 3]
   |> should
   |> have_length(3)
   |> or_fail_with(\"expected list length 3\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(List(a))` produced by `should` (or a previous matcher)
 - `expected_length`: the exact length the list must have

 ## Returns

 A `MatchResult(List(a))`:
 - On success, preserves the list for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
have_length(Value_or_result, Expected_length) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual_list} ->
            check_length(Actual_list, Expected_length)
    end.

-spec check_is_empty(list(OOT)) -> dream_test@types:match_result(list(OOT)).
check_is_empty(Actual_list) ->
    case Actual_list of
        [] ->
            {match_ok, Actual_list};

        _ ->
            Payload = {collection_failure, gleam@string:inspect(Actual_list), ~"[]", ~"be_empty"},
            {match_failed, {assertion_failure, ~"be_empty", ~"", {some, Payload}}}
    end.

-spec be_empty(dream_test@types:match_result(list(OOO))) -> dream_test@types:match_result(list(OOO)).
-doc(~" Assert that a list is empty.

 Use this when you want to assert there are no values while preserving the
 list for further checks.

 ## Example

 ### Assert that a list is empty <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/collection/be_empty.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_empty, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn list_is_empty() -> Result(AssertionResult, String) {
   []
   |> should
   |> be_empty()
   |> or_fail_with(\"expected empty list\")
 }
 ```

 ## Parameters

 - `value_or_result`: the `MatchResult(List(a))` produced by `should` (or a previous matcher)

 ## Returns

 A `MatchResult(List(a))`:
 - On success, preserves the list for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
be_empty(Value_or_result) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual_list} ->
            check_is_empty(Actual_list)
    end.

