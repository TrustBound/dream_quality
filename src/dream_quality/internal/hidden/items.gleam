//// The items of a module that have `@internal`, and the names that each
//// definition of the module writes.

import dream_quality/internal/syntax/byte.{get_utf8_slice}
import dream_quality/internal/syntax/calls.{has_internal_attribute}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Module,
  type Span, type TypeAlias, type Variant, Public,
}
import gleam/list.{drop, filter, filter_map, flatten, last, map}
import gleam/string.{contains, split, to_graphemes}

/// The letters and digits of a name.
const name_letters =
  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

/// What an item with `@internal` is.
pub type ItemKind {
  FunctionItem
  ConstantItem
  TypeItem
}

/// An item with `@internal`. A type gives the names of its constructors.
pub type InternalItem {
  InternalItem(
    name: String,
    kind: ItemKind,
    at: Span,
    constructors: List(String),
  )
}

/// One definition of a module: its place, whether it is public, the names
/// that it defines (a type with its constructors), each name that its text
/// writes, and each name that its text writes after a dot. The names come
/// from the text, so a name in a string or a comment counts too: a check
/// that asks "is this name used" can only find more uses than there are.
pub type Written {
  Written(
    at: Span,
    is_public: Bool,
    defines: List(String),
    names: List(String),
    dotted: List(String),
  )
}

/// Gets each public item with `@internal` of the module.
pub fn get_internal_items(module: Module) -> List(InternalItem) {
  flatten([
    module.functions
      |> filter(is_internal_public)
      |> map(create_function_item),
    module.constants
      |> filter(is_internal_public_constant)
      |> map(create_constant_item),
    module.custom_types
      |> filter(is_internal_public_type)
      |> map(create_type_item),
    module.type_aliases
      |> filter(is_internal_public_alias)
      |> map(create_alias_item),
  ])
}

/// Gets each definition of the module with the names that its text
/// writes. The source is the text that the module was parsed from.
pub fn get_written_definitions(
  module: Module,
  source source: String,
) -> List(Written) {
  flatten([
    map(module.functions, create_written_function(_, source)),
    map(module.constants, create_written_constant(_, source)),
    map(module.custom_types, create_written_type(_, source)),
    map(module.type_aliases, create_written_alias(_, source)),
  ])
}

/// Gets each name that a text writes: each run of letters, digits and `_`.
pub fn get_text_names(text: String) -> List(String) {
  collect_names(to_graphemes(text), current: "", names: [])
}

/// Gets each name that a text writes right after a dot, as `pool` in
/// `config.pool`.
pub fn get_dotted_names(text: String) -> List(String) {
  text
  |> split(".")
  |> drop(1)
  |> map(get_text_names)
  |> filter_map(last)
}

fn is_internal_public(definition: Definition(Function)) -> Bool {
  has_internal_attribute(definition)
  && definition.definition.publicity == Public
}

fn is_internal_public_constant(definition: Definition(Constant)) -> Bool {
  has_internal_attribute(definition)
  && definition.definition.publicity == Public
}

fn is_internal_public_type(definition: Definition(CustomType)) -> Bool {
  has_internal_attribute(definition)
  && definition.definition.publicity == Public
}

fn is_internal_public_alias(definition: Definition(TypeAlias)) -> Bool {
  has_internal_attribute(definition)
  && definition.definition.publicity == Public
}

fn create_function_item(definition: Definition(Function)) -> InternalItem {
  let function = definition.definition
  InternalItem(
    name: function.name,
    kind: FunctionItem,
    at: function.location,
    constructors: [],
  )
}

fn create_constant_item(definition: Definition(Constant)) -> InternalItem {
  let constant = definition.definition
  InternalItem(
    name: constant.name,
    kind: ConstantItem,
    at: constant.location,
    constructors: [],
  )
}

fn create_type_item(definition: Definition(CustomType)) -> InternalItem {
  let custom_type = definition.definition
  InternalItem(
    name: custom_type.name,
    kind: TypeItem,
    at: custom_type.location,
    constructors: map(custom_type.variants, get_variant_name),
  )
}

fn create_alias_item(definition: Definition(TypeAlias)) -> InternalItem {
  let alias = definition.definition
  InternalItem(
    name: alias.name,
    kind: TypeItem,
    at: alias.location,
    constructors: [],
  )
}

fn get_variant_name(variant: Variant) -> String {
  variant.name
}

fn create_written_function(
  definition: Definition(Function),
  source: String,
) -> Written {
  let function = definition.definition
  let text = get_span_text(source, function.location)
  Written(
    at: function.location,
    is_public: function.publicity == Public,
    defines: [function.name],
    names: get_text_names(text),
    dotted: get_dotted_names(text),
  )
}

fn create_written_constant(
  definition: Definition(Constant),
  source: String,
) -> Written {
  let constant = definition.definition
  let text = get_span_text(source, constant.location)
  Written(
    at: constant.location,
    is_public: constant.publicity == Public,
    defines: [constant.name],
    names: get_text_names(text),
    dotted: get_dotted_names(text),
  )
}

fn create_written_type(
  definition: Definition(CustomType),
  source: String,
) -> Written {
  let custom_type = definition.definition
  let text = get_span_text(source, custom_type.location)
  Written(
    at: custom_type.location,
    is_public: custom_type.publicity == Public,
    defines: [custom_type.name, ..map(custom_type.variants, get_variant_name)],
    names: get_text_names(text),
    dotted: get_dotted_names(text),
  )
}

fn create_written_alias(
  definition: Definition(TypeAlias),
  source: String,
) -> Written {
  let alias = definition.definition
  let text = get_span_text(source, alias.location)
  Written(
    at: alias.location,
    is_public: alias.publicity == Public,
    defines: [alias.name],
    names: get_text_names(text),
    dotted: get_dotted_names(text),
  )
}

fn get_span_text(source: String, span: Span) -> String {
  get_utf8_slice(source, span.start, span.end - span.start)
}

fn collect_names(
  graphemes: List(String),
  current current: String,
  names names: List(String),
) -> List(String) {
  case graphemes {
    [] -> add_name(names, current)
    [grapheme, ..rest] -> collect_grapheme(grapheme, rest, current:, names:)
  }
}

fn collect_grapheme(
  grapheme: String,
  rest: List(String),
  current current: String,
  names names: List(String),
) -> List(String) {
  case is_name_grapheme(grapheme) {
    True -> collect_names(rest, current: current <> grapheme, names:)
    False -> collect_names(rest, current: "", names: add_name(names, current))
  }
}

fn add_name(names: List(String), name: String) -> List(String) {
  case name {
    "" -> names
    _ -> [name, ..names]
  }
}

fn is_name_grapheme(grapheme: String) -> Bool {
  grapheme == "_" || contains(name_letters, grapheme)
}
