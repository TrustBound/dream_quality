//// The types of the public API in a run of the command: the run asks the
//// compiler only when a rule with the check `OnTypes` is on, says when it
//// cannot get them, and says when such a rule looks at nothing.

import dream_quality.{type Rule, get_name, get_severity, is_types_check}
import dream_quality/internal/files/folder_copy.{
  type FolderCopyError, copy_folder,
}
import dream_quality/internal/files/rule_files.{is_skipped}
import dream_quality/internal/syntax/toml_strings.{format_parse_error}
import dream_quality/internal/system/failure.{type Failure, CopyFailed}
import dream_quality/internal/types/export.{load_public_types}
import dream_quality/result.{type Diagnostic, Diagnostic}
import dream_quality/severity.{Off}
import dream_quality/types.{
  type PublicTypes, type TypesError, ConfigUnparseable, DependenciesNotTable,
  ExportFailed, ExportUnreadable, GleamMissing, ManifestLeft,
  PackageFileUnreadable, SampleUnwritten, TargetNotText, UnknownForm, has_module,
}
import gleam/dynamic/decode
import gleam/json.{
  UnableToDecode, UnexpectedByte, UnexpectedEndOfInput, UnexpectedSequence,
}
import gleam/list.{any, drop_while, filter, map}
import gleam/option.{None}
import gleam/result.{map_error} as _
import gleam/string.{
  drop_end, drop_start, inspect, join, split, split_once, starts_with, trim,
}
import simplifile.{describe_error}

/// The types of a run.
pub type RunTypes {
  /// No rule that reads types is on, so the run did not ask the compiler.
  NoTypedRule
  /// The types of the public API.
  TypesReady(types: PublicTypes)
  /// The compiler gave no types.
  TypesMissing(error: TypesError)
}

/// Asks the compiler for the types of the package at `root`, when a rule
/// that reads types is on.
pub fn load_run_types(root: String, rules: List(Rule)) -> RunTypes {
  case has_typed_rule(rules) {
    True -> load_ready_types(root)
    False -> NoTypedRule
  }
}

/// A rule that reads types and is on.
pub fn has_typed_rule(rules: List(Rule)) -> Bool {
  any(rules, is_typed_rule_on)
}

/// Gives the copy of a package at an older commit the downloaded packages
/// of the package, so that the compiler needs no network there. The copy
/// has no `build` folder, and the compiler downloads only a package whose
/// version is not there.
pub fn copy_dependencies(
  rules: List(Rule),
  from root: String,
  to copy: String,
) -> Result(Nil, Failure) {
  let packages = root <> "/build/packages"
  case has_typed_rule(rules) {
    True -> copy_packages(packages, to: copy <> "/build/packages")
    False -> Ok(Nil)
  }
}

/// What the run says about its types: why it has none, or each rule that
/// reads types and covers no module of the public API. `files` are the
/// Gleam files of the package, relative to its root.
pub fn get_types_diagnostics(
  run_types: RunTypes,
  rules rules: List(Rule),
  files files: List(String),
) -> List(Diagnostic) {
  case run_types {
    NoTypedRule -> []
    TypesMissing(error) -> [
      Diagnostic(path: "", place: None, message: format_types_error(error)),
    ]
    TypesReady(types) ->
      rules
      |> filter(is_typed_rule_on)
      |> filter(is_looking_at_nothing(_, types:, files:))
      |> map(create_nothing_diagnostic)
  }
}

/// The text of an error of the types, for people.
pub fn format_types_error(error: TypesError) -> String {
  case error {
    GleamMissing ->
      "the rules that read types need the command gleam, and it is not on the PATH"
    ExportFailed(exit_code:, output:) ->
      "gleam export package-interface stopped with exit code "
      <> inspect(exit_code)
      <> ", so the rules that read types did not run: "
      <> get_compiler_error(output)
    ExportUnreadable(path:, cause:) ->
      "the rules that read types cannot read "
      <> path
      <> ": "
      <> describe_error(cause)
    PackageFileUnreadable(path:, cause:) ->
      "the rules that read types cannot read "
      <> path
      <> ": "
      <> describe_error(cause)
    ConfigUnparseable(path:, cause:) ->
      "the rules that read types cannot parse "
      <> path
      <> ": "
      <> format_parse_error(cause)
    TargetNotText(path:, got:) ->
      "the target in " <> path <> " is " <> got <> " where String must be"
    DependenciesNotTable(path:, got:) ->
      "the dependencies in "
      <> path
      <> " are "
      <> got
      <> " where a table must be"
    SampleUnwritten(path:, cause:) ->
      "the test kit cannot write " <> path <> ": " <> describe_error(cause)
    ManifestLeft(path:, cause:) ->
      "the compiler wrote "
      <> path
      <> ", and the rules that read types cannot delete it: "
      <> describe_error(cause)
      <> ": delete it"
    UnknownForm(cause:) ->
      "the types from this version of Gleam have a form that this version of dream_quality cannot read ("
      <> format_form_error(cause)
      <> "): use a version of Gleam that it supports"
  }
}

/// The run of the package asked the compiler for its types before the
/// copy, and the compiler keeps the downloaded packages in
/// `build/packages`. A run whose compiler gave no types stops before it
/// copies the start of a branch.
fn copy_packages(packages: String, to target: String) -> Result(Nil, Failure) {
  copy_folder(at: packages, to: target)
  |> map_error(convert_copy_error_to_failure)
}

fn convert_copy_error_to_failure(error: FolderCopyError) -> Failure {
  CopyFailed(error.path, error.cause)
}

fn load_ready_types(root: String) -> RunTypes {
  case load_public_types(root) {
    Ok(types) -> TypesReady(types)
    Error(error) -> TypesMissing(error)
  }
}

fn is_typed_rule_on(rule: Rule) -> Bool {
  is_types_check(rule) && get_severity(rule) != Off
}

fn is_looking_at_nothing(
  rule: Rule,
  types types: PublicTypes,
  files files: List(String),
) -> Bool {
  !any(files, is_public_file_of(_, rule:, types:))
}

fn is_public_file_of(
  path: String,
  rule rule: Rule,
  types types: PublicTypes,
) -> Bool {
  case split(path, "/") {
    ["src", ..] ->
      !is_skipped(rule, path) && has_module(types, get_source_module(path))
    _ -> False
  }
}

/// `src/shop/cart.gleam` is the module `shop/cart`.
fn get_source_module(path: String) -> String {
  path
  |> drop_start(4)
  |> drop_end(6)
}

fn create_nothing_diagnostic(rule: Rule) -> Diagnostic {
  Diagnostic(
    path: "",
    place: None,
    message: get_name(rule)
      <> " reads the types of the public API, and covers no public module under src, so it checked nothing: change its include or exclude",
  )
}

/// The compiler prints its progress and its warnings before an error, and
/// the error takes many lines. A person needs its title and its place, as
/// `error: Type mismatch at src/shop.gleam:3:5`. Output in another form is
/// given whole.
fn get_compiler_error(output: String) -> String {
  case drop_while(split(output, "\n"), is_not_error_line) {
    [title, place, ..] -> trim(title) <> get_error_place(place)
    _ -> trim(output)
  }
}

fn is_not_error_line(line: String) -> Bool {
  !starts_with(line, "error")
}

/// The line under the title of an error is `┌─ path:line:column`.
fn get_error_place(line: String) -> String {
  case split_once(line, "─ ") {
    Ok(#(_frame, place)) -> " at " <> trim(place)
    Error(Nil) -> ""
  }
}

fn format_form_error(error: json.DecodeError) -> String {
  case error {
    UnexpectedEndOfInput -> "the file ends too early"
    UnexpectedByte(byte) -> "an unexpected byte " <> byte
    UnexpectedSequence(sequence) -> "an unexpected text " <> sequence
    UnableToDecode(errors) ->
      "an unknown part at " <> format_decode_paths(errors)
  }
}

fn format_decode_paths(errors: List(decode.DecodeError)) -> String {
  errors |> map(format_decode_path) |> join(", ")
}

fn format_decode_path(error: decode.DecodeError) -> String {
  join(error.path, ".") <> " (expected " <> error.expected <> ")"
}
