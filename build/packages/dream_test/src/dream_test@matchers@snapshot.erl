-module(dream_test@matchers@snapshot).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([match_snapshot/2, match_snapshot_inspect/2, clear_snapshot/1, clear_snapshots_in_directory/1]).
-moduledoc(~" Snapshot matchers for dream_test.

 Snapshot testing compares output against a stored “golden” file.

 - On first run (missing snapshot), the snapshot is created and the test passes.
 - On later runs, the output is compared against the file; differences fail.

 Snapshot tests are useful when the output is large or awkward to specify by
 hand (rendered HTML, JSON, error messages, logs, etc.).

 ## Example

 ### Compare a string with a snapshot file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/snapshot/match_snapshot.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{match_snapshot, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn hello_matches_snapshot() -> Result(AssertionResult, String) {
   let path = \"./build/doc_examples/match_snapshot_example.snap\"
   \"hello\"
   |> should
   |> match_snapshot(path)
   |> or_fail_with(\"expected snapshot match\")
 }
 ```").

-spec make_read_error_failure(binary(), dream_test@file:file_error()) -> dream_test@types:match_result(binary()).
make_read_error_failure(Snapshot_path, Error) ->
    Payload = {snapshot_failure, ~"", ~"", Snapshot_path, true},
    {match_failed, {assertion_failure, ~"match_snapshot", <<"Failed to read snapshot: "/utf8, (dream_test@file:error_to_string(Error))/binary>>, {some, Payload}}}.

-spec make_write_failure(binary(), dream_test@file:file_error()) -> dream_test@types:match_result(binary()).
make_write_failure(Snapshot_path, Error) ->
    Payload = {snapshot_failure, ~"", ~"", Snapshot_path, true},
    {match_failed, {assertion_failure, ~"match_snapshot", <<"Failed to write snapshot: "/utf8, (dream_test@file:error_to_string(Error))/binary>>, {some, Payload}}}.

-spec create_snapshot(binary(), binary()) -> dream_test@types:match_result(binary()).
create_snapshot(Actual, Snapshot_path) ->
    case dream_test_file_ffi:write_file(Snapshot_path, Actual) of
        {ok, nil} ->
            {match_ok, Actual};

        {error, Error} ->
            make_write_failure(Snapshot_path, Error)
    end.

-spec drop_trailing_newlines(list(binary())) -> list(binary()).
drop_trailing_newlines(Graphemes_reversed) ->
    case Graphemes_reversed of
        [~"\r\n" | Rest] ->
            drop_trailing_newlines(Rest);

        [~"\n" | Rest@1] ->
            drop_trailing_newlines(Rest@1);

        [~"\r" | Rest@2] ->
            drop_trailing_newlines(Rest@2);

        Other ->
            Other
    end.

-spec normalize_snapshot_expected(binary()) -> binary().
normalize_snapshot_expected(Expected) ->
    _pipe = Expected,
    _pipe@1 = gleam@string:to_graphemes(_pipe),
    _pipe@2 = lists:reverse(_pipe@1),
    _pipe@3 = drop_trailing_newlines(_pipe@2),
    _pipe@4 = lists:reverse(_pipe@3),
    gleam@string:join(_pipe@4, ~"").

-spec make_mismatch_failure(binary(), binary(), binary()) -> dream_test@types:match_result(binary()).
make_mismatch_failure(Actual, Expected, Snapshot_path) ->
    Payload = {snapshot_failure, Actual, Expected, Snapshot_path, false},
    {match_failed, {assertion_failure, ~"match_snapshot", ~"", {some, Payload}}}.

-spec compare_snapshot(binary(), binary(), binary()) -> dream_test@types:match_result(binary()).
compare_snapshot(Actual, Expected, Snapshot_path) ->
    Normalized_actual = normalize_snapshot_expected(Actual),
    case Normalized_actual =:= Expected of
        true ->
            {match_ok, Actual};

        false ->
            make_mismatch_failure(Normalized_actual, Expected, Snapshot_path)
    end.

-spec check_snapshot(binary(), binary()) -> dream_test@types:match_result(binary()).
check_snapshot(Actual, Snapshot_path) ->
    case dream_test_file_ffi:read_file(Snapshot_path) of
        {ok, Expected} ->
            compare_snapshot(Actual, normalize_snapshot_expected(Expected), Snapshot_path);

        {error, {not_found, _}} ->
            create_snapshot(Actual, Snapshot_path);

        {error, Error} ->
            make_read_error_failure(Snapshot_path, Error)
    end.

-spec match_snapshot(dream_test@types:match_result(binary()), binary()) -> dream_test@types:match_result(binary()).
-doc(~" Assert that a string value matches the content of a snapshot file.

 This is the primary snapshot matcher. Use it when you have string output
 (JSON, HTML, plain text, etc.) that you want to compare against a snapshot.

 ## Behavior

 - **Snapshot doesn't exist**: Creates it and the test **passes**
 - **Snapshot exists and matches**: Test **passes**
 - **Snapshot exists but differs**: Test **fails**. The failure holds
   the two texts it compared, with no newlines at their ends, and the
   reporters show a line diff of them when either has more than one line

 ## Parameters

 - `value_or_result` - The `MatchResult(String)` from the assertion chain
 - `snapshot_path` - Path to the snapshot file (will be created if missing)

 ## Example

 ### Compare a string with a snapshot file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/snapshot/match_snapshot.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{match_snapshot, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn hello_matches_snapshot() -> Result(AssertionResult, String) {
   let path = \"./build/doc_examples/match_snapshot_example.snap\"
   \"hello\"
   |> should
   |> match_snapshot(path)
   |> or_fail_with(\"expected snapshot match\")
 }
 ```

 ## Returns

 A `MatchResult(String)`:
 - On success, preserves the original string for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
match_snapshot(Value_or_result, Snapshot_path) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Actual} ->
            check_snapshot(Actual, Snapshot_path)
    end.

-spec make_read_error_failure_inspect(binary(), dream_test@file:file_error()) -> dream_test@types:match_result(any()).
make_read_error_failure_inspect(Snapshot_path, Error) ->
    Payload = {snapshot_failure, ~"", ~"", Snapshot_path, true},
    {match_failed, {assertion_failure, ~"match_snapshot_inspect", <<"Failed to read snapshot: "/utf8, (dream_test@file:error_to_string(Error))/binary>>, {some, Payload}}}.

-spec make_write_failure_inspect(binary(), dream_test@file:file_error()) -> dream_test@types:match_result(any()).
make_write_failure_inspect(Snapshot_path, Error) ->
    Payload = {snapshot_failure, ~"", ~"", Snapshot_path, true},
    {match_failed, {assertion_failure, ~"match_snapshot_inspect", <<"Failed to write snapshot: "/utf8, (dream_test@file:error_to_string(Error))/binary>>, {some, Payload}}}.

-spec create_snapshot_inspect(OZW, binary(), binary()) -> dream_test@types:match_result(OZW).
create_snapshot_inspect(Value, Serialized, Snapshot_path) ->
    case dream_test_file_ffi:write_file(Snapshot_path, Serialized) of
        {ok, nil} ->
            {match_ok, Value};

        {error, Error} ->
            make_write_failure_inspect(Snapshot_path, Error)
    end.

-spec make_mismatch_failure_inspect(binary(), binary(), binary()) -> dream_test@types:match_result(any()).
make_mismatch_failure_inspect(Actual, Expected, Snapshot_path) ->
    Payload = {snapshot_failure, Actual, Expected, Snapshot_path, false},
    {match_failed, {assertion_failure, ~"match_snapshot_inspect", ~"", {some, Payload}}}.

-spec compare_snapshot_inspect(OZQ, binary(), binary(), binary()) -> dream_test@types:match_result(OZQ).
compare_snapshot_inspect(Value, Serialized, Expected, Snapshot_path) ->
    case Serialized =:= Expected of
        true ->
            {match_ok, Value};

        false ->
            make_mismatch_failure_inspect(Serialized, Expected, Snapshot_path)
    end.

-spec check_snapshot_inspect(OZO, binary()) -> dream_test@types:match_result(OZO).
check_snapshot_inspect(Value, Snapshot_path) ->
    Serialized = gleam@string:inspect(Value),
    case dream_test_file_ffi:read_file(Snapshot_path) of
        {ok, Expected} ->
            compare_snapshot_inspect(Value, Serialized, normalize_snapshot_expected(Expected), Snapshot_path);

        {error, {not_found, _}} ->
            create_snapshot_inspect(Value, Serialized, Snapshot_path);

        {error, Error} ->
            make_read_error_failure_inspect(Snapshot_path, Error)
    end.

-spec match_snapshot_inspect(dream_test@types:match_result(OYZ), binary()) -> dream_test@types:match_result(OYZ).
-doc(~" Assert that any value matches a snapshot when serialized.

 Use this when testing complex data structures that aren't strings.
 The value is converted to a string using `string.inspect`, which
 produces Gleam's debug representation.

 ## When to Use This

 - Testing return values of functions (records, tuples, lists)
 - Comparing parsed AST structures
 - Verifying complex state after operations

 ## Parameters

 - `value_or_result` - The `MatchResult(value)` from the assertion chain
 - `snapshot_path` - Path to the snapshot file

 ## Example

 ### Compare any value with a snapshot file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/snapshot/match_snapshot_inspect.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{match_snapshot_inspect, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/option.{Some}

 pub fn some_one_matches_snapshot() -> Result(AssertionResult, String) {
   let path = \"./build/doc_examples/match_snapshot_inspect_example.snap\"
   Some(1)
   |> should
   |> match_snapshot_inspect(path)
   |> or_fail_with(\"expected inspect snapshot match\")
 }
 ```

 ## Returns

 A `MatchResult(value)`:
 - On success, preserves the original value for further chaining.
 - On failure, the chain becomes failed and later matchers are skipped.
").
match_snapshot_inspect(Value_or_result, Snapshot_path) ->
    case Value_or_result of
        {match_failed, Failure} ->
            {match_failed, Failure};

        {match_ok, Value} ->
            check_snapshot_inspect(Value, Snapshot_path)
    end.

-spec clear_snapshot(binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Delete a snapshot file to force regeneration.

 Use this to programmatically clear a snapshot. The next test run will
 create a fresh snapshot with the current output.

 ## Parameters

 - `snapshot_path` - Path to the snapshot file to delete

 ## Returns

 - `Ok(Nil)` - Snapshot was deleted (or didn't exist)
 - `Error(String)` - Human-readable error message

 ## Example

 ### Delete one snapshot file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/snapshot/clear_snapshot.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file
 import dream_test/matchers.{be_equal, clear_snapshot, or_fail_with, should}
 import dream_test/types.{type AssertionResult}
 import gleam/result

 pub fn clear_snapshot_deletes_file() -> Result(AssertionResult, String) {
   let path = \"./build/doc_examples/clear_snapshot_example.snap\"

   // Setup: create a snapshot file (no assertions during setup)
   use _ <- result.try(
     file.write(path, \"hello\") |> result.map_error(file.error_to_string),
   )

   clear_snapshot(path)
   |> should
   |> be_equal(Ok(Nil))
   |> or_fail_with(\"expected clear_snapshot to succeed\")
 }
 ```
").
clear_snapshot(Snapshot_path) ->
    case dream_test_file_ffi:delete_file(Snapshot_path) of
        {ok, nil} ->
            {ok, nil};

        {error, Error} ->
            {error, dream_test@file:error_to_string(Error)}
    end.

-spec clear_snapshots_in_directory(binary()) -> {ok, integer()} | {error, binary()}.
-doc(~" Delete all `.snap` files in a directory.

 Clears all snapshot files in the given directory (non-recursively).
 Useful for resetting all snapshots before a major refactor.

 ## Parameters

 - `directory` - Path to the directory containing snapshots

 ## Returns

 - `Ok(Int)` - Number of snapshot files deleted
 - `Error(String)` - Human-readable error message

 ## Example

 ### Delete all snapshot files in a directory <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/matchers/snapshot/clear_snapshots_in_directory.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file
 import dream_test/matchers.{
   be_equal, clear_snapshots_in_directory, or_fail_with, should,
 }
 import dream_test/types.{type AssertionResult}
 import gleam/result

 pub fn clear_two_snapshots() -> Result(AssertionResult, String) {
   let directory = \"./build/doc_examples/clear_snapshots_in_directory_example\"
   let first_snapshot = directory <> \"/a.snap\"
   let second_snapshot = directory <> \"/b.snap\"

   // Setup: create two snapshot files (no assertions during setup)
   use _ <- result.try(
     file.write(first_snapshot, \"a\") |> result.map_error(file.error_to_string),
   )
   use _ <- result.try(
     file.write(second_snapshot, \"b\") |> result.map_error(file.error_to_string),
   )

   clear_snapshots_in_directory(directory)
   |> should
   |> be_equal(Ok(2))
   |> or_fail_with(\"expected two deleted snapshots\")
 }
 ```
").
clear_snapshots_in_directory(Directory) ->
    case dream_test_file_ffi:delete_files_matching(Directory, ~".snap") of
        {ok, Count} ->
            {ok, Count};

        {error, Error} ->
            {error, dream_test@file:error_to_string(Error)}
    end.

