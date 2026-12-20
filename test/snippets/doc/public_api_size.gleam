import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnTypes,
  create_file_finding, create_rule, get_files, get_module_name, get_path,
}
import dream_quality/types.{
  type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
  get_aliases, get_constants, get_custom_types, get_functions, get_modules,
  get_package_name, get_target, has_module, has_public_type, walk_named_types,
}
import gleam/int.{to_string}
import gleam/list.{filter, filter_map, flat_map, length, map, unique}
import gleam/string.{join}

/// A rule that reads types and tells, on each public module, the size of
/// its public API: its functions, types, aliases and constants, and each
/// named type that its functions use, at every level.
pub fn public_api_size() -> Rule {
  create_rule(
    name: "Shop.PublicApiSize",
    description: "Each public module tells the size of its public API.",
    check: OnTypes(find_sizes),
  )
}

/// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// It has the type Cart."
pub fn describe_module(types: PublicTypes, module: String) -> String {
  let functions = get_functions(types, module)
  module
  <> " of "
  <> get_package_name(types)
  <> " on "
  <> get_target(types)
  <> ", 1 of "
  <> to_string(length(get_modules(types)))
  <> " public modules: "
  <> join(
    [
      count(length(functions), "function"),
      count(length(get_custom_types(types, module)), "type"),
      count(length(get_aliases(types, module)), "alias"),
      count(length(get_constants(types, module)), "constant"),
    ],
    ", ",
  )
  <> ". Its functions use "
  <> join(get_used_names(functions), ", ")
  <> "."
  <> describe_cart(types, module)
}

fn find_sizes(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  get_files(files)
  |> filter(is_public_file(_, types))
  |> map(create_size_finding(_, types))
}

/// A hidden module, a test and a module with `@internal` are not public.
fn is_public_file(file: File, types: PublicTypes) -> Bool {
  has_module(types, get_module_name(file))
}

fn create_size_finding(file: File, types: PublicTypes) -> Finding {
  create_file_finding(
    get_path(file),
    message: describe_module(types, get_module_name(file)),
  )
}

fn count(number: Int, word: String) -> String {
  case number, word {
    1, _ -> "1 " <> word
    _, "alias" -> to_string(number) <> " aliases"
    _, _ -> to_string(number) <> " " <> word <> "s"
  }
}

fn get_used_names(functions: List(PublicFunction)) -> List(String) {
  functions
  |> flat_map(get_function_types)
  |> flat_map(walk_named_types)
  |> filter_map(get_type_name)
  |> unique
}

fn get_function_types(function: PublicFunction) -> List(Type) {
  [function.return, ..map(function.parameters, get_parameter_type)]
}

fn get_parameter_type(parameter: Parameter) -> Type {
  parameter.type_
}

fn get_type_name(type_: Type) -> Result(String, Nil) {
  case type_ {
    Named(name:, ..) -> Ok(name)
    _ -> Error(Nil)
  }
}

fn describe_cart(types: PublicTypes, module: String) -> String {
  case has_public_type(types, module:, name: "Cart") {
    True -> " It has the type Cart."
    False -> ""
  }
}
