-module(dream_test@matchers@string).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([start_with/2, end_with/2, contain_string/2, match_regex/2]).
-moduledoc(~" String matchers for dream_test.

 These matchers work with `String` values and are re-exported through
 `dream_test/matchers`.

 Use them to assert string structure (prefix/suffix/substring) while
 preserving the original string for further chaining.

 ## Example

 ### Assert that a string starts with a prefix <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/string/start_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{or_fail_with, should, start_with}
 import dream_test/types.{type AssertionResult}

 pub fn greeting_starts_with_hello() -> Result(AssertionResult, String) {
   \"hello world\"
   |> should
   |> start_with(\"hello\")
   |> or_fail_with(\"expected string to start with \\\"hello\\\"\")
 }
 ```").

-spec check_starts_with(binary(), binary()) -> dream_test@types:match_result(binary()).
check_starts_with(Actual, Prefix) ->
    case gleam_stdlib:string_starts_with(Actual, Prefix) of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {string_match_failure, Actual, Prefix, ~"start_with"},
            {match_failed, {assertion_failure, ~"start_with", ~"", {some, Payload}}}
    end.

-spec start_with(dream_test@types:match_result(binary()), binary()) -> dream_test@types:match_result(binary()).
-doc(~" Assert that a string starts with a prefix.

 ## Parameters

 - `value_or_result`: the `MatchResult(String)` produced by `should` (or a previous matcher)
 - `prefix`: required starting substring

 ## Returns

 A `MatchResult(String)` preserving the string for further chaining.

 ## Example

 ### Assert that a string starts with a prefix <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/string/start_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{or_fail_with, should, start_with}
 import dream_test/types.{type AssertionResult}

 pub fn greeting_starts_with_hello() -> Result(AssertionResult, String) {
   \"hello world\"
   |> should
   |> start_with(\"hello\")
   |> or_fail_with(\"expected string to start with \\\"hello\\\"\")
 }
 ```
").
start_with(Value_or_result, Prefix) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_starts_with(Actual, Prefix)
    end.

-spec check_ends_with(binary(), binary()) -> dream_test@types:match_result(binary()).
check_ends_with(Actual, Suffix) ->
    case gleam_stdlib:string_ends_with(Actual, Suffix) of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {string_match_failure, Actual, Suffix, ~"end_with"},
            {match_failed, {assertion_failure, ~"end_with", ~"", {some, Payload}}}
    end.

-spec end_with(dream_test@types:match_result(binary()), binary()) -> dream_test@types:match_result(binary()).
-doc(~" Assert that a string ends with a suffix.

 ## Parameters

 - `value_or_result`: the `MatchResult(String)` produced by `should` (or a previous matcher)
 - `suffix`: required ending substring

 ## Returns

 A `MatchResult(String)` preserving the string for further chaining.

 ## Example

 ### Assert that a string ends with a suffix <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/string/end_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{end_with, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn file_name_ends_with_gleam() -> Result(AssertionResult, String) {
   \"hello.gleam\"
   |> should
   |> end_with(\".gleam\")
   |> or_fail_with(\"expected .gleam suffix\")
 }
 ```
").
end_with(Value_or_result, Suffix) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_ends_with(Actual, Suffix)
    end.

-spec check_contains_string(binary(), binary()) -> dream_test@types:match_result(binary()).
check_contains_string(Actual, Substring) ->
    case gleam_stdlib:contains_string(Actual, Substring) of
        true ->
            {match_ok, Actual};

        false ->
            Payload = {string_match_failure, Actual, Substring, ~"contain_string"},
            {match_failed, {assertion_failure, ~"contain_string", ~"", {some, Payload}}}
    end.

-spec contain_string(dream_test@types:match_result(binary()), binary()) -> dream_test@types:match_result(binary()).
-doc(~" Assert that a string contains a substring.

 ## Parameters

 - `value_or_result`: the `MatchResult(String)` produced by `should` (or a previous matcher)
 - `substring`: required substring that must be present

 ## Returns

 A `MatchResult(String)` preserving the string for further chaining.

 ## Example

 ### Assert that a string contains a substring <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/string/contain_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{contain_string, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn greeting_contains_world() -> Result(AssertionResult, String) {
   \"hello world\"
   |> should
   |> contain_string(\"world\")
   |> or_fail_with(\"expected substring match\")
 }
 ```
").
contain_string(Value_or_result, Substring) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_contains_string(Actual, Substring)
    end.

-spec invalid_regex_pattern_failure(binary(), gleam@regexp:compile_error()) -> dream_test@types:match_result(binary()).
invalid_regex_pattern_failure(Pattern, Compile_error) ->
    {match_failed, {assertion_failure, ~"match_regex", <<<<<<"invalid regex pattern: "/utf8, (gleam@string:inspect(Pattern))/binary>>/binary, " "/utf8>>/binary, (gleam@string:inspect(Compile_error))/binary>>, none}}.

-spec regex_no_match_failure(binary(), binary()) -> dream_test@types:match_result(binary()).
regex_no_match_failure(Actual, Pattern) ->
    Payload = {string_match_failure, Actual, Pattern, ~"match_regex"},
    {match_failed, {assertion_failure, ~"match_regex", ~"", {some, Payload}}}.

-spec check_matches_compiled_regex(binary(), binary(), gleam@regexp:regexp()) -> dream_test@types:match_result(binary()).
check_matches_compiled_regex(Actual, Pattern, Compiled_regexp) ->
    case gleam@regexp:check(Compiled_regexp, Actual) of
        true ->
            {match_ok, Actual};

        false ->
            regex_no_match_failure(Actual, Pattern)
    end.

-spec check_matches_regex(binary(), binary()) -> dream_test@types:match_result(binary()).
check_matches_regex(Actual, Pattern) ->
    case gleam@regexp:from_string(Pattern) of
        {ok, Compiled_regexp} ->
            check_matches_compiled_regex(Actual, Pattern, Compiled_regexp);

        {error, Compile_error} ->
            invalid_regex_pattern_failure(Pattern, Compile_error)
    end.

-spec match_regex(dream_test@types:match_result(binary()), binary()) -> dream_test@types:match_result(binary()).
-doc(~" Assert that a string matches a regular expression.

 The regex pattern is compiled using `gleam/regexp.from_string`.

 The assertion passes if the pattern matches **anywhere** within the string
 (it is not implicitly anchored). Use `^...$` if you want to require a full
 string match.

 If the pattern is invalid, the matcher fails (with an error message, and no
 structured payload).

 ## Parameters

 - `value_or_result`: the `MatchResult(String)` produced by `should` (or a previous matcher)
 - `pattern`: the regular expression pattern string

 ## Returns

 A `MatchResult(String)` preserving the string for further chaining.

 ## Example

 ### Assert that a string matches a regular expression <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/string/match_regex.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{match_regex, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn identifier_matches_pattern() -> Result(AssertionResult, String) {
   \"user-123\"
   |> should
   |> match_regex(\"^user-\\\\d+$\")
   |> or_fail_with(\"expected an id like user-123\")
 }
 ```").
match_regex(Value_or_result, Pattern) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_matches_regex(Actual, Pattern)
    end.

