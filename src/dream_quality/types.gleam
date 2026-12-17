//// The types of the public API of a package, as the Gleam compiler gives
//// them with `gleam export package-interface`. A rule with the check
//// `OnTypes` gets them as an argument. They hold only the public API:
//// private functions, items with `@internal`, hidden modules and tests are
//// not in them.

import gleam/dict.{type Dict}
import gleam/json
import gleam/list.{flat_map}
import gleam/option.{type Option}
import gleam/result.{unwrap}
import gleam/string.{compare}
import simplifile.{type FileError}

/// The public API of one package: its name, its target, and each public
/// module with its public functions, types, type aliases and constants.
/// Only a run and the test kit make one, from the compiler.
pub opaque type PublicTypes {
  PublicTypes(
    package: String,
    target: String,
    modules: Dict(String, PublicModule),
  )
}

/// The public items of one module.
type PublicModule {
  PublicModule(
    functions: List(PublicFunction),
    custom_types: List(PublicType),
    aliases: List(PublicAlias),
    constants: List(PublicConstant),
  )
}

/// A type as the compiler knows it. An alias is already replaced by the
/// type behind it.
pub type Type {
  /// A named type, such as `Int`, `List(String)` or `Option(a)`.
  Named(
    /// The package of the type. It is empty for a type of the prelude, such
    /// as `Int`, `String`, `Bool`, `Nil`, `List` and `Result`.
    package: String,
    /// The module of the type, such as `gleam/option`. It is `gleam` for a
    /// type of the prelude.
    module: String,
    /// The name of the type, such as `Option`.
    name: String,
    /// The types in its parameters, in order.
    parameters: List(Type),
  )
  /// A function type, such as `fn(Int) -> String`.
  Function(
    /// The types of its parameters, in order.
    parameters: List(Type),
    /// The type that it returns.
    return: Type,
  )
  /// A tuple type, such as `#(Int, String)`.
  Tuple(
    /// The types of its elements, in order.
    elements: List(Type),
  )
  /// A type variable, such as `a` in `List(a)`.
  Variable(
    /// The number of the variable. Two places with the same number in one
    /// signature are the same type.
    id: Int,
  )
}

/// A public function: its name, its parameters and the type that it
/// returns, also when its source writes no type.
pub type PublicFunction {
  /// One public function.
  PublicFunction(
    /// The name of the function.
    name: String,
    /// Its parameters, in order.
    parameters: List(Parameter),
    /// The type that it returns.
    return: Type,
  )
}

/// A parameter of a function or a field of a constructor.
pub type Parameter {
  /// One parameter.
  Parameter(
    /// Its label, if it has one.
    label: Option(String),
    /// Its type.
    type_: Type,
  )
}

/// A public custom type. An opaque type has no constructors here.
pub type PublicType {
  /// One public custom type.
  PublicType(
    /// The name of the type.
    name: String,
    /// The number of its type parameters.
    parameters: Int,
    /// Its public constructors, in order. It is empty for an opaque type.
    constructors: List(Constructor),
  )
}

/// A public constructor of a custom type.
pub type Constructor {
  /// One constructor.
  Constructor(
    /// The name of the constructor.
    name: String,
    /// Its fields, in order.
    fields: List(Parameter),
  )
}

/// A public type alias.
pub type PublicAlias {
  /// One public type alias.
  PublicAlias(
    /// The name of the alias.
    name: String,
    /// The number of its type parameters.
    parameters: Int,
    /// The type behind the alias.
    type_: Type,
  )
}

/// A public constant.
pub type PublicConstant {
  /// One public constant.
  PublicConstant(
    /// The name of the constant.
    name: String,
    /// Its type.
    type_: Type,
  )
}

/// Why the run has no types of the public API. Each one makes the run
/// incomplete, with exit code 2.
pub type TypesError {
  /// The command `gleam` is not on the `PATH`.
  GleamMissing
  /// `gleam export package-interface` stopped, for example because the
  /// code has a type error, `gleam.toml` asks for another version of
  /// Gleam, or a dependency is missing.
  ExportFailed(
    /// The exit code of the command.
    exit_code: Int,
    /// What the compiler printed.
    output: String,
  )
  /// The command ended well, but the file that it wrote cannot be read.
  ExportUnreadable(
    /// The path of the file.
    path: String,
    /// Why it cannot be read.
    cause: FileError,
  )
  /// The file has a form that this version of the tool cannot read, such
  /// as the form of a newer version of Gleam.
  UnknownForm(
    /// What the reader found.
    cause: json.DecodeError,
  )
}

/// Makes the types of a package. The reader of the compiler's export uses
/// it.
@internal
pub fn create_public_types(
  package package: String,
  target target: String,
  modules modules: List(
    #(
      String,
      List(PublicFunction),
      List(PublicType),
      List(PublicAlias),
      List(PublicConstant),
    ),
  ),
) -> PublicTypes {
  PublicTypes(
    package:,
    target:,
    modules: dict.from_list(list.map(modules, to_entry)),
  )
}

fn to_entry(
  module: #(
    String,
    List(PublicFunction),
    List(PublicType),
    List(PublicAlias),
    List(PublicConstant),
  ),
) -> #(String, PublicModule) {
  let #(name, functions, custom_types, aliases, constants) = module
  #(name, PublicModule(functions:, custom_types:, aliases:, constants:))
}

/// Gives the name of the package, as its `gleam.toml` writes it.
///
/// Returns the name, such as `shop`. The `package` of each `Named` type of
/// this package has the same text.
pub fn get_package_name(types: PublicTypes) -> String {
  types.package
}

/// Gives the target of the package: `erlang` or `javascript`, as the
/// `target` of its `gleam.toml` says, and `erlang` when it says nothing.
///
/// Returns the target. The compiler gives the types for this one target,
/// so a function that exists only for the other target is not in them.
pub fn get_target(types: PublicTypes) -> String {
  types.target
}

/// Gives the names of the public modules.
///
/// Returns each name as an `import` writes it, such as `shop/cart`, in
/// alphabetical order. A module with no public item is in the list too.
pub fn get_modules(types: PublicTypes) -> List(String) {
  types.modules |> dict.keys |> list.sort(compare)
}

/// Checks whether a module is public.
///
/// Returns `True` when the module is in the public API. A hidden module,
/// a test module and a module that does not exist give `False`.
pub fn has_module(types: PublicTypes, module: String) -> Bool {
  dict.has_key(types.modules, module)
}

/// Gives a public function of a module.
///
/// Returns the function, or `None` when the module has no public function
/// with this name: it is private, it has `@internal`, or the module is not
/// public.
pub fn get_function(
  types: PublicTypes,
  module module: String,
  name name: String,
) -> Option(PublicFunction) {
  get_functions(types, module)
  |> list.find(has_function_name(_, name))
  |> option.from_result
}

fn has_function_name(function: PublicFunction, name: String) -> Bool {
  function.name == name
}

/// Gives the public functions of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
pub fn get_functions(
  types: PublicTypes,
  module: String,
) -> List(PublicFunction) {
  get_module_items(types, module).functions
}

/// Gives the public custom types of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
pub fn get_custom_types(
  types: PublicTypes,
  module: String,
) -> List(PublicType) {
  get_module_items(types, module).custom_types
}

/// Gives the public type aliases of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
pub fn get_aliases(types: PublicTypes, module: String) -> List(PublicAlias) {
  get_module_items(types, module).aliases
}

/// Gives the public constants of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
pub fn get_constants(
  types: PublicTypes,
  module: String,
) -> List(PublicConstant) {
  get_module_items(types, module).constants
}

/// Checks whether a module has a public custom type or a public type alias
/// with this name.
///
/// Returns `False` for a type in a hidden module, a type with `@internal`,
/// and a private type.
pub fn has_public_type(
  types: PublicTypes,
  module module: String,
  name name: String,
) -> Bool {
  let items = get_module_items(types, module)
  list.any(items.custom_types, has_type_name(_, name))
  || list.any(items.aliases, has_alias_name(_, name))
}

fn has_type_name(custom_type: PublicType, name: String) -> Bool {
  custom_type.name == name
}

fn has_alias_name(alias: PublicAlias, name: String) -> Bool {
  alias.name == name
}

fn get_module_items(types: PublicTypes, module: String) -> PublicModule {
  dict.get(types.modules, module)
  |> unwrap(PublicModule([], [], [], []))
}

/// Visits a type and every type inside it, at every level.
///
/// Returns each `Named` type, the outer one first: for `Option(List(Int))`
/// that is `Option(List(Int))`, `List(Int)` and `Int`. The parameters and
/// the return of a function type and the elements of a tuple count too.
pub fn walk_named_types(type_: Type) -> List(Type) {
  case type_ {
    Named(parameters:, ..) -> [type_, ..flat_map(parameters, walk_named_types)]
    Function(parameters:, return:) ->
      flat_map([return, ..parameters], walk_named_types)
    Tuple(elements:) -> flat_map(elements, walk_named_types)
    Variable(..) -> []
  }
}

/// Checks whether a type is a type of the prelude with this name, such as
/// `String` or `Nil`.
///
/// Returns `False` for a type of the same name in another module.
pub fn is_prelude_type(type_: Type, name: String) -> Bool {
  case type_ {
    Named(package: "", module: "gleam", name: found, ..) -> found == name
    _ -> False
  }
}
