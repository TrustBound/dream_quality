//// What went wrong when the tool read a file, ran a program, or parsed a
//// text that it read. Each failure keeps its cause, so the caller decides
//// what to do, and the command line says it in words. A value that is not
//// there is not a failure: the functions here give it as `None`, and the
//// caller states what that means.

import dream_quality/internal/syntax/toml_strings.{format_parse_error}
import glance.{type Module, UnexpectedEndOfInput, UnexpectedToken, module}
import gleam/dict.{type Dict}
import gleam/int.{to_string}
import gleam/option.{type Option, None, Some, to_result}
import gleam/result.{map_error, try}
import gleam/string.{join, trim}
import glexer/token
import simplifile.{type FileError, describe_error, is_directory, is_file, read}
import tom.{
  type GetError, type ParseError, type Toml, NotFound, WrongType, get_array,
  get_string, get_table, parse,
}

/// Why the tool could not read a file, run a program, or parse a text.
pub type Failure {
  /// A file or a folder could not be read.
  ReadFailed(
    /// The path of the file or the folder.
    path: String,
    /// Why it could not be read.
    cause: FileError,
  )
  /// A file or folder could not be copied.
  CopyFailed(
    /// The path that the copy could not read or write.
    path: String,
    /// Why.
    cause: FileError,
  )
  /// A file or a folder could not be written, copied, renamed or deleted.
  WriteFailed(
    /// The path of the file or the folder.
    path: String,
    /// Why it could not be written.
    cause: FileError,
  )
  /// A program ended with an exit code that is not 0. The code 127 means
  /// that the program is not on the `PATH`.
  RunFailed(
    /// The program, such as `git`.
    program: String,
    /// Its arguments.
    arguments: List(String),
    /// The folder where it ran.
    folder: String,
    /// Its exit code.
    exit_code: Int,
    /// What it printed, with its errors.
    output: String,
  )
  /// A TOML file does not parse.
  TomlUnparseable(
    /// The path of the file.
    path: String,
    /// The error of the parser.
    cause: ParseError,
  )
  /// A TOML file has no value at a key that the tool needs.
  TomlValueMissing(
    /// The path of the file.
    path: String,
    /// The key of the value.
    key: List(String),
  )
  /// A value of a TOML file has another type than the one the tool reads.
  TomlValueWrong(
    /// The path of the file.
    path: String,
    /// The key of the value.
    key: List(String),
    /// The type that the tool reads.
    expected: String,
    /// The type that the file has.
    got: String,
  )
  /// A Gleam module does not parse.
  GleamUnparseable(
    /// The path of the module.
    path: String,
    /// The error of the parser.
    cause: glance.Error,
  )
}

/// The text of the file at `path`.
pub fn load_text(path: String) -> Result(String, Failure) {
  read(path) |> map_error(ReadFailed(path, _))
}

/// Whether `path` is a file. A link to a file counts as the file.
pub fn load_file_presence(path: String) -> Result(Bool, Failure) {
  is_file(path) |> map_error(ReadFailed(path, _))
}

/// Whether `path` is a folder. A link to a folder counts as the folder.
pub fn load_folder_presence(path: String) -> Result(Bool, Failure) {
  is_directory(path) |> map_error(ReadFailed(path, _))
}

/// The TOML document in `text`, which was read from `path`.
pub fn parse_toml(
  text: String,
  path path: String,
) -> Result(Dict(String, Toml), Failure) {
  parse(text) |> map_error(TomlUnparseable(path, _))
}

/// The text at `key` in a TOML document read from `path`, or `None` when
/// the document has no value there.
pub fn get_toml_text(
  document: Dict(String, Toml),
  key key: List(String),
  path path: String,
) -> Result(Option(String), Failure) {
  case get_string(document, key) {
    Ok(text) -> Ok(Some(text))
    Error(reason) -> handle_get_error(reason, path)
  }
}

/// The list at `key` in a TOML document read from `path`, or `None` when
/// the document has no value there.
pub fn get_toml_array(
  document: Dict(String, Toml),
  key key: List(String),
  path path: String,
) -> Result(Option(List(Toml)), Failure) {
  case get_array(document, key) {
    Ok(items) -> Ok(Some(items))
    Error(reason) -> handle_get_error(reason, path)
  }
}

/// The table at `key` in a TOML document read from `path`, or `None` when
/// the document has no value there.
pub fn get_toml_table(
  document: Dict(String, Toml),
  key key: List(String),
  path path: String,
) -> Result(Option(Dict(String, Toml)), Failure) {
  case get_table(document, key) {
    Ok(table) -> Ok(Some(table))
    Error(reason) -> handle_get_error(reason, path)
  }
}

/// The text at `key` in a TOML document read from `path`, which must have
/// a value there.
pub fn require_toml_text(
  document: Dict(String, Toml),
  key key: List(String),
  path path: String,
) -> Result(String, Failure) {
  use found <- try(get_toml_text(document, key:, path:))
  to_result(found, TomlValueMissing(path:, key:))
}

/// The Gleam module in `text`, which was read from `path`.
pub fn parse_gleam(text: String, path path: String) -> Result(Module, Failure) {
  module(text) |> map_error(GleamUnparseable(path, _))
}

/// Runs `program` with `arguments` in `folder`, and gives what it printed
/// when its exit code is 0.
pub fn run_command(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, Failure) {
  case run_program(program, arguments:, folder:) {
    #(0, output) -> Ok(output)
    #(exit_code, output) ->
      Error(RunFailed(program:, arguments:, folder:, exit_code:, output:))
  }
}

/// The failure in words, with the path or the program that it names.
pub fn format_failure(failure: Failure) -> String {
  case failure {
    ReadFailed(path:, cause:) ->
      "could not read " <> path <> ": " <> describe_error(cause)
    CopyFailed(path:, cause:) ->
      "could not copy " <> path <> ": " <> describe_error(cause)
    WriteFailed(path:, cause:) ->
      "could not write " <> path <> ": " <> describe_error(cause)
    RunFailed(program:, arguments:, folder:, exit_code:, output:) ->
      join([program, ..arguments], " ")
      <> " in "
      <> folder
      <> " ended with the exit code "
      <> to_string(exit_code)
      <> format_output(trim(output))
    TomlUnparseable(path:, cause:) ->
      "could not parse " <> path <> ": " <> format_parse_error(cause)
    TomlValueMissing(path:, key:) ->
      path <> " has no value at " <> join(key, ".")
    TomlValueWrong(path:, key:, expected:, got:) ->
      "the value of "
      <> join(key, ".")
      <> " in "
      <> path
      <> " is "
      <> got
      <> " where "
      <> expected
      <> " must be"
    GleamUnparseable(path:, cause:) ->
      "could not parse " <> path <> ": " <> format_gleam_error(cause)
  }
}

fn format_output(output: String) -> String {
  case output {
    "" -> ", and printed nothing"
    _ -> ": " <> output
  }
}

fn format_gleam_error(error: glance.Error) -> String {
  case error {
    UnexpectedToken(token:, position:) ->
      "unexpected token \""
      <> token.to_source(token)
      <> "\" at byte "
      <> to_string(position.byte_offset)
    UnexpectedEndOfInput -> "unexpected end of file"
  }
}

fn handle_get_error(
  reason: GetError,
  path: String,
) -> Result(Option(value), Failure) {
  case reason {
    NotFound(..) -> Ok(None)
    WrongType(key:, expected:, got:) ->
      Error(TomlValueWrong(path:, key:, expected:, got:))
  }
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
