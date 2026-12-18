//// Rules about the errors of the package that read the types of its
//// public API: an error with a known type is never dropped by a function
//// of `gleam/result` or `gleam/option`, and never turned into text with
//// `string.inspect`. Each rule looks only at a direct call to a public
//// function of the package, because only there the types make the error
//// type certain.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnTypes,
  create_finding, create_rule, get_files, get_module_name, get_syntax,
}
import dream_quality/internal/syntax/calls.{
  type FullCall, type ImportTable, type Target, Target, create_import_table,
  get_argument_at, get_full_calls, get_target,
}
import dream_quality/internal/syntax/names.{
  type Name, walk_bound_names, walk_pattern_names,
}
import dream_quality/internal/syntax/tree.{
  get_children, get_field_item, get_inner_statements, walk_expression,
  walk_module_expressions,
}
import dream_quality/types.{
  type PublicTypes, type Type, Named, Variable as TypeVariable, get_function,
}
import glance.{
  type Clause, type Definition, type Expression, type Function, type Module,
  type Pattern, type Statement, type UsePattern, Assignment, Call, Case, Fn,
  PatternVariable, PatternVariant, Use, Variable,
}
import gleam/list.{
  append, contains, drop, filter, filter_map, first, flat_map, flatten, map,
}
import gleam/option.{to_result}
import gleam/result.{try}

/// A direct call to a public function of the package, with the error type
/// of the Result that it returns.
type TypedCall {
  TypedCall(name: String, error: Type)
}

/// What resolves a call in one module: its imports, its own public
/// functions that no local name hides, and the types of the package.
type Resolver {
  Resolver(
    table: ImportTable,
    module: String,
    local: List(String),
    types: PublicTypes,
  )
}

/// A subject of a case that is a typed call, with its place among the
/// subjects.
type TypedSubject {
  TypedSubject(index: Int, call: TypedCall)
}

/// Makes the rule `Lint.NoDroppedError`: no function of `gleam/result` or
/// `gleam/option` drops an error of a known type that a call to a public
/// function of the package gives.
///
/// Returns the rule. It has no setting. The functions that drop the error
/// are `result.unwrap`, `result.lazy_unwrap`, `result.or`, `result.lazy_or`,
/// `result.replace_error`, `result.is_ok`, `result.is_error` and
/// `option.from_result`. The rule reports one of them when its Result is a
/// direct call, as its first argument or as the step before it in a pipe,
/// to a public function of the package whose error type is neither `Nil`
/// nor a type variable. The types hold only the public API, so a Result in
/// a variable, a call two pipe steps back, and a private or a dependency
/// function get no report. `Lint.NoErrorDiscard`
/// (`dream_quality/rules/code.no_error_discard`) is the rule for a `case`
/// that writes `Error(_)`; this rule is for a function that drops the
/// error.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_dropped_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/errors.{no_dropped_error}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoDroppedError`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_dropped_error())
/// }
/// ```
pub fn no_dropped_error() -> Rule {
  create_rule(
    name: "Lint.NoDroppedError",
    description: "No function of gleam/result or gleam/option drops an error of a known type that a call to a public function of the package gives.",
    check: OnTypes(find: find_dropped_errors),
  )
}

/// Makes the rule `Lint.NoInspectedError`: no error of a known type that a
/// call to a public function of the package gives becomes text through
/// `string.inspect`.
///
/// Returns the rule. It has no setting. The rule reports `string.inspect`
/// of the name that a clause `Error(name) ->` binds, in a `case` on a
/// direct call to a public function of the package whose error type is
/// neither `Nil` nor a type variable. The inspect can be a call, a step of
/// a pipe, or a part of a concatenation in the body of the clause. The rule
/// says nothing about a clause with alternatives, a clause that binds the
/// name again, or an inspect inside an anonymous function. A generic error
/// type gets no report, so a test library can show the values of its
/// users. An error that becomes text at a boundary, such as `main`, gets an
/// exception with its reason, or the rule gets an `exclude`.
/// `Lint.NoErrorDiscard` (`dream_quality/rules/code.no_error_discard`) is
/// the rule for a `case` that writes `Error(_)`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_inspected_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/errors.{no_inspected_error}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoInspectedError`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_inspected_error())
/// }
/// ```
pub fn no_inspected_error() -> Rule {
  create_rule(
    name: "Lint.NoInspectedError",
    description: "No error of a known type that a call to a public function of the package gives becomes text through string.inspect.",
    check: OnTypes(find: find_inspected_errors),
  )
}

fn find_dropped_errors(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_dropped_in_file(_, types))
}

fn find_dropped_in_file(file: File, types: PublicTypes) -> List(Finding) {
  let module = get_syntax(file)
  let resolver = create_resolver(module, file:, types:)
  walk_module_expressions(module)
  |> get_full_calls
  |> filter_map(find_dropped_call(_, file:, resolver:))
}

fn find_dropped_call(
  call: FullCall,
  file file: File,
  resolver resolver: Resolver,
) -> Result(Finding, Nil) {
  use target <- try(get_target(resolver.table, call.function))
  use labels <- try(get_dropping_labels(target))
  use value <- try(get_argument_at(labels:, arguments: call.arguments, index: 0))
  use typed <- try(get_typed_call(value, resolver))
  Ok(create_finding(
    file,
    at: call.at,
    message: typed.name
      <> " returns a Result with the error "
      <> format_error(typed.error)
      <> ", and "
      <> target.name
      <> " drops it: handle the reason or pass it up",
  ))
}

/// The labels of the parameters of each function that drops the error of
/// its first argument.
fn get_dropping_labels(target: Target) -> Result(List(String), Nil) {
  case target.module, target.name {
    "gleam/result", "unwrap" | "gleam/result", "lazy_unwrap" -> Ok(["", "or"])
    "gleam/result", "or" | "gleam/result", "lazy_or" -> Ok(["", ""])
    "gleam/result", "replace_error" -> Ok(["", ""])
    "gleam/result", "is_ok" | "gleam/result", "is_error" -> Ok([""])
    "gleam/option", "from_result" -> Ok([""])
    _, _ -> Error(Nil)
  }
}

fn find_inspected_errors(
  files: Files,
  types types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_inspected_in_file(_, types))
}

fn find_inspected_in_file(file: File, types: PublicTypes) -> List(Finding) {
  let module = get_syntax(file)
  let resolver = create_resolver(module, file:, types:)
  walk_module_expressions(module)
  |> flat_map(find_inspected_in_case(_, file:, resolver:))
}

fn find_inspected_in_case(
  expression: Expression,
  file file: File,
  resolver resolver: Resolver,
) -> List(Finding) {
  case expression {
    Case(subjects:, clauses:, ..) ->
      get_typed_subjects(subjects, resolver:, index: 0)
      |> flat_map(find_in_clauses(_, clauses:, file:, resolver:))
    _ -> []
  }
}

fn get_typed_subjects(
  subjects: List(Expression),
  resolver resolver: Resolver,
  index index: Int,
) -> List(TypedSubject) {
  case subjects {
    [] -> []
    [subject, ..rest] ->
      append(
        get_typed_subject(subject, resolver:, index:),
        get_typed_subjects(rest, resolver:, index: index + 1),
      )
  }
}

fn get_typed_subject(
  subject: Expression,
  resolver resolver: Resolver,
  index index: Int,
) -> List(TypedSubject) {
  case get_typed_call(subject, resolver) {
    Ok(call) -> [TypedSubject(index:, call:)]
    Error(Nil) -> []
  }
}

fn find_in_clauses(
  subject: TypedSubject,
  clauses clauses: List(Clause),
  file file: File,
  resolver resolver: Resolver,
) -> List(Finding) {
  flat_map(clauses, find_in_clause(_, subject:, file:, resolver:))
}

fn find_in_clause(
  clause: Clause,
  subject subject: TypedSubject,
  file file: File,
  resolver resolver: Resolver,
) -> List(Finding) {
  case get_clause_error_name(clause, subject) {
    Ok(name) -> find_inspects(clause.body, name:, subject:, file:, resolver:)
    Error(Nil) -> []
  }
}

/// The name that the clause binds to the error of the subject. A clause
/// with alternatives can bind the name to more than the error, and a body
/// that binds the name again can give inspect another value, so neither
/// has a name.
fn get_clause_error_name(
  clause: Clause,
  subject: TypedSubject,
) -> Result(String, Nil) {
  use patterns <- try(get_only_alternative(clause))
  use pattern <- try(first(drop(patterns, subject.index)))
  use name <- try(get_error_name(pattern))
  use Nil <- try(check_not_bound_again(clause.body, name))
  Ok(name)
}

fn get_only_alternative(clause: Clause) -> Result(List(Pattern), Nil) {
  case clause.patterns {
    [patterns] -> Ok(patterns)
    _ -> Error(Nil)
  }
}

fn get_error_name(pattern: Pattern) -> Result(String, Nil) {
  case pattern {
    PatternVariant(constructor: "Error", arguments: [field], ..) ->
      try(get_field_item(field), get_variable_name)
    _ -> Error(Nil)
  }
}

fn get_variable_name(pattern: Pattern) -> Result(String, Nil) {
  case pattern {
    PatternVariable(name:, ..) -> Ok(name)
    _ -> Error(Nil)
  }
}

fn check_not_bound_again(body: Expression, name: String) -> Result(Nil, Nil) {
  let bound =
    walk_expression(body)
    |> flat_map(get_bound_names)
    |> map(get_name_text)
  case contains(bound, name) {
    True -> Error(Nil)
    False -> Ok(Nil)
  }
}

fn get_bound_names(expression: Expression) -> List(Name) {
  case expression {
    Case(clauses:, ..) -> flat_map(clauses, get_clause_names)
    _ -> flat_map(get_inner_statements(expression), get_statement_names)
  }
}

fn get_clause_names(clause: Clause) -> List(Name) {
  clause.patterns
  |> flatten
  |> flat_map(walk_pattern_names)
}

fn get_statement_names(statement: Statement) -> List(Name) {
  case statement {
    Assignment(pattern:, ..) -> walk_pattern_names(pattern)
    Use(patterns:, ..) -> flat_map(patterns, get_use_names)
    _ -> []
  }
}

fn get_use_names(pattern: UsePattern) -> List(Name) {
  walk_pattern_names(pattern.pattern)
}

fn get_name_text(name: Name) -> String {
  name.text
}

fn find_inspects(
  body: Expression,
  name name: String,
  subject subject: TypedSubject,
  file file: File,
  resolver resolver: Resolver,
) -> List(Finding) {
  walk_outside_functions(body)
  |> get_full_calls
  |> filter(is_inspect_of(_, name:, table: resolver.table))
  |> map(create_inspect_finding(_, call: subject.call, file:))
}

/// The expression and those inside it, but not the inside of an anonymous
/// function, which can run later with other values.
fn walk_outside_functions(expression: Expression) -> List(Expression) {
  case expression {
    Fn(..) -> []
    _ -> [
      expression,
      ..flat_map(get_children(expression), walk_outside_functions)
    ]
  }
}

fn is_inspect_of(
  call: FullCall,
  name name: String,
  table table: ImportTable,
) -> Bool {
  get_target(table, call.function) == Ok(Target("gleam/string", "inspect"))
  && get_inspected_name(call) == Ok(name)
}

fn get_inspected_name(call: FullCall) -> Result(String, Nil) {
  get_argument_at(labels: [""], arguments: call.arguments, index: 0)
  |> try(get_expression_name)
}

fn get_expression_name(expression: Expression) -> Result(String, Nil) {
  case expression {
    Variable(name:, ..) -> Ok(name)
    _ -> Error(Nil)
  }
}

fn create_inspect_finding(
  inspect: FullCall,
  call call: TypedCall,
  file file: File,
) -> Finding {
  create_finding(
    file,
    at: inspect.at,
    message: call.name
      <> " returns a Result with the error "
      <> format_error(call.error)
      <> ", and inspect turns it into text: handle each case of "
      <> format_error(call.error)
      <> ", or pass it up",
  )
}

fn create_resolver(
  module: Module,
  file file: File,
  types types: PublicTypes,
) -> Resolver {
  let bound = walk_bound_names(module)
  let hidden = map(bound, get_name_text)
  Resolver(
    table: create_import_table(module, bound),
    module: get_module_name(file),
    local: module.functions
      |> map(get_definition_name)
      |> filter(is_not_hidden(_, hidden)),
    types:,
  )
}

fn get_definition_name(definition: Definition(Function)) -> String {
  definition.definition.name
}

fn is_not_hidden(name: String, hidden: List(String)) -> Bool {
  !contains(hidden, name)
}

/// The call when it is a direct call to a public function of the package
/// whose Result has an error of a known type.
fn get_typed_call(
  expression: Expression,
  resolver: Resolver,
) -> Result(TypedCall, Nil) {
  case expression {
    Call(function:, ..) -> get_typed_function(function, resolver)
    _ -> Error(Nil)
  }
}

fn get_typed_function(
  function: Expression,
  resolver: Resolver,
) -> Result(TypedCall, Nil) {
  use target <- try(get_call_target(function, resolver))
  use public <- try(to_result(
    get_function(resolver.types, module: target.module, name: target.name),
    Nil,
  ))
  use error <- try(get_known_error(public.return))
  Ok(TypedCall(name: target.name, error:))
}

/// An imported function, or a function of the module itself.
fn get_call_target(
  function: Expression,
  resolver: Resolver,
) -> Result(Target, Nil) {
  case get_target(resolver.table, function), function {
    Ok(target), _ -> Ok(target)
    Error(Nil), Variable(name:, ..) -> get_local_target(name, resolver)
    Error(Nil), _ -> Error(Nil)
  }
}

fn get_local_target(name: String, resolver: Resolver) -> Result(Target, Nil) {
  case contains(resolver.local, name) {
    True -> Ok(Target(module: resolver.module, name:))
    False -> Error(Nil)
  }
}

fn get_known_error(return: Type) -> Result(Type, Nil) {
  case return {
    Named(module: "gleam", name: "Result", parameters: [_, error], ..) ->
      check_known(error)
    _ -> Error(Nil)
  }
}

fn check_known(error: Type) -> Result(Type, Nil) {
  case error {
    TypeVariable(..) -> Error(Nil)
    Named(module: "gleam", name: "Nil", ..) -> Error(Nil)
    _ -> Ok(error)
  }
}

fn format_error(error: Type) -> String {
  case error {
    Named(name:, ..) -> name
    _ -> "of a tuple or function type"
  }
}
