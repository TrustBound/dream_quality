//// Reads the file that `gleam export package-interface` writes into the
//// types of the public API. A part of a form that this reader does not
//// know, such as a new kind of type, stops it.

import dream_quality/types.{
  type Constructor, type Parameter, type PublicAlias, type PublicConstant,
  type PublicFunction, type PublicType, type PublicTypes, type Type,
  type TypesError, Constructor, Function, Named, Parameter, PublicAlias,
  PublicConstant, PublicFunction, PublicType, Tuple, UnknownForm, Variable,
  create_public_types,
}
import gleam/dict.{type Dict, to_list}
import gleam/dynamic/decode.{
  type Decoder, dict, failure, field, int, list, optional, recursive, string,
  success, then,
}
import gleam/json.{parse}
import gleam/list.{map, sort}
import gleam/order.{type Order}
import gleam/result.{map_error}
import gleam/string.{compare}

/// The items of one module.
type ModuleItems {
  ModuleItems(
    functions: Dict(String, FunctionBody),
    custom_types: Dict(String, TypeBody),
    aliases: Dict(String, AliasBody),
    constants: Dict(String, Type),
  )
}

/// A public function without its name, which is the key of its entry.
type FunctionBody {
  FunctionBody(parameters: List(Parameter), return: Type)
}

/// A public custom type without its name.
type TypeBody {
  TypeBody(parameters: Int, constructors: List(Constructor))
}

/// A public type alias without its name.
type AliasBody {
  AliasBody(parameters: Int, type_: Type)
}

/// Reads the text of the file, for the target of the package.
pub fn parse_interface(
  text: String,
  target target: String,
) -> Result(PublicTypes, TypesError) {
  parse(text, interface_decoder(target)) |> map_error(UnknownForm)
}

fn interface_decoder(target: String) -> Decoder(PublicTypes) {
  use package <- field("name", string)
  use modules <- field("modules", dict(string, module_decoder()))
  success(create_public_types(
    package:,
    target:,
    modules: modules |> sort_entries |> map(create_module_entry),
  ))
}

fn create_module_entry(
  entry: #(String, ModuleItems),
) -> #(
  String,
  List(PublicFunction),
  List(PublicType),
  List(PublicAlias),
  List(PublicConstant),
) {
  let #(name, items) = entry
  #(
    name,
    items.functions |> sort_entries |> map(create_function),
    items.custom_types |> sort_entries |> map(create_custom_type),
    items.aliases |> sort_entries |> map(create_alias),
    items.constants |> sort_entries |> map(create_constant),
  )
}

fn sort_entries(items: Dict(String, a)) -> List(#(String, a)) {
  items |> to_list |> sort(compare_keys)
}

fn compare_keys(first: #(String, a), second: #(String, a)) -> Order {
  compare(first.0, second.0)
}

fn create_function(entry: #(String, FunctionBody)) -> PublicFunction {
  let #(name, body) = entry
  PublicFunction(name:, parameters: body.parameters, return: body.return)
}

fn create_custom_type(entry: #(String, TypeBody)) -> PublicType {
  let #(name, body) = entry
  PublicType(
    name:,
    parameters: body.parameters,
    constructors: body.constructors,
  )
}

fn create_alias(entry: #(String, AliasBody)) -> PublicAlias {
  let #(name, body) = entry
  PublicAlias(name:, parameters: body.parameters, type_: body.type_)
}

fn create_constant(entry: #(String, Type)) -> PublicConstant {
  let #(name, type_) = entry
  PublicConstant(name:, type_:)
}

fn module_decoder() -> Decoder(ModuleItems) {
  use functions <- field("functions", dict(string, function_decoder()))
  use custom_types <- field("types", dict(string, custom_type_decoder()))
  use aliases <- field("type-aliases", dict(string, alias_decoder()))
  use constants <- field("constants", dict(string, constant_decoder()))
  success(ModuleItems(functions:, custom_types:, aliases:, constants:))
}

fn function_decoder() -> Decoder(FunctionBody) {
  use parameters <- field("parameters", list(parameter_decoder()))
  use return <- field("return", type_decoder())
  success(FunctionBody(parameters:, return:))
}

fn custom_type_decoder() -> Decoder(TypeBody) {
  use parameters <- field("parameters", int)
  use constructors <- field("constructors", list(constructor_decoder()))
  success(TypeBody(parameters:, constructors:))
}

fn constructor_decoder() -> Decoder(Constructor) {
  use name <- field("name", string)
  use fields <- field("parameters", list(parameter_decoder()))
  success(Constructor(name:, fields:))
}

fn alias_decoder() -> Decoder(AliasBody) {
  use parameters <- field("parameters", int)
  use type_ <- field("alias", type_decoder())
  success(AliasBody(parameters:, type_:))
}

fn constant_decoder() -> Decoder(Type) {
  field("type", type_decoder(), success)
}

fn parameter_decoder() -> Decoder(Parameter) {
  use label <- field("label", optional(string))
  use type_ <- field("type", type_decoder())
  success(Parameter(label:, type_:))
}

/// A type of each kind that the reader knows. Another kind stops it.
fn type_decoder() -> Decoder(Type) {
  recursive(create_type_decoder)
}

fn create_type_decoder() -> Decoder(Type) {
  field("kind", string, success) |> then(get_kind_decoder)
}

fn get_kind_decoder(kind: String) -> Decoder(Type) {
  case kind {
    "named" -> named_decoder()
    "fn" -> function_type_decoder()
    "tuple" -> tuple_decoder()
    "variable" -> variable_decoder()
    _ -> failure(Variable(0), "a kind of type: named, fn, tuple or variable")
  }
}

fn named_decoder() -> Decoder(Type) {
  use package <- field("package", string)
  use module <- field("module", string)
  use name <- field("name", string)
  use parameters <- field("parameters", list(type_decoder()))
  success(Named(package:, module:, name:, parameters:))
}

fn function_type_decoder() -> Decoder(Type) {
  use parameters <- field("parameters", list(type_decoder()))
  use return <- field("return", type_decoder())
  success(Function(parameters:, return:))
}

fn tuple_decoder() -> Decoder(Type) {
  field("elements", list(type_decoder()), create_tuple_decoder)
}

fn create_tuple_decoder(elements: List(Type)) -> Decoder(Type) {
  success(Tuple(elements:))
}

fn variable_decoder() -> Decoder(Type) {
  field("id", int, create_variable_decoder)
}

fn create_variable_decoder(id: Int) -> Decoder(Type) {
  success(Variable(id:))
}
