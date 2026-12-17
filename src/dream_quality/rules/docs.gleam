//// Optional rules about doc comments: each module has a `////` comment,
//// and each public function, type, constructor and constant in `src` has a
//// `///` comment. No rule is on until a team adds it to its standards.
////
//// A module under `<package>/internal/` is hidden, so its public items need
//// no doc comment. Gleam hides those modules when `gleam.toml` has no
//// `internal_modules` line.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  Source, create_finding, create_line_finding, create_rule, get_files, get_kind,
  get_module_name, get_source, get_syntax,
}
import dream_quality/internal/syntax/comments.{
  type Tokens, create_tokens, get_constructor_docs, get_definition_spans,
  get_doc_comment, has_module_comment,
}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Module,
  type Span, type TypeAlias, Public,
}
import gleam/list.{append, filter, filter_map, flat_map, map}
import gleam/string

/// Makes the rule `Docs.ModuleDoc`: each module in `src` has a `////`
/// comment.
///
/// Returns the rule. It has no setting. It checks every module in `src`,
/// also a hidden one.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/module_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{module_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ModuleDoc`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(module_doc())
/// }
/// ```
pub fn module_doc() -> Rule {
  create_rule(
    name: "Docs.ModuleDoc",
    description: "Each module in src has a //// comment.",
    check: OnModules(find_modules_without_doc),
  )
}

fn find_modules_without_doc(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  files
  |> get_files
  |> filter(is_source)
  |> filter_map(find_module_without_doc)
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

fn find_module_without_doc(file: File) -> Result(Finding, Nil) {
  case has_module_comment(create_tokens(get_source(file))) {
    True -> Error(Nil)
    False ->
      Ok(create_line_finding(
        file,
        line: 1,
        message: "this module has no //// comment: add one that says what the module is for",
      ))
  }
}

/// Makes the rule `Docs.FunctionDoc`: each public function in `src` has a
/// doc comment.
///
/// Returns the rule. It has no setting. It skips the modules under
/// `<package>/internal/`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/function_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{function_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.FunctionDoc`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(function_doc())
/// }
/// ```
pub fn function_doc() -> Rule {
  create_rule(
    name: "Docs.FunctionDoc",
    description: "Each public function in src has a doc comment.",
    check: OnModules(find_functions_without_doc),
  )
}

fn find_functions_without_doc(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_public_files(files), find_functions_without_doc_in_file)
}

/// The files of `src` outside `<package>/internal/`.
fn get_public_files(files: Files) -> List(File) {
  files
  |> get_files
  |> filter(is_source)
  |> filter(is_public_module)
}

fn is_public_module(file: File) -> Bool {
  case string.split(get_module_name(file), "/") {
    [_, "internal", ..] -> False
    _ -> True
  }
}

/// A file with its tokens and the spans of its definitions, read once for
/// the search of doc comments.
type DocFile {
  DocFile(file: File, module: Module, tokens: Tokens, spans: List(Span))
}

fn create_doc_file(file: File) -> DocFile {
  let module = get_syntax(file)
  DocFile(
    file:,
    module:,
    tokens: create_tokens(get_source(file)),
    spans: get_definition_spans(module),
  )
}

fn find_functions_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  doc_file.module.functions
  |> filter(is_public_function)
  |> filter_map(find_function_without_doc(doc_file, _))
}

fn is_public_function(definition: Definition(Function)) -> Bool {
  definition.definition.publicity == Public
}

fn find_function_without_doc(
  doc_file: DocFile,
  definition: Definition(Function),
) -> Result(Finding, Nil) {
  let function = definition.definition
  find_missing_doc(
    doc_file,
    function.location,
    "the public function "
      <> function.name
      <> " has no doc comment: add one that says what it does and what it returns",
  )
}

fn find_missing_doc(
  doc_file: DocFile,
  span: Span,
  message message: String,
) -> Result(Finding, Nil) {
  case get_doc_comment(doc_file.tokens, spans: doc_file.spans, span:) {
    Ok(_) -> Error(Nil)
    Error(Nil) -> Ok(create_finding(doc_file.file, at: span, message:))
  }
}

/// Makes the rule `Docs.TypeDoc`: each public type and type alias in `src`
/// has a doc comment.
///
/// Returns the rule. It has no setting. It skips the modules under
/// `<package>/internal/`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/type_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{type_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.TypeDoc`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(type_doc())
/// }
/// ```
pub fn type_doc() -> Rule {
  create_rule(
    name: "Docs.TypeDoc",
    description: "Each public type in src has a doc comment.",
    check: OnModules(find_types_without_doc),
  )
}

fn find_types_without_doc(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_public_files(files), find_types_without_doc_in_file)
}

fn find_types_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  append(
    doc_file.module.custom_types
      |> filter(is_public_custom_type)
      |> filter_map(find_custom_type_without_doc(doc_file, _)),
    doc_file.module.type_aliases
      |> filter(is_public_type_alias)
      |> filter_map(find_type_alias_without_doc(doc_file, _)),
  )
}

fn is_public_custom_type(definition: Definition(CustomType)) -> Bool {
  definition.definition.publicity == Public
}

fn is_public_type_alias(definition: Definition(TypeAlias)) -> Bool {
  definition.definition.publicity == Public
}

fn find_custom_type_without_doc(
  doc_file: DocFile,
  definition: Definition(CustomType),
) -> Result(Finding, Nil) {
  let custom_type = definition.definition
  find_missing_doc(
    doc_file,
    custom_type.location,
    format_type_message(custom_type.name),
  )
}

fn find_type_alias_without_doc(
  doc_file: DocFile,
  definition: Definition(TypeAlias),
) -> Result(Finding, Nil) {
  let alias = definition.definition
  find_missing_doc(doc_file, alias.location, format_type_message(alias.name))
}

fn format_type_message(name: String) -> String {
  "the public type "
  <> name
  <> " has no doc comment: add one that says what it holds"
}

/// Makes the rule `Docs.ConstructorDoc`: each constructor of a public type
/// in `src` has a doc comment.
///
/// Returns the rule. It has no setting. Nobody outside the module sees the
/// constructors of an opaque type, so the rule skips it. It skips the
/// modules under `<package>/internal/`. A doc comment on a field does not
/// count for the constructor.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/constructor_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{constructor_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ConstructorDoc`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(constructor_doc())
/// }
/// ```
pub fn constructor_doc() -> Rule {
  create_rule(
    name: "Docs.ConstructorDoc",
    description: "Each constructor of a public type in src has a doc comment.",
    check: OnModules(find_constructors_without_doc),
  )
}

fn find_constructors_without_doc(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_public_files(files), find_constructors_without_doc_in_file)
}

fn find_constructors_without_doc_in_file(file: File) -> List(Finding) {
  let tokens = create_tokens(get_source(file))
  get_syntax(file).custom_types
  |> filter(has_public_constructors)
  |> flat_map(find_constructors_without_doc_in_type(file, _, tokens))
}

fn has_public_constructors(definition: Definition(CustomType)) -> Bool {
  definition.definition.publicity == Public && !definition.definition.opaque_
}

fn find_constructors_without_doc_in_type(
  file: File,
  definition: Definition(CustomType),
  tokens tokens: Tokens,
) -> List(Finding) {
  let span = definition.definition.location
  get_constructor_docs(tokens, span)
  |> filter(is_without_doc)
  |> map(create_constructor_finding(file, span, _))
}

fn is_without_doc(constructor: #(String, Bool)) -> Bool {
  !constructor.1
}

fn create_constructor_finding(
  file: File,
  span: Span,
  constructor constructor: #(String, Bool),
) -> Finding {
  create_finding(
    file,
    at: span,
    message: "the constructor "
      <> constructor.0
      <> " has no doc comment: add one that says when it is used",
  )
}

/// Makes the rule `Docs.ConstantDoc`: each public constant in `src` has a
/// doc comment.
///
/// Returns the rule. It has no setting. It skips the modules under
/// `<package>/internal/`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/constant_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{constant_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ConstantDoc`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(constant_doc())
/// }
/// ```
pub fn constant_doc() -> Rule {
  create_rule(
    name: "Docs.ConstantDoc",
    description: "Each public constant in src has a doc comment.",
    check: OnModules(find_constants_without_doc),
  )
}

fn find_constants_without_doc(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_public_files(files), find_constants_without_doc_in_file)
}

fn find_constants_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  doc_file.module.constants
  |> filter(is_public_constant)
  |> filter_map(find_constant_without_doc(doc_file, _))
}

fn is_public_constant(definition: Definition(Constant)) -> Bool {
  definition.definition.publicity == Public
}

fn find_constant_without_doc(
  doc_file: DocFile,
  definition: Definition(Constant),
) -> Result(Finding, Nil) {
  let constant = definition.definition
  find_missing_doc(
    doc_file,
    constant.location,
    "the public constant "
      <> constant.name
      <> " has no doc comment: add one that says what it is",
  )
}

/// Makes the rule `Docs.FunctionExample`: the doc comment of each public
/// function in `src` has a block of Gleam code.
///
/// Returns the rule. It has no setting. A function with no doc comment also
/// has no example, so this rule reports it too. It skips the modules under
/// `<package>/internal/`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/function_example.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{function_example}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.FunctionExample`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(function_example())
/// }
/// ```
pub fn function_example() -> Rule {
  create_rule(
    name: "Docs.FunctionExample",
    description: "The doc comment of each public function in src has a Gleam example.",
    check: OnModules(find_functions_without_example),
  )
}

fn find_functions_without_example(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_public_files(files), find_functions_without_example_in_file)
}

fn find_functions_without_example_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  doc_file.module.functions
  |> filter(is_public_function)
  |> filter(is_without_example(doc_file, _))
  |> map(create_example_finding(file, _))
}

fn is_without_example(
  doc_file: DocFile,
  definition: Definition(Function),
) -> Bool {
  case
    get_doc_comment(
      doc_file.tokens,
      spans: doc_file.spans,
      span: definition.definition.location,
    )
  {
    Ok(text) -> !string.contains(text, "```gleam")
    Error(Nil) -> True
  }
}

fn create_example_finding(
  file: File,
  definition: Definition(Function),
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "the doc comment of "
      <> definition.definition.name
      <> " has no Gleam example: add one with its imports",
  )
}
