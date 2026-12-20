//// The names that a module gives: what each pattern, parameter and
//// definition names, and where. A name with no place of its own, such as a
//// parameter, takes the place of the function that holds it.

import dream_quality/internal/syntax/tree.{
  get_inner_statements, walk_module_expressions,
}
import glance.{
  type AssignmentName, type BitArraySize, type BitStringSegmentOption,
  type Clause, type Constant, type CustomType, type Definition, type Expression,
  type Field, type FnParameter, type Function, type FunctionParameter,
  type Import, type Module, type Pattern, type Span, type Statement,
  type TypeAlias, type UsePattern, type Variant, type VariantField, Assignment,
  Case, Discarded, Fn, LabelledField, LabelledVariantField, Named,
  PatternAssignment, PatternBitString, PatternConcatenate, PatternDiscard,
  PatternFloat, PatternInt, PatternList, PatternString, PatternTuple,
  PatternVariable, PatternVariant, ShorthandField, UnlabelledField,
  UnlabelledVariantField, Use,
}
import gleam/list.{
  append, filter, filter_map, first, flat_map, flatten, map, reverse,
}
import gleam/option.{None, Some, values}
import gleam/result.{unwrap}
import gleam/string.{lowercase, to_graphemes, uppercase}

/// A name and the place that reports it.
pub type Name {
  Name(text: String, at: Span)
}

/// Every name that the module binds to a value: the parameters of each
/// function, of each anonymous function, and each name in a pattern.
pub fn walk_bound_names(module: Module) -> List(Name) {
  let expressions = walk_module_expressions(module)
  flatten([
    flat_map(module.functions, get_parameter_names),
    flat_map(module.functions, get_body_names),
    flat_map(flat_map(expressions, get_inner_statements), get_statement_names),
    flat_map(expressions, get_expression_names),
  ])
}

/// Every name that the module gives: the bound names, and the names of its
/// functions, constants, types, constructors, fields, labels, type
/// parameters and import aliases.
pub fn walk_given_names(module: Module) -> List(Name) {
  append(walk_bound_names(module), walk_defined_names(module))
}

/// The names that the module gives that are not bound names: the names of
/// its functions, constants, types, constructors, fields, labels, type
/// parameters and import aliases.
pub fn walk_defined_names(module: Module) -> List(Name) {
  flatten([
    flat_map(module.functions, get_function_names),
    map(module.constants, get_constant_name),
    flat_map(module.custom_types, get_custom_type_names),
    flat_map(module.type_aliases, get_type_alias_names),
    filter_map(module.imports, get_import_alias),
  ])
}

/// The text of a name, with the `_` of a discarded name.
pub fn get_assignment_text(name: AssignmentName) -> String {
  case name {
    Named(text) -> text
    Discarded(text) -> "_" <> text
  }
}

/// Every name that a pattern binds, at every level.
pub fn walk_pattern_names(pattern: Pattern) -> List(Name) {
  case pattern {
    PatternInt(..) | PatternFloat(..) | PatternString(..) -> []
    PatternDiscard(location:, name:) -> [Name(text: "_" <> name, at: location)]
    PatternVariable(location:, name:) -> [Name(text: name, at: location)]
    PatternTuple(elements:, ..) -> flat_map(elements, walk_pattern_names)
    PatternList(elements:, tail:, ..) ->
      append(
        flat_map(elements, walk_pattern_names),
        flat_map(values([tail]), walk_pattern_names),
      )
    PatternAssignment(location:, pattern:, name:) -> [
      Name(text: name, at: location),
      ..walk_pattern_names(pattern)
    ]
    PatternConcatenate(location:, prefix_name:, rest_name:, ..) ->
      map([rest_name, ..values([prefix_name])], get_located_name(_, location))
    PatternBitString(segments:, ..) -> flat_map(segments, get_segment_names)
    PatternVariant(arguments:, ..) -> flat_map(arguments, get_argument_names)
  }
}

/// The words of a name in lower case: `get_user` and `GetUser` both give
/// `get` and `user`, and `HTTPServer` gives `http` and `server`. A leading
/// `_` is not a word.
pub fn split_words(name: String) -> List(String) {
  name
  |> to_graphemes
  |> split_word_graphemes(previous: "_", current: "", words: [])
  |> reverse
  |> filter(is_word)
}

pub fn get_use_pattern_names(pattern: UsePattern) -> List(Name) {
  walk_pattern_names(pattern.pattern)
}

fn get_body_names(definition: Definition(Function)) -> List(Name) {
  flat_map(definition.definition.body, get_statement_names)
}

fn get_parameter_names(definition: Definition(Function)) -> List(Name) {
  let function = definition.definition
  map(function.parameters, get_parameter_name(_, function.location))
}

fn get_parameter_name(parameter: FunctionParameter, at: Span) -> Name {
  Name(text: get_assignment_text(parameter.name), at:)
}

fn get_statement_names(statement: Statement) -> List(Name) {
  case statement {
    Assignment(pattern:, ..) -> walk_pattern_names(pattern)
    Use(patterns:, ..) -> flat_map(patterns, get_use_pattern_names)
    _ -> []
  }
}

fn get_expression_names(expression: Expression) -> List(Name) {
  case expression {
    Fn(location:, arguments:, ..) ->
      map(arguments, get_fn_parameter_name(_, location))
    Case(clauses:, ..) -> flat_map(clauses, get_clause_names)
    _ -> []
  }
}

fn get_fn_parameter_name(parameter: FnParameter, at: Span) -> Name {
  Name(text: get_assignment_text(parameter.name), at:)
}

fn get_clause_names(clause: Clause) -> List(Name) {
  flat_map(flatten(clause.patterns), walk_pattern_names)
}

fn get_located_name(name: AssignmentName, at: Span) -> Name {
  Name(text: get_assignment_text(name), at:)
}

fn get_segment_names(
  segment: #(Pattern, List(BitStringSegmentOption(BitArraySize))),
) -> List(Name) {
  walk_pattern_names(segment.0)
}

fn get_argument_names(argument: Field(Pattern)) -> List(Name) {
  case argument {
    ShorthandField(label:, location:) -> [Name(text: label, at: location)]
    LabelledField(item:, ..) | UnlabelledField(item) -> walk_pattern_names(item)
  }
}

fn get_function_names(definition: Definition(Function)) -> List(Name) {
  let function = definition.definition
  [
    Name(text: function.name, at: function.location),
    ..filter_map(function.parameters, get_label_name(_, function.location))
  ]
}

fn get_label_name(parameter: FunctionParameter, at: Span) -> Result(Name, Nil) {
  case parameter.label {
    Some(label) -> Ok(Name(text: label, at:))
    None -> Error(Nil)
  }
}

fn get_constant_name(definition: Definition(Constant)) -> Name {
  Name(text: definition.definition.name, at: definition.definition.location)
}

fn get_custom_type_names(definition: Definition(CustomType)) -> List(Name) {
  let custom_type = definition.definition
  let at = custom_type.location
  flatten([
    [Name(text: custom_type.name, at:)],
    map(custom_type.parameters, create_name(_, at)),
    flat_map(custom_type.variants, get_variant_names(_, at)),
  ])
}

fn get_variant_names(variant: Variant, at: Span) -> List(Name) {
  [
    Name(text: variant.name, at:),
    ..filter_map(variant.fields, get_field_label(_, at))
  ]
}

fn get_field_label(field: VariantField, at: Span) -> Result(Name, Nil) {
  case field {
    LabelledVariantField(label:, ..) -> Ok(Name(text: label, at:))
    UnlabelledVariantField(..) -> Error(Nil)
  }
}

fn get_type_alias_names(definition: Definition(TypeAlias)) -> List(Name) {
  let alias = definition.definition
  [
    Name(text: alias.name, at: alias.location),
    ..map(alias.parameters, create_name(_, alias.location))
  ]
}

fn create_name(text: String, at: Span) -> Name {
  Name(text:, at:)
}

fn get_import_alias(definition: Definition(Import)) -> Result(Name, Nil) {
  let import_ = definition.definition
  case import_.alias {
    Some(alias) ->
      Ok(Name(text: get_assignment_text(alias), at: import_.location))
    None -> Error(Nil)
  }
}

fn split_word_graphemes(
  graphemes: List(String),
  previous previous: String,
  current current: String,
  words words: List(String),
) -> List(String) {
  case graphemes {
    [] -> [current, ..words]
    ["_", ..rest] ->
      split_word_graphemes(rest, previous: "_", current: "", words: [
        current,
        ..words
      ])
    [grapheme, ..rest] ->
      add_grapheme(grapheme, rest, previous:, current:, words:)
  }
}

fn add_grapheme(
  grapheme: String,
  rest: List(String),
  previous previous: String,
  current current: String,
  words words: List(String),
) -> List(String) {
  let lower = lowercase(grapheme)
  case is_word_start(grapheme, previous, first(rest)) {
    True ->
      split_word_graphemes(rest, previous: grapheme, current: lower, words: [
        current,
        ..words
      ])
    False ->
      split_word_graphemes(
        rest,
        previous: grapheme,
        current: current <> lower,
        words:,
      )
  }
}

/// An upper-case letter starts a word after a lower-case letter, and also
/// after an upper-case letter when a lower-case letter follows it, as the
/// `S` of `HTTPServer`.
fn is_word_start(
  grapheme: String,
  previous: String,
  next next: Result(String, Nil),
) -> Bool {
  is_upper(grapheme) && is_word_end_before(previous, next:)
}

/// Whether a word ends before the capital: a lower case letter is before
/// it, or a capital is before it and a lower case letter after it, as at
/// the D of HTTPDate.
fn is_word_end_before(
  previous: String,
  next next: Result(String, Nil),
) -> Bool {
  is_lower(previous) || is_acronym_end(previous, next:)
}

fn is_acronym_end(previous: String, next next: Result(String, Nil)) -> Bool {
  is_upper(previous) && is_lower_next(next)
}

fn is_lower_next(next: Result(String, Nil)) -> Bool {
  unwrap(result.map(next, is_lower), False)
}

fn is_upper(grapheme: String) -> Bool {
  lowercase(grapheme) != grapheme
}

fn is_lower(grapheme: String) -> Bool {
  uppercase(grapheme) != grapheme
}

fn is_word(word: String) -> Bool {
  word != ""
}
