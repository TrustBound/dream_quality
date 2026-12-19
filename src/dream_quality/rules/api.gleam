//// Optional rules about the public API, which read its types from the
//// compiler with the check `OnTypes`: a public function that returns a
//// function, a `Result` with a `String` or a `Nil` error, a hidden type in
//// a public signature, and an error type that never reaches the shared
//// error type of a team. They see only the public API, so they find
//// nothing in private functions, items with `@internal`, hidden modules
//// and tests. No rule is on until a team adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings,
  type TextsSetting, OnTypes, create_finding, create_rule, create_texts_setting,
  get_files, get_module_name, get_syntax, get_texts, set_texts,
}
import dream_quality/internal/types/definitions.{
  find_alias_span, find_constant_span, find_custom_type_span, find_function_span,
}
import dream_quality/types.{
  type Constructor, type Parameter, type PublicAlias, type PublicConstant,
  type PublicFunction, type PublicType, type PublicTypes, type Type, Function,
  Named, Tuple, Variable, get_aliases, get_constants, get_custom_types,
  get_functions, get_modules, get_package_name, get_target, has_module,
  has_public_type, is_prelude_type,
}
import glance.{type Span}
import gleam/int.{to_string}
import gleam/list.{
  any, contains, filter, filter_map, flat_map, flatten, map, unique,
}
import gleam/option.{None, Some}
import gleam/result.{map as map_result}
import gleam/string.{join}

/// One item of the public API with a problem: the kind and the name that
/// find its place, and the message.
type ItemProblem {
  ItemProblem(kind: ItemKind, name: String, message: String)
}

/// The kinds of item that have a place in the syntax tree.
type ItemKind {
  FunctionItem
  CustomTypeItem
  AliasItem
  ConstantItem
}

/// The item, and the names of the hidden types that it shows.
type Hidden {
  Hidden(kind: ItemKind, name: String, what: String, hidden: List(String))
}

/// A named type inside a type, with its package.
type NamedPart {
  NamedPart(package: String, module: String, name: String)
}

/// Makes the rule `Api.NoFunctionResult`: a public function returns a
/// value, not a function.
///
/// Returns the rule. It has no setting. It reads the type that the function
/// returns from the compiler, so it also sees a type that nobody wrote and
/// a type alias of a function type. A function inside another type, such as
/// `Result(fn() -> Int, Nil)`, is not reported.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_function_result.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/api.{no_function_result}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Api.NoFunctionResult`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_function_result())
/// }
/// ```
pub fn no_function_result() -> Rule {
  create_rule(
    name: "Api.NoFunctionResult",
    description: "A public function returns a value, not a function.",
    check: OnTypes(find_function_results),
  )
}

/// Makes the rule `Api.NoTextError`: a public function that returns a
/// `Result` has an error type that is not `String`.
///
/// Returns the rule. It has no setting. Only the `String` of the prelude
/// counts: a type of a module with the name `String` is not reported.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_text_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/api.{no_text_error}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Api.NoTextError`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_text_error())
/// }
/// ```
pub fn no_text_error() -> Rule {
  create_rule(
    name: "Api.NoTextError",
    description: "A public Result has an error type, not String.",
    check: OnTypes(find_text_errors),
  )
}

/// Makes the rule `Api.NoNilError`: a public function that returns a
/// `Result` has an error type that is not `Nil`.
///
/// Returns the rule. It has no setting. Only the `Nil` of the prelude
/// counts.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_nil_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/api.{no_nil_error}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Api.NoNilError`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_nil_error())
/// }
/// ```
pub fn no_nil_error() -> Rule {
  create_rule(
    name: "Api.NoNilError",
    description: "A public Result has an error type, not Nil.",
    check: OnTypes(find_nil_errors),
  )
}

/// Makes the rule `Api.NoHiddenType`: a public function, constant, type
/// alias or field of a public constructor names only types that a user can
/// import.
///
/// Returns the rule. It has no setting. A type of the package is hidden
/// when the public API does not have it: it is in a hidden module, as the
/// `internal_modules` of `gleam.toml` says, or it has `@internal`. A hidden
/// type of another package is not reported. An opaque type shows no
/// constructors, so its fields are not checked.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_hidden_type.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/api.{no_hidden_type}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Api.NoHiddenType`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_hidden_type())
/// }
/// ```
pub fn no_hidden_type() -> Rule {
  create_rule(
    name: "Api.NoHiddenType",
    description: "A public signature names only types that a user can import.",
    check: OnTypes(find_hidden_types),
  )
}

/// Makes the rule `Api.SharedError`: when a public function of the package
/// returns a `Result` with an error type of the package, a public function
/// of the package gives the shared error type of the team, `module.name`,
/// such as `dream_errors.Error`.
///
/// Returns the rule. `packages` names the packages that must share the
/// error type. When it is not empty, the rule finds nothing in another
/// package, so an app can keep its own errors. A public function gives the
/// shared type when its return type has it anywhere, as in
/// `fn(StoreError) -> Error(StoreError)` or
/// `Result(Int, Error(StoreError))`. Whether each case maps to the right
/// constructor is for a reader.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/shared_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/api.{shared_error}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team whose packages map their errors to
/// /// `dream_errors.Error`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     shared_error(module: "dream_errors", name: "Error", packages: [
///       "shop",
///       "shop_store",
///     ]),
///   )
/// }
/// ```
pub fn shared_error(
  module module: String,
  name name: String,
  packages packages: List(String),
) -> Rule {
  create_rule(
    name: "Api.SharedError",
    description: "Each error type of a package reaches the shared error type.",
    check: OnTypes(find_unshared_errors),
  )
  |> set_texts(shared_type_setting(), [module <> "." <> name])
  |> set_texts(packages_setting(), packages)
}

fn shared_type_setting() -> TextsSetting {
  create_texts_setting(
    name: "shared_type",
    description: "The shared error type, as module.Name.",
    default: [],
  )
}

fn packages_setting() -> TextsSetting {
  create_texts_setting(
    name: "packages",
    description: "The packages that must share it. Empty means each package.",
    default: [],
  )
}

// --- Api.NoFunctionResult ---------------------------------------------------

fn find_function_results(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  find_in_functions(
    files,
    types:,
    get_problem: get_function_result_problem,
    shared: [],
  )
}

fn get_function_result_problem(
  function: PublicFunction,
  types _types: PublicTypes,
  shared _shared: List(String),
) -> Result(ItemProblem, Nil) {
  case function.return {
    Function(..) ->
      Ok(ItemProblem(
        FunctionItem,
        function.name,
        function.name
          <> " returns a function: return a value, and take what the function needs as parameters",
      ))
    _ -> Error(Nil)
  }
}

// --- Api.NoTextError and Api.NoNilError -------------------------------------

fn find_text_errors(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  find_in_functions(
    files,
    types:,
    get_problem: get_text_error_problem,
    shared: [],
  )
}

fn get_text_error_problem(
  function: PublicFunction,
  types _types: PublicTypes,
  shared _shared: List(String),
) -> Result(ItemProblem, Nil) {
  get_prelude_error_problem(
    function,
    name: "String",
    advice: "give the error a type with one constructor for each case",
  )
}

fn find_nil_errors(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  find_in_functions(
    files,
    types:,
    get_problem: get_nil_error_problem,
    shared: [],
  )
}

fn get_nil_error_problem(
  function: PublicFunction,
  types _types: PublicTypes,
  shared _shared: List(String),
) -> Result(ItemProblem, Nil) {
  get_prelude_error_problem(
    function,
    name: "Nil",
    advice: "give an Option when nothing is found, or an error type",
  )
}

/// A problem when the function returns a `Result` whose error is the type
/// of the prelude with this name.
fn get_prelude_error_problem(
  function: PublicFunction,
  name name: String,
  advice advice: String,
) -> Result(ItemProblem, Nil) {
  case get_error_type(function.return) |> map_result(is_prelude_type(_, name)) {
    Ok(True) ->
      Ok(ItemProblem(
        FunctionItem,
        function.name,
        function.name
          <> " returns a Result with a "
          <> name
          <> " error: "
          <> advice,
      ))
    Ok(False) | Error(Nil) -> Error(Nil)
  }
}

/// The error type of a `Result` of the prelude.
fn get_error_type(type_: Type) -> Result(Type, Nil) {
  case type_ {
    Named(package: "", module: "gleam", name: "Result", parameters: [_, error]) ->
      Ok(error)
    _ -> Error(Nil)
  }
}

// --- Api.NoHiddenType -------------------------------------------------------

fn find_hidden_types(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_hidden_types_in_file(_, types))
}

fn find_hidden_types_in_file(file: File, types: PublicTypes) -> List(Finding) {
  let module = get_module_name(file)
  case has_module(types, module) {
    True ->
      [
        map(get_functions(types, module), get_function_hidden_problem(_, types)),
        map(get_constants(types, module), get_constant_hidden_problem(_, types)),
        map(get_aliases(types, module), get_alias_hidden_problem(_, types)),
        flat_map(get_custom_types(types, module), get_fields_hidden_problems(
          _,
          types,
        )),
      ]
      |> flatten
      |> filter_map(create_hidden_problem)
      |> filter_map(create_item_finding(file, _, types:))
    False -> []
  }
}

fn get_function_hidden_problem(
  function: PublicFunction,
  types: PublicTypes,
) -> Hidden {
  Hidden(
    FunctionItem,
    function.name,
    function.name,
    get_hidden_names(
      [function.return, ..map(function.parameters, get_parameter_type)],
      types,
    ),
  )
}

fn get_constant_hidden_problem(
  constant: PublicConstant,
  types: PublicTypes,
) -> Hidden {
  Hidden(
    ConstantItem,
    constant.name,
    constant.name,
    get_hidden_names([constant.type_], types),
  )
}

fn get_alias_hidden_problem(alias: PublicAlias, types: PublicTypes) -> Hidden {
  Hidden(
    AliasItem,
    alias.name,
    "the type alias " <> alias.name,
    get_hidden_names([alias.type_], types),
  )
}

/// One item for each field of each public constructor. The field has no
/// place of its own in the syntax tree, so the problem is at the type.
fn get_fields_hidden_problems(
  custom_type: PublicType,
  types: PublicTypes,
) -> List(Hidden) {
  flat_map(custom_type.constructors, get_constructor_hidden_problems(
    _,
    type_name: custom_type.name,
    types:,
  ))
}

fn get_constructor_hidden_problems(
  constructor: Constructor,
  type_name type_name: String,
  types types: PublicTypes,
) -> List(Hidden) {
  create_field_hiddens(
    constructor.fields,
    place: 1,
    constructor: constructor.name,
    type_name:,
    types:,
  )
}

fn create_field_hiddens(
  fields: List(Parameter),
  place place: Int,
  constructor constructor: String,
  type_name type_name: String,
  types types: PublicTypes,
) -> List(Hidden) {
  case fields {
    [] -> []
    [field, ..rest] -> [
      Hidden(
        CustomTypeItem,
        type_name,
        "the field "
          <> format_field_name(field, place)
          <> " of the constructor "
          <> constructor,
        get_hidden_names([field.type_], types),
      ),
      ..create_field_hiddens(
        rest,
        place: place + 1,
        constructor:,
        type_name:,
        types:,
      )
    ]
  }
}

/// A field with a label is named by it, a field without one by its place,
/// counted from 1.
fn format_field_name(field: Parameter, place: Int) -> String {
  case field.label {
    Some(label) -> label
    None -> to_string(place)
  }
}

fn get_parameter_type(parameter: Parameter) -> Type {
  parameter.type_
}

fn create_hidden_problem(hidden: Hidden) -> Result(ItemProblem, Nil) {
  case hidden.hidden {
    [] -> Error(Nil)
    names ->
      Ok(ItemProblem(
        hidden.kind,
        hidden.name,
        hidden.what
          <> " shows the hidden type "
          <> join(names, ", ")
          <> ": declare the type in a public module, or keep the item out of the public API",
      ))
  }
}

/// The types of the package in the types that the public API does not
/// have, each one time, as `module.Name`.
fn get_hidden_names(all: List(Type), types: PublicTypes) -> List(String) {
  all
  |> flat_map(get_named_parts)
  |> filter(is_hidden(_, types))
  |> map(format_named_part)
  |> unique
}

/// Each named type inside a type, the type itself first.
fn get_named_parts(type_: Type) -> List(NamedPart) {
  case type_ {
    Named(package:, module:, name:, parameters:) -> [
      NamedPart(package:, module:, name:),
      ..flat_map(parameters, get_named_parts)
    ]
    Function(parameters:, return:) ->
      flat_map([return, ..parameters], get_named_parts)
    Tuple(elements:) -> flat_map(elements, get_named_parts)
    Variable(..) -> []
  }
}

fn is_hidden(part: NamedPart, types: PublicTypes) -> Bool {
  part.package == get_package_name(types)
  && !has_public_type(types, module: part.module, name: part.name)
}

fn format_named_part(part: NamedPart) -> String {
  part.module <> "." <> part.name
}

fn find_unshared_errors(
  files: Files,
  types types: PublicTypes,
  settings settings: Settings,
) -> List(Finding) {
  let shared = get_texts(settings, shared_type_setting())
  let packages = get_texts(settings, packages_setting())
  case is_unshared(types, packages:, shared:) {
    True ->
      find_in_functions(
        files,
        types:,
        get_problem: get_own_error_problem,
        shared:,
      )
    False -> []
  }
}

fn is_sharing_package(types: PublicTypes, packages: List(String)) -> Bool {
  packages == [] || contains(packages, get_package_name(types))
}

/// A public function of the package has the shared type in its return type.
fn has_shared_return(types: PublicTypes, shared: List(String)) -> Bool {
  types
  |> get_modules
  |> flat_map(get_functions(types, _))
  |> any(is_shared_return(_, shared))
}

fn is_shared_return(function: PublicFunction, shared: List(String)) -> Bool {
  function.return
  |> get_named_parts
  |> map(format_named_part)
  |> any(contains(shared, _))
}

fn get_own_error_problem(
  function: PublicFunction,
  types types: PublicTypes,
  shared shared: List(String),
) -> Result(ItemProblem, Nil) {
  let own = get_package_name(types)
  case get_error_type(function.return) {
    Ok(Named(package:, module:, name:, ..)) if package == own ->
      Ok(ItemProblem(
        FunctionItem,
        function.name,
        function.name
          <> " returns the error type "
          <> module
          <> "."
          <> name
          <> ", and no public function of the package gives "
          <> join(shared, ", ")
          <> ": add a public function that maps the error to it",
      ))
    Ok(_other) | Error(Nil) -> Error(Nil)
  }
}

// --- Places -----------------------------------------------------------------

/// The problems of the public functions of each file that the public API
/// has.
fn find_in_functions(
  files: Files,
  types types: PublicTypes,
  get_problem get_problem: fn(PublicFunction, PublicTypes, List(String)) ->
    Result(ItemProblem, Nil),
  shared shared: List(String),
) -> List(Finding) {
  flat_map(get_files(files), find_in_file_functions(
    _,
    types,
    get_problem,
    shared,
  ))
}

fn find_in_file_functions(
  file: File,
  types types: PublicTypes,
  get_problem get_problem: fn(PublicFunction, PublicTypes, List(String)) ->
    Result(ItemProblem, Nil),
  shared shared: List(String),
) -> List(Finding) {
  get_functions(types, get_module_name(file))
  |> filter_map(get_problem(_, types, shared))
  |> filter_map(create_item_finding(file, _, types:))
}

/// A finding at the definition of the item. An item with no definition in
/// the file, such as one of a file of the same module name under `test`,
/// gives none.
fn create_item_finding(
  file: File,
  problem: ItemProblem,
  types types: PublicTypes,
) -> Result(Finding, Nil) {
  find_item_span(file, problem, target: get_target(types))
  |> map_result(create_finding(file, at: _, message: problem.message))
}

/// Whether the package shares the error type, and the public API does not
/// give it.
fn is_unshared(
  types: PublicTypes,
  packages packages: List(String),
  shared shared: List(String),
) -> Bool {
  is_sharing_package(types, packages) && !has_shared_return(types, shared)
}

fn find_item_span(
  file: File,
  problem: ItemProblem,
  target target: String,
) -> Result(Span, Nil) {
  case problem.kind {
    FunctionItem ->
      find_function_span(get_syntax(file), name: problem.name, target:)
    CustomTypeItem ->
      find_custom_type_span(get_syntax(file), name: problem.name, target:)
    AliasItem -> find_alias_span(get_syntax(file), name: problem.name, target:)
    ConstantItem ->
      find_constant_span(get_syntax(file), name: problem.name, target:)
  }
}
