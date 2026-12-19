//// The check of `Naming.ListedVerb`: a function of `src`, public or
//// private, starts with a verb of the
//// table of the standards, or is named as the value that it gives. A name
//// with no listed verb is reported only when the tool is sure that it
//// breaks one of three conditions: the function gives one type that is
//// not a `Result`, an `Option` or a `List`; its name ends with the last
//// word of that type, or the type is one whose values hold their own
//// names; and each function of the package that gives that type has the
//// same form.
////
//// The tool leaves some names to a reader, because it cannot be sure:
//// `main`, a name of one word (a builder step or a factory), a function
//// with no parameter (a factory such as `not_found()`), a function with no
//// written return type, and a type that the tool cannot read for certain.

import dream_quality.{
  type File, type Finding, Source, create_finding, get_kind, get_module_name,
  get_syntax,
}
import dream_quality/internal/messages/text_pattern.{
  type TextPattern, is_pattern_match, parse_pattern,
}
import dream_quality/internal/naming/return_types.{
  type ReturnType, type TypeTable, Container, KnownType, TypeDoubt, UnnamedType,
  create_type_table, get_return_type,
}
import dream_quality/internal/syntax/names.{split_words}
import glance.{type Definition, type Function, type FunctionParameter, type Type}
import gleam/list.{
  any, contains, filter, filter_map, find, first, flat_map, last, map,
}
import gleam/option.{type Option, None, Some, from_result, then}
import gleam/result
import gleam/string.{drop_end, ends_with, join}

/// A function of the package, with what the check needs to know of it.
type Named {
  Named(
    file: File,
    function: Function,
    has_verb: Bool,
    return_type: Option(ReturnType),
    first_type: Option(ReturnType),
  )
}

/// What the check reads: the verbs as patterns of the whole name, and the
/// types whose values hold their own names.
pub type Table {
  Table(verbs: List(String), named_types: List(String))
}

/// The table, read for the check. A maker start is the fixed start of a
/// verb that ends with `*`, such as `create_` for `create_*`.
type Verbs {
  Verbs(
    patterns: List(TextPattern),
    maker_starts: List(String),
    named_types: List(String),
  )
}

/// Finds each function of the source modules whose name breaks the rule.
/// The functions that give one type: its key, its name, and the starts of
/// the verbs that make a general maker of it.
type Group {
  Group(key: Option(String), type_name: String, maker_starts: List(String))
}

/// A verb that does not parse matches nothing: the run stops before the
/// check with the error of the standards.
pub fn find_verb_problems(files: List(File), table: Table) -> List(Finding) {
  let verbs =
    Verbs(
      patterns: filter_map(table.verbs, parse_pattern),
      maker_starts: filter_map(table.verbs, get_maker_start),
      named_types: table.named_types,
    )
  let sources = filter(files, is_source)
  let types = create_type_table(sources)
  let functions =
    flat_map(sources, get_named_functions(_, types:, table: verbs))
  filter_map(functions, find_name_problem(_, functions:, table: verbs))
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

fn get_named_functions(
  file: File,
  types types: TypeTable,
  table table: Verbs,
) -> List(Named) {
  map(get_syntax(file).functions, create_named(file, _, types:, table:))
}

fn create_named(
  file: File,
  definition: Definition(Function),
  types types: TypeTable,
  table table: Verbs,
) -> Named {
  let function = definition.definition
  Named(
    file:,
    function:,
    has_verb: any(table.patterns, is_pattern_match(_, function.name)),
    return_type: option.map(function.return, get_return_type(
      types,
      file,
      type_: _,
    )),
    first_type: get_first_type(function, types:, file:),
  )
}

/// The type of the first parameter, read as a return type is read.
fn get_first_type(
  function: Function,
  types types: TypeTable,
  file file: File,
) -> Option(ReturnType) {
  function.parameters
  |> first
  |> from_result
  |> then(get_parameter_type)
  |> option.map(get_return_type(types, file, type_: _))
}

fn get_parameter_type(parameter: FunctionParameter) -> Option(Type) {
  parameter.type_
}

fn find_name_problem(
  named: Named,
  functions functions: List(Named),
  table table: Verbs,
) -> Result(Finding, Nil) {
  case is_value_name_claim(named), named.return_type {
    True, Some(return_type) ->
      find_type_problem(named, return_type, functions:, table:)
    True, None | False, _ -> Error(Nil)
  }
}

/// A name that the check reads as named for its value: no listed verb, and
/// none of the forms that the check leaves to a reader.
fn is_value_name_claim(named: Named) -> Bool {
  !named.has_verb && is_provable_name(named.function)
}

fn is_provable_name(function: Function) -> Bool {
  function.name != "main" && has_words_and_parameters(function)
}

fn has_words_and_parameters(function: Function) -> Bool {
  string.contains(function.name, "_") && function.parameters != []
}

fn find_type_problem(
  named: Named,
  return_type: ReturnType,
  functions functions: List(Named),
  table table: Verbs,
) -> Result(Finding, Nil) {
  case return_type {
    Container(name:) -> Ok(create_container_finding(named, name))
    UnnamedType(kind:) -> Ok(create_unnamed_finding(named, kind))
    KnownType(name:, key:) ->
      find_known_type_problem(named, name:, key:, functions:, table:)
    TypeDoubt -> Error(Nil)
  }
}

fn find_known_type_problem(
  named: Named,
  name name: String,
  key key: Option(String),
  functions functions: List(Named),
  table table: Verbs,
) -> Result(Finding, Nil) {
  case
    has_type_word(named.function.name, name),
    contains(table.named_types, name)
  {
    True, _ | False, True ->
      find_form_problem(
        named,
        Group(key:, type_name: name, maker_starts: table.maker_starts),
        functions:,
      )
    False, False -> Ok(create_word_finding(named, type_name: name))
  }
}

/// The last word of the name is the last word of the type: `max_depth_setting`
/// for `IntSetting`.
fn has_type_word(function_name: String, type_name: String) -> Bool {
  last(split_words(function_name)) == last(split_words(type_name))
}

fn find_form_problem(
  named: Named,
  group: Group,
  functions functions: List(Named),
) -> Result(Finding, Nil) {
  case group.key {
    Some(_) ->
      functions
      |> find(is_other_form(_, group))
      |> result.map(create_form_finding(named, _))
    None -> Error(Nil)
  }
}

/// A function with a verb that gives the type of the group, and is neither
/// its general maker nor a change of a value of the type.
fn is_other_form(named: Named, group: Group) -> Bool {
  is_verb_function_of_type(named, group) && !is_kept_verb(named, group)
}

/// The two functions with a verb that a group of named values keeps.
fn is_kept_verb(named: Named, group: Group) -> Bool {
  is_general_maker(named, group) || is_change(named, group)
}

/// The first parameter has the type that the function gives: `set_why`
/// takes a `Rule` and gives it back changed, so it makes no value.
fn is_change(named: Named, group: Group) -> Bool {
  get_key(named.first_type) == group.key
}

fn is_verb_function_of_type(named: Named, group: Group) -> Bool {
  named.has_verb && get_named_key(named) == group.key
}

/// The noun after the verb is the name of the type: `create_rule` for
/// `Rule`, when `create_*` is a verb of the table.
fn is_general_maker(named: Named, group: Group) -> Bool {
  let noun = join(split_words(group.type_name), "_")
  any(group.maker_starts, is_maker_name(_, named.function.name, noun:))
}

fn is_maker_name(start: String, name: String, noun noun: String) -> Bool {
  start <> noun == name
}

fn get_maker_start(verb: String) -> Result(String, Nil) {
  let start = drop_end(verb, 1)
  case ends_with(verb, "*"), is_plain_start(start) {
    True, True -> Ok(start)
    True, False | False, _ -> Error(Nil)
  }
}

fn is_plain_start(start: String) -> Bool {
  !string.contains(start, "*") && !string.contains(start, "{")
}

fn get_named_key(named: Named) -> Option(String) {
  get_key(named.return_type)
}

fn get_key(return_type: Option(ReturnType)) -> Option(String) {
  case return_type {
    Some(KnownType(key:, ..)) -> key
    Some(Container(..)) | Some(UnnamedType(..)) | Some(TypeDoubt) | None -> None
  }
}

fn create_container_finding(named: Named, container: String) -> Finding {
  create_finding(
    named.file,
    at: named.function.location,
    message: named.function.name
      <> " has no verb of your table, and it gives a "
      <> container
      <> ", not one value: start the name with the verb of its job",
  )
}

fn create_unnamed_finding(named: Named, kind: String) -> Finding {
  create_finding(
    named.file,
    at: named.function.location,
    message: named.function.name
      <> " has no verb of your table, and it gives a "
      <> kind
      <> ", a type with no name: start the name with the verb of its job",
  )
}

fn create_word_finding(named: Named, type_name type_name: String) -> Finding {
  create_finding(
    named.file,
    at: named.function.location,
    message: named.function.name
      <> " has no verb of your table, and does not end with the last word of its type "
      <> type_name
      <> ": start the name with the verb of its job, or end it with that word",
  )
}

fn create_form_finding(named: Named, other: Named) -> Finding {
  create_finding(
    named.file,
    at: named.function.location,
    message: named.function.name
      <> " is named as its value, but "
      <> other.function.name
      <> " in "
      <> get_module_name(other.file)
      <> " gives the same type with a verb: give each function of the type the same form",
  )
}
