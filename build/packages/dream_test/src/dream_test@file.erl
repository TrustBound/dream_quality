-module(dream_test@file).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([error_to_string/1, read/1, write/2, delete/1, delete_files_matching/2]).
-export_type([file_error/0]).
-moduledoc(~" File operations for dream_test.

 Dream Test uses this module internally for snapshot testing and Gherkin file
 parsing. It wraps Erlang file operations with a small, structured error type
 (`FileError`) so callers can decide how to handle failures.

 ## Example

 Use this in test code (for example inside a snippet `tests()` function).

 ### Write a file and read it back <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/read.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{error_to_string, read, write}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process.{unique_port}
 import dream_test/types.{type AssertionResult}
 import gleam/int
 import gleam/result

 fn temporary_path() -> String {
   \"build/tmp/file_example_\" <> int.to_string(unique_port()) <> \".txt\"
 }

 pub fn written_content_reads_back() -> Result(AssertionResult, String) {
   let path = temporary_path()

   // Setup: create the file (no assertions during setup)
   use _ <- result.try(write(path, \"hello\") |> result.map_error(error_to_string))

   read(path)
   |> should
   |> be_equal(Ok(\"hello\"))
   |> or_fail_with(\"expected to read back written content\")
 }
 ```").

-type file_error() :: {not_found, binary()} | {permission_denied, binary()} | {is_directory, binary()} | {no_space, binary()} | {file_system_error, binary(), binary()}.

-spec error_to_string(file_error()) -> binary().
-doc(~" Convert a `FileError` to a human-readable string.

 Formats the error with both the error type and the affected path,
 suitable for logging or displaying to users.

 ## Parameters

 - `error`: the `FileError` value to format

 ## Returns

 A human-readable message string. This function is pure (no I/O).

 ## Examples

 ### Format a NotFound error <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/error_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{NotFound, error_to_string}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn not_found_names_the_path() -> Result(AssertionResult, String) {
   error_to_string(NotFound(\"/x\"))
   |> should
   |> be_equal(\"File not found: /x\")
   |> or_fail_with(\"expected NotFound formatting\")
 }
 ```
").
error_to_string(Error) ->
    case Error of
        {not_found, Path} ->
            <<"File not found: "/utf8, Path/binary>>;

        {permission_denied, Path@1} ->
            <<"Permission denied: "/utf8, Path@1/binary>>;

        {is_directory, Path@2} ->
            <<"Is a directory: "/utf8, Path@2/binary>>;

        {no_space, Path@3} ->
            <<"No space left on device: "/utf8, Path@3/binary>>;

        {file_system_error, Path@4, Reason} ->
            <<<<<<"File error ("/utf8, Reason/binary>>/binary, "): "/utf8>>/binary, Path@4/binary>>
    end.

-spec read(binary()) -> {ok, binary()} | {error, file_error()}.
-doc(~" Read the entire contents of a file as a UTF-8 string.

 Returns the file contents on success, or a `FileError` describing
 what went wrong.

 ## Parameters

 - `path` - Path to the file (absolute or relative to cwd)

 ## Returns

 - `Ok(String)` - The file contents
 - `Error(NotFound)` - File doesn't exist
 - `Error(PermissionDenied)` - Can't read the file
 - `Error(IsDirectory)` - Path is a directory
 - `Error(FileSystemError)` - Other OS error

 ## Examples

 ### Write a file and read it back <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/read.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{error_to_string, read, write}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process.{unique_port}
 import dream_test/types.{type AssertionResult}
 import gleam/int
 import gleam/result

 fn temporary_path() -> String {
   \"build/tmp/file_example_\" <> int.to_string(unique_port()) <> \".txt\"
 }

 pub fn written_content_reads_back() -> Result(AssertionResult, String) {
   let path = temporary_path()

   // Setup: create the file (no assertions during setup)
   use _ <- result.try(write(path, \"hello\") |> result.map_error(error_to_string))

   read(path)
   |> should
   |> be_equal(Ok(\"hello\"))
   |> or_fail_with(\"expected to read back written content\")
 }
 ```
").
read(Path) ->
    dream_test_file_ffi:read_file(Path).

-spec write(binary(), binary()) -> {ok, nil} | {error, file_error()}.
-doc(~" Write a string to a file, creating parent directories if needed.

 If the file exists, it will be completely overwritten.
 If parent directories don't exist, they will be created automatically.

 ## Parameters

 - `path` - Destination path (absolute or relative to cwd)
 - `content` - String content to write

 ## Returns

 - `Ok(Nil)` - File written successfully
 - `Error(PermissionDenied)` - Can't write to the path
 - `Error(NoSpace)` - Disk is full
 - `Error(IsDirectory)` - Path is a directory
 - `Error(FileSystemError)` - Other OS error

 ## Examples

 ### Write a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/write.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{error_to_string, write}
 import dream_test/process.{unique_port}
 import gleam/int
 import gleam/result

 fn temporary_path() -> String {
   \"build/tmp/file_example_\" <> int.to_string(unique_port()) <> \".txt\"
 }

 pub fn write_a_greeting() -> Result(Nil, String) {
   let path = temporary_path()

   write(path, \"hello\") |> result.map_error(error_to_string)
 }
 ```
").
write(Path, Content) ->
    dream_test_file_ffi:write_file(Path, Content).

-spec delete(binary()) -> {ok, nil} | {error, file_error()}.
-doc(~" Delete a file.

 This operation is **idempotent**: deleting a file that doesn't exist
 returns `Ok(Nil)`, not an error. This makes cleanup code simpler.

 ## Parameters

 - `path` - Path to the file to delete

 ## Returns

 - `Ok(Nil)` - File was deleted (or didn't exist)
 - `Error(PermissionDenied)` - Can't delete the file
 - `Error(IsDirectory)` - Path is a directory (use rmdir)
 - `Error(FileSystemError)` - Other OS error

 ## Examples

 ### Delete a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/delete.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{NotFound, delete, error_to_string, read, write}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process.{unique_port}
 import dream_test/types.{type AssertionResult}
 import gleam/int
 import gleam/result

 fn temporary_path() -> String {
   \"build/tmp/file_example_\" <> int.to_string(unique_port()) <> \".txt\"
 }

 pub fn deleted_file_is_not_found() -> Result(AssertionResult, String) {
   let path = temporary_path()

   // Setup: create the file, then delete it (no assertions during setup)
   use _ <- result.try(write(path, \"hello\") |> result.map_error(error_to_string))
   use _ <- result.try(delete(path) |> result.map_error(error_to_string))

   read(path)
   |> should
   |> be_equal(Error(NotFound(path)))
   |> or_fail_with(\"expected deleted file to be NotFound\")
 }
 ```
").
delete(Path) ->
    dream_test_file_ffi:delete_file(Path).

-spec delete_files_matching(binary(), binary()) -> {ok, integer()} | {error, file_error()}.
-doc(~" Delete all files in a directory that have a specific extension.

 Searches the given directory (non-recursively) for files matching
 the extension pattern and deletes them. Returns the count of files
 actually deleted.

 ## Parameters

 - `directory` - Path to the directory to search
 - `extension` - File extension including the dot (e.g., \".snap\", \".tmp\")

 ## Returns

 - `Ok(Int)` - Number of files deleted
 - `Error(FileError)` - Directory access failed (the specific variant depends on the underlying file system error)

 ## Examples

 ### Delete the snapshot files of a directory <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/file/delete_files_matching.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/file.{delete_files_matching, error_to_string, write}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process.{unique_port}
 import dream_test/types.{type AssertionResult}
 import gleam/int
 import gleam/result

 pub fn deletes_two_snapshots() -> Result(AssertionResult, String) {
   let directory = \"build/tmp/file_example_\" <> int.to_string(unique_port())
   let first_snapshot = directory <> \"/a.snap\"
   let second_snapshot = directory <> \"/b.snap\"
   let kept_file = directory <> \"/keep.txt\"

   // Setup: create 2 matching files and 1 non-matching file
   use _ <- result.try(
     write(first_snapshot, \"a\") |> result.map_error(error_to_string),
   )
   use _ <- result.try(
     write(second_snapshot, \"b\") |> result.map_error(error_to_string),
   )
   use _ <- result.try(
     write(kept_file, \"keep\") |> result.map_error(error_to_string),
   )

   delete_files_matching(directory, \".snap\")
   |> should
   |> be_equal(Ok(2))
   |> or_fail_with(\"expected two deleted snapshots\")
 }
 ```

 ## Notes

 - Only searches the immediate directory (not subdirectories)
 - The directory name is plain text, not a pattern
 - A missing directory gives `Ok(0)`
 - Files that can't be deleted are silently skipped
 - The count reflects only successfully deleted files
").
delete_files_matching(Directory, Extension) ->
    dream_test_file_ffi:delete_files_matching(Directory, Extension).

