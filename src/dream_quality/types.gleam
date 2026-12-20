//// The types of the public API of a package, as the Gleam compiler gives
//// them with `gleam export package-interface`. A rule with the check
//// `OnTypes` gets them as an argument. They hold only the public API:
//// private functions, items with `@internal`, hidden modules and tests are
//// not in them.

import gleam/dict.{type Dict, from_list, get, has_key, keys}
import gleam/json.{type DecodeError}
import gleam/list.{any, find, flat_map, map, sort}
import gleam/option.{type Option, from_result}
import gleam/result.{unwrap}
import gleam/string.{compare}
import simplifile.{type FileError}
import tom.{type ParseError}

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
    cause: DecodeError,
  )
  /// A file of the package that the reader needs cannot be read: its
  /// `gleam.toml`, or the check whether it has a `manifest.toml`.
  PackageFileUnreadable(
    /// The path of the file.
    path: String,
    /// Why it cannot be read.
    cause: FileError,
  )
  /// The `gleam.toml` of the package does not parse.
  ConfigUnparseable(
    /// The path of the file.
    path: String,
    /// The error of the parser.
    cause: ParseError,
  )
  /// The target in `gleam.toml` is not a text.
  TargetNotText(
    /// The path of the file.
    path: String,
    /// The type of the value that the file has.
    got: String,
  )
  /// The `dependencies` of a `gleam.toml` that the test kit reads is not a
  /// table.
  DependenciesNotTable(
    /// The path of the file.
    path: String,
    /// The type of the value that the file has.
    got: String,
  )
  /// The test kit cannot write a file of a sample to its folder.
  SampleUnwritten(
    /// The path of the file.
    path: String,
    /// Why it cannot be written.
    cause: FileError,
  )
  /// The compiler wrote a `manifest.toml` for a package that had none, and
  /// the reader cannot delete it, so a file that Git sees stays.
  ManifestLeft(
    /// The path of the file.
    path: String,
    /// Why it cannot be deleted.
    cause: FileError,
  )
}

/// Gives the name of the package, as its `gleam.toml` writes it.
///
/// Returns the name, such as `shop`. The `package` of each `Named` type of
/// this package has the same text.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn get_package_name(types: PublicTypes) -> String {
  types.package
}

/// Gives the target of the package: `erlang` or `javascript`, as the
/// `target` of its `gleam.toml` says, and `erlang` when it says nothing.
///
/// Returns the target. The compiler gives the types for this one target,
/// so a function that exists only for the other target is not in them.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn get_target(types: PublicTypes) -> String {
  types.target
}

/// Gives the names of the public modules.
///
/// Returns each name as an `import` writes it, such as `shop/cart`, in
/// alphabetical order. A module with no public item is in the list too.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn get_modules(types: PublicTypes) -> List(String) {
  types.modules |> keys |> sort(compare)
}

/// Checks whether a module is public.
///
/// Returns `True` when the module is in the public API. A hidden module,
/// a test module and a module that does not exist give `False`.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn has_module(types: PublicTypes, module: String) -> Bool {
  has_key(types.modules, module)
}

/// Gives a public function of a module.
///
/// Returns the function, or `None` when the module has no public function
/// with this name: it is private, it has `@internal`, or the module is not
/// public.
///
/// ### Write a rule that reads types <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/typed_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_finding, create_rule, get_files, get_module_name, get_syntax,
///   is_types_check,
/// }
/// import dream_quality/types.{
///   type PublicFunction, type PublicTypes, get_function, is_prelude_type,
/// }
/// import glance.{type Definition, type Function}
/// import gleam/list.{filter, flat_map, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{ends_with}
///
/// /// A rule that reads types: a public function whose name ends in `_total`
/// /// does not return a `Float`. The compiler gives the type that the
/// /// function returns also when the code does not write it.
/// pub fn no_float_total_result() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotalResult",
///     description: "A function that gives a total does not return a Float.",
///     check: OnTypes(find_float_results),
///   )
/// }
///
/// /// True: the command asks the compiler for the types only when such a rule
/// /// is on.
/// pub fn is_float_total_types_check() -> Bool {
///   is_types_check(no_float_total_result())
/// }
///
/// fn find_float_results(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   flat_map(get_files(files), find_in_file(_, types))
/// }
///
/// fn find_in_file(file: File, types: PublicTypes) -> List(Finding) {
///   get_syntax(file).functions
///   |> filter(returns_float_total(_, file:, types:))
///   |> map(create_float_finding(_, file))
/// }
///
/// /// A private function is not in the types, so it is never reported.
/// fn returns_float_total(
///   function: Definition(Function),
///   file file: File,
///   types types: PublicTypes,
/// ) -> Bool {
///   let name = function.definition.name
///   case get_function(types, module: get_module_name(file), name:) {
///     Some(public) -> is_float_total(name, public)
///     None -> False
///   }
/// }
///
/// fn create_float_finding(function: Definition(Function), file: File) -> Finding {
///   create_finding(
///     file,
///     at: function.definition.location,
///     message: function.definition.name
///       <> " returns a Float: give the cents as an Int",
///   )
/// }
///
/// fn is_float_total(name: String, public: PublicFunction) -> Bool {
///   ends_with(name, "_total") && is_prelude_type(public.return, "Float")
/// }
/// ```
pub fn get_function(
  types: PublicTypes,
  module module: String,
  name name: String,
) -> Option(PublicFunction) {
  get_functions(types, module)
  |> find(has_function_name(_, name))
  |> from_result
}

/// Gives the public functions of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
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
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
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
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn get_aliases(types: PublicTypes, module: String) -> List(PublicAlias) {
  get_module_items(types, module).aliases
}

/// Gives the public constants of a module.
///
/// Returns them in alphabetical order, or an empty list when the module is
/// not public.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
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
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
pub fn has_public_type(
  types: PublicTypes,
  module module: String,
  name name: String,
) -> Bool {
  let items = get_module_items(types, module)
  any(items.custom_types, has_type_name(_, name))
  || any(items.aliases, has_alias_name(_, name))
}

/// Visits a type and every type inside it, at every level.
///
/// Returns each `Named` type, the outer one first: for `Option(List(Int))`
/// that is `Option(List(Int))`, `List(Int)` and `Int`. The parameters and
/// the return of a function type and the elements of a tuple count too.
///
/// ### Tell the size of the public API <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/public_api_size.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_file_finding, create_rule, get_files, get_module_name, get_path,
/// }
/// import dream_quality/types.{
///   type Parameter, type PublicFunction, type PublicTypes, type Type, Named,
///   get_aliases, get_constants, get_custom_types, get_functions, get_modules,
///   get_package_name, get_target, has_module, has_public_type, walk_named_types,
/// }
/// import gleam/int.{to_string}
/// import gleam/list.{filter, filter_map, flat_map, length, map, unique}
/// import gleam/string.{join}
///
/// /// A rule that reads types and tells, on each public module, the size of
/// /// its public API: its functions, types, aliases and constants, and each
/// /// named type that its functions use, at every level.
/// pub fn public_api_size() -> Rule {
///   create_rule(
///     name: "Shop.PublicApiSize",
///     description: "Each public module tells the size of its public API.",
///     check: OnTypes(find_sizes),
///   )
/// }
///
/// /// Such as "shop/cart of shop on erlang, 1 of 2 public modules: 2
/// /// functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int.
/// /// It has the type Cart."
/// pub fn describe_module(types: PublicTypes, module: String) -> String {
///   let functions = get_functions(types, module)
///   module
///   <> " of "
///   <> get_package_name(types)
///   <> " on "
///   <> get_target(types)
///   <> ", 1 of "
///   <> to_string(length(get_modules(types)))
///   <> " public modules: "
///   <> join(
///     [
///       count(length(functions), "function"),
///       count(length(get_custom_types(types, module)), "type"),
///       count(length(get_aliases(types, module)), "alias"),
///       count(length(get_constants(types, module)), "constant"),
///     ],
///     ", ",
///   )
///   <> ". Its functions use "
///   <> join(get_used_names(functions), ", ")
///   <> "."
///   <> describe_cart(types, module)
/// }
///
/// fn find_sizes(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   get_files(files)
///   |> filter(is_public_file(_, types))
///   |> map(create_size_finding(_, types))
/// }
///
/// /// A hidden module, a test and a module with `@internal` are not public.
/// fn is_public_file(file: File, types: PublicTypes) -> Bool {
///   has_module(types, get_module_name(file))
/// }
///
/// fn create_size_finding(file: File, types: PublicTypes) -> Finding {
///   create_file_finding(
///     get_path(file),
///     message: describe_module(types, get_module_name(file)),
///   )
/// }
///
/// fn count(number: Int, word: String) -> String {
///   case number, word {
///     1, _ -> "1 " <> word
///     _, "alias" -> to_string(number) <> " aliases"
///     _, _ -> to_string(number) <> " " <> word <> "s"
///   }
/// }
///
/// fn get_used_names(functions: List(PublicFunction)) -> List(String) {
///   functions
///   |> flat_map(get_function_types)
///   |> flat_map(walk_named_types)
///   |> filter_map(get_type_name)
///   |> unique
/// }
///
/// fn get_function_types(function: PublicFunction) -> List(Type) {
///   [function.return, ..map(function.parameters, get_parameter_type)]
/// }
///
/// fn get_parameter_type(parameter: Parameter) -> Type {
///   parameter.type_
/// }
///
/// fn get_type_name(type_: Type) -> Result(String, Nil) {
///   case type_ {
///     Named(name:, ..) -> Ok(name)
///     _ -> Error(Nil)
///   }
/// }
///
/// fn describe_cart(types: PublicTypes, module: String) -> String {
///   case has_public_type(types, module:, name: "Cart") {
///     True -> " It has the type Cart."
///     False -> ""
///   }
/// }
/// ```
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
///
/// ### Write a rule that reads types <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/typed_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_finding, create_rule, get_files, get_module_name, get_syntax,
///   is_types_check,
/// }
/// import dream_quality/types.{
///   type PublicFunction, type PublicTypes, get_function, is_prelude_type,
/// }
/// import glance.{type Definition, type Function}
/// import gleam/list.{filter, flat_map, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{ends_with}
///
/// /// A rule that reads types: a public function whose name ends in `_total`
/// /// does not return a `Float`. The compiler gives the type that the
/// /// function returns also when the code does not write it.
/// pub fn no_float_total_result() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotalResult",
///     description: "A function that gives a total does not return a Float.",
///     check: OnTypes(find_float_results),
///   )
/// }
///
/// /// True: the command asks the compiler for the types only when such a rule
/// /// is on.
/// pub fn is_float_total_types_check() -> Bool {
///   is_types_check(no_float_total_result())
/// }
///
/// fn find_float_results(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   flat_map(get_files(files), find_in_file(_, types))
/// }
///
/// fn find_in_file(file: File, types: PublicTypes) -> List(Finding) {
///   get_syntax(file).functions
///   |> filter(returns_float_total(_, file:, types:))
///   |> map(create_float_finding(_, file))
/// }
///
/// /// A private function is not in the types, so it is never reported.
/// fn returns_float_total(
///   function: Definition(Function),
///   file file: File,
///   types types: PublicTypes,
/// ) -> Bool {
///   let name = function.definition.name
///   case get_function(types, module: get_module_name(file), name:) {
///     Some(public) -> is_float_total(name, public)
///     None -> False
///   }
/// }
///
/// fn create_float_finding(function: Definition(Function), file: File) -> Finding {
///   create_finding(
///     file,
///     at: function.definition.location,
///     message: function.definition.name
///       <> " returns a Float: give the cents as an Int",
///   )
/// }
///
/// fn is_float_total(name: String, public: PublicFunction) -> Bool {
///   ends_with(name, "_total") && is_prelude_type(public.return, "Float")
/// }
/// ```
pub fn is_prelude_type(type_: Type, name: String) -> Bool {
  case type_ {
    Named(package: "", module: "gleam", name: found, ..) -> found == name
    _ -> False
  }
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
    modules: from_list(map(modules, create_module_entry)),
  )
}

fn create_module_entry(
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

fn has_function_name(function: PublicFunction, name: String) -> Bool {
  function.name == name
}

fn has_type_name(custom_type: PublicType, name: String) -> Bool {
  custom_type.name == name
}

fn has_alias_name(alias: PublicAlias, name: String) -> Bool {
  alias.name == name
}

fn get_module_items(types: PublicTypes, module: String) -> PublicModule {
  get(types.modules, module)
  |> unwrap(PublicModule([], [], [], []))
}
