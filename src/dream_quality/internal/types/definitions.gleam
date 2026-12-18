//// Finds the definition in the syntax tree of an item that the types of
//// the public API name. A module cannot have two items of one kind with
//// one name, except one for each `@target`, so the name and the target of
//// the package find exactly one.

import glance.{
  type Attribute, type Constant, type CustomType, type Definition, type Function,
  type Module, type Span, type TypeAlias, Attribute, Variable,
}
import gleam/list.{all, filter, find, map}
import gleam/result.{map as map_result}

/// The place of a function.
pub fn find_function_span(
  module: Module,
  name name: String,
  target target: String,
) -> Result(Span, Nil) {
  module.functions
  |> filter(is_for_target(_, target))
  |> map(get_function_place)
  |> find_place(name)
}

/// The place of a custom type.
pub fn find_custom_type_span(
  module: Module,
  name name: String,
  target target: String,
) -> Result(Span, Nil) {
  module.custom_types
  |> filter(is_for_target(_, target))
  |> map(get_custom_type_place)
  |> find_place(name)
}

/// The place of a type alias.
pub fn find_alias_span(
  module: Module,
  name name: String,
  target target: String,
) -> Result(Span, Nil) {
  module.type_aliases
  |> filter(is_for_target(_, target))
  |> map(get_alias_place)
  |> find_place(name)
}

/// The place of a constant.
pub fn find_constant_span(
  module: Module,
  name name: String,
  target target: String,
) -> Result(Span, Nil) {
  module.constants
  |> filter(is_for_target(_, target))
  |> map(get_constant_place)
  |> find_place(name)
}

fn get_function_place(definition: Definition(Function)) -> #(String, Span) {
  #(definition.definition.name, definition.definition.location)
}

fn get_custom_type_place(
  definition: Definition(CustomType),
) -> #(String, Span) {
  #(definition.definition.name, definition.definition.location)
}

fn get_alias_place(definition: Definition(TypeAlias)) -> #(String, Span) {
  #(definition.definition.name, definition.definition.location)
}

fn get_constant_place(definition: Definition(Constant)) -> #(String, Span) {
  #(definition.definition.name, definition.definition.location)
}

fn find_place(
  places: List(#(String, Span)),
  name: String,
) -> Result(Span, Nil) {
  places |> find(has_place_name(_, name)) |> map_result(get_span)
}

fn has_place_name(place: #(String, Span), name: String) -> Bool {
  place.0 == name
}

fn get_span(place: #(String, Span)) -> Span {
  place.1
}

/// A definition with no `@target`, or with the target of the package.
fn is_for_target(definition: Definition(a), target: String) -> Bool {
  all(definition.attributes, is_not_other_target(_, target))
}

fn is_not_other_target(attribute: Attribute, target: String) -> Bool {
  case attribute {
    Attribute(name: "target", arguments: [Variable(name:, ..)]) ->
      name == target
    _ -> True
  }
}
