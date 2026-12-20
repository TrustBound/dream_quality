//// What the return type of a function is, read from the code of the
//// package. The answer is certain or a doubt. A type alias, a type of
//// another package and a type variable are doubts, because the type that
//// they stand for is not in the code that the tool reads.

import dream_quality.{type File, get_module_name, get_syntax}
import dream_quality/internal/syntax/calls.{get_last_segment}
import glance.{
  type CustomType, type Definition, type Import, type Module, type Type,
  type TypeAlias, type UnqualifiedImport, Discarded, FunctionType, HoleType,
  Named, NamedType, TupleType, UnqualifiedImport, VariableType,
}
import gleam/list.{any, contains, find, find_map, map, try_map}
import gleam/option.{type Option, None, Some, from_result, is_some}
import gleam/result
import gleam/string.{join}

/// What the tool knows for certain about a return type. A key names a type
/// with its parameters, so two functions that give the same type have the
/// same key. A type with a parameter that is a doubt has no key.
pub type ReturnType {
  /// `Result`, `Option` or `List`: the function can fail, can give nothing,
  /// or gives many items.
  Container(name: String)
  /// A type with a name, defined in the package or by Gleam.
  KnownType(name: String, key: Option(String))
  /// A tuple or a function: a type with no name.
  UnnamedType(kind: String)
  /// The tool cannot be sure what the type is.
  TypeDoubt
}

/// The modules of the package, to find the type that a name stands for.
pub opaque type TypeTable {
  TypeTable(modules: List(#(String, Module)))
}

/// The module where a type is written.
type Place {
  Place(table: TypeTable, module_name: String, module: Module)
}

/// A type name with its parameters, as written.
type Written {
  Written(name: String, parameters: List(Type))
}

/// The module that a type comes from, and whether the import gives it
/// another name. A type with another name is a doubt: its name and the
/// name in the code differ, so its last word is not certain.
type Imported {
  Imported(module_path: String, renamed: Bool)
}

/// Where a type name of a module is defined.
type Definer {
  AliasDefiner
  CustomDefiner
  NoDefiner
}

const prelude_types = [
  "Int", "Float", "String", "Bool", "Nil", "BitArray", "UtfCodepoint",
]

/// Makes the table of the types of the modules of the package.
pub fn create_type_table(files: List(File)) -> TypeTable {
  TypeTable(modules: map(files, get_named_module))
}

/// Gets what the type `type_`, written in the module of `file`, is. The
/// file is one of the files of the table.
pub fn get_return_type(
  table: TypeTable,
  file: File,
  type_ type_: Type,
) -> ReturnType {
  get_type_at(
    Place(table:, module_name: get_module_name(file), module: get_syntax(file)),
    type_,
  )
}

fn get_named_module(file: File) -> #(String, Module) {
  #(get_module_name(file), get_syntax(file))
}

fn get_type_at(place: Place, type_: Type) -> ReturnType {
  case type_ {
    NamedType(name:, module: None, parameters:, ..) ->
      get_local_type(place, Written(name:, parameters:))
    NamedType(name:, module: Some(alias), parameters:, ..) ->
      get_qualified_type(place, alias, written: Written(name:, parameters:))
    TupleType(..) -> UnnamedType(kind: "tuple")
    FunctionType(..) -> UnnamedType(kind: "function")
    VariableType(..) | HoleType(..) -> TypeDoubt
  }
}

fn get_local_type(place: Place, written: Written) -> ReturnType {
  case get_definer(place.module, written.name) {
    AliasDefiner -> TypeDoubt
    CustomDefiner ->
      create_known_type(place, defined_in: place.module_name, written:)
    NoDefiner -> get_imported_type(place, written)
  }
}

fn get_definer(module: Module, name: String) -> Definer {
  case
    any(module.type_aliases, is_alias_named(_, name)),
    any(module.custom_types, is_custom_type_named(_, name))
  {
    True, _ -> AliasDefiner
    False, True -> CustomDefiner
    False, False -> NoDefiner
  }
}

fn is_alias_named(definition: Definition(TypeAlias), name: String) -> Bool {
  definition.definition.name == name
}

fn is_custom_type_named(
  definition: Definition(CustomType),
  name: String,
) -> Bool {
  definition.definition.name == name
}

fn get_imported_type(place: Place, written: Written) -> ReturnType {
  case find_map(place.module.imports, find_imported_type(_, written.name)) {
    Ok(Imported(module_path:, renamed: False)) ->
      get_type_of_module(place, module_path:, written:)
    Ok(Imported(renamed: True, ..)) -> TypeDoubt
    Error(Nil) -> get_prelude_type(place, written)
  }
}

fn find_imported_type(
  definition: Definition(Import),
  name: String,
) -> Result(Imported, Nil) {
  let import_ = definition.definition
  import_.unqualified_types
  |> find(is_imported_as(_, name))
  |> result.map(get_import_origin(_, import_.module))
}

fn is_imported_as(imported: UnqualifiedImport, name: String) -> Bool {
  case imported {
    UnqualifiedImport(alias: Some(alias), ..) -> alias == name
    UnqualifiedImport(name: original, alias: None) -> original == name
  }
}

fn get_import_origin(
  imported: UnqualifiedImport,
  module_path: String,
) -> Imported {
  Imported(module_path:, renamed: is_some(imported.alias))
}

fn get_prelude_type(place: Place, written: Written) -> ReturnType {
  case written.name, contains(prelude_types, written.name) {
    "Result", _ | "List", _ -> Container(name: written.name)
    _, True -> create_known_type(place, defined_in: "gleam", written:)
    _, False -> TypeDoubt
  }
}

fn get_qualified_type(
  place: Place,
  alias: String,
  written written: Written,
) -> ReturnType {
  case find_map(place.module.imports, find_aliased_module(_, alias)) {
    Ok(module_path) -> get_type_of_module(place, module_path:, written:)
    Error(Nil) -> TypeDoubt
  }
}

fn find_aliased_module(
  definition: Definition(Import),
  alias: String,
) -> Result(String, Nil) {
  let import_ = definition.definition
  case get_import_alias(import_) == alias {
    True -> Ok(import_.module)
    False -> Error(Nil)
  }
}

fn get_import_alias(import_: Import) -> String {
  case import_.alias {
    Some(Named(alias)) -> alias
    Some(Discarded(alias)) -> "_" <> alias
    None -> get_last_segment(import_.module)
  }
}

fn get_type_of_module(
  place: Place,
  module_path module_path: String,
  written written: Written,
) -> ReturnType {
  case module_path, written.name, find_module(place.table, module_path) {
    "gleam/option", "Option", _ -> Container(name: "Option")
    _, _, Ok(module) -> get_package_type(place, module_path:, module:, written:)
    _, _, Error(Nil) -> TypeDoubt
  }
}

fn find_module(table: TypeTable, module_path: String) -> Result(Module, Nil) {
  find_map(table.modules, get_module_if_named(_, module_path))
}

fn get_module_if_named(
  pair: #(String, Module),
  module_path: String,
) -> Result(Module, Nil) {
  case pair {
    #(name, module) if name == module_path -> Ok(module)
    _ -> Error(Nil)
  }
}

fn get_package_type(
  place: Place,
  module_path module_path: String,
  module module: Module,
  written written: Written,
) -> ReturnType {
  case get_definer(module, written.name) {
    CustomDefiner -> create_known_type(place, defined_in: module_path, written:)
    AliasDefiner | NoDefiner -> TypeDoubt
  }
}

fn create_known_type(
  place: Place,
  defined_in defined_in: String,
  written written: Written,
) -> ReturnType {
  KnownType(
    name: written.name,
    key: written.parameters
      |> try_map(get_parameter_key(place, _))
      |> result.map(format_key(_, defined_in <> "." <> written.name))
      |> from_result,
  )
}

fn format_key(parameter_keys: List(String), head: String) -> String {
  case parameter_keys {
    [] -> head
    _ -> head <> "(" <> join(parameter_keys, ", ") <> ")"
  }
}

fn get_parameter_key(place: Place, parameter: Type) -> Result(String, Nil) {
  case get_type_at(place, parameter) {
    KnownType(key: Some(key), ..) -> Ok(key)
    KnownType(key: None, ..) | Container(..) | UnnamedType(..) | TypeDoubt ->
      Error(Nil)
  }
}
