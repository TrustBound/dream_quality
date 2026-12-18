//// Who a call calls, from the imports of the module, and which argument of
//// a call fills which parameter.

import dream_quality/internal/syntax/names.{type Name, get_assignment_text}
import glance.{
  type Attribute, type Definition, type Expression, type Field, type Function,
  type Import, type Module, type Span, type UnqualifiedImport, BinaryOperator,
  Call, FieldAccess, FnCapture, LabelledField, Pipe, ShorthandField, String,
  UnlabelledField, Variable,
}
import gleam/list.{
  any, contains, count, drop, filter, filter_map, find_map, first, flat_map,
  flatten, key_find, length, map, take,
}
import gleam/option.{None, Some}
import gleam/result.{try}
import gleam/string.{split_once}

/// A function of a module: `gleam/list` and `map`, or for an external
/// function the module and the function that it names.
pub type Target {
  Target(module: String, name: String)
}

/// The modules and the names that the imports of one module give.
pub opaque type ImportTable {
  ImportTable(modules: List(#(String, String)), values: List(#(String, Target)))
}

/// A place where code calls a function: the expression in the place of the
/// function, and the place of the call.
pub type CallSite {
  CallSite(function: Expression, at: Span)
}

/// A call with every argument that it gets, also the value that a pipe
/// gives it.
pub type FullCall {
  FullCall(function: Expression, arguments: List(Field(Expression)), at: Span)
}

/// The table of the imports of a module. A module name or an imported
/// value that a local name hides is not in it, so a call through it gets
/// no target.
pub fn create_import_table(
  module: Module,
  local_names: List(Name),
) -> ImportTable {
  let hidden = map(local_names, get_name_text)
  ImportTable(
    modules: module.imports
      |> map(get_module_alias)
      |> filter(is_visible_alias(_, hidden)),
    values: module.imports
      |> flat_map(get_imported_values)
      |> filter(is_visible_value(_, hidden)),
  )
}

/// The last part of a module name: `list` for `gleam/list`.
pub fn get_last_segment(name: String) -> String {
  case split_once(name, "/") {
    Ok(#(_, rest)) -> get_last_segment(rest)
    Error(Nil) -> name
  }
}

/// The function that an expression in the place of a function names: a
/// value imported by name, or a value through the name of its module.
pub fn get_target(
  table: ImportTable,
  function: Expression,
) -> Result(Target, Nil) {
  case function {
    Variable(name:, ..) -> key_find(table.values, name)
    FieldAccess(container: Variable(name: alias, ..), label:, ..) ->
      key_find(table.modules, alias)
      |> result.map(create_target(_, label))
    _ -> Error(Nil)
  }
}

/// The call that an expression makes itself: `f(x)`, and the step `|> f`
/// of a pipe. A capture such as `f(_, x)` makes no call until a pipe gives
/// it a value.
pub fn get_call_site(expression: Expression) -> Result(CallSite, Nil) {
  case expression {
    Call(location:, function:, ..) -> Ok(CallSite(function:, at: location))
    BinaryOperator(name: Pipe, right:, location:, ..) ->
      get_pipe_step_function(right)
      |> result.map(CallSite(function: _, at: location))
    _ -> Error(Nil)
  }
}

/// The module and the function that an external function names for Erlang
/// or JavaScript, such as `persistent_term` and `put`.
pub fn get_external_targets(definition: Definition(Function)) -> List(Target) {
  filter_map(definition.attributes, get_external_target)
}

/// Whether the function is external, with no Gleam body.
pub fn is_external(definition: Definition(Function)) -> Bool {
  any(definition.attributes, is_external_attribute)
}

/// Whether the definition has the attribute `@internal`. Gleam leaves such
/// an item out of the docs, so it is no public item.
pub fn has_internal_attribute(definition: Definition(item)) -> Bool {
  any(definition.attributes, is_internal_attribute)
}

/// Whether no other function of the module has the name of this one. Two
/// definitions with one name, each for its own `@target`, share each call,
/// so a rule that reads the calls of a function skips them.
pub fn is_only_definition(
  definition: Definition(Function),
  functions: List(Definition(Function)),
) -> Bool {
  count(functions, has_function_name(_, definition.definition.name)) == 1
}

/// The argument of a call that fills the parameter at `index`, from the
/// labels of the parameters. A labelled argument fills the parameter with
/// its label, and the other arguments fill the other parameters in their
/// order. A shorthand argument `label:` gives the variable with that name.
pub fn get_argument_at(
  labels labels: List(String),
  arguments arguments: List(Field(Expression)),
  index index: Int,
) -> Result(Expression, Nil) {
  use label <- try(get_at(labels, index))
  case find_map(arguments, get_item_with_label(_, label)) {
    Ok(item) -> Ok(item)
    Error(Nil) -> get_unlabelled_argument(labels, arguments, index)
  }
}

/// The calls among the expressions, each one time with all its arguments:
/// `x |> f(y)` is the call `f(x, y)`.
pub fn get_full_calls(expressions: List(Expression)) -> List(FullCall) {
  let piped = filter_map(expressions, get_piped_call_span)
  filter_map(expressions, get_full_call(_, piped))
}

/// Whether the list has the function, or for a Gleam function its module.
pub fn is_listed(
  target: Target,
  entries: List(String),
  separator separator: String,
) -> Bool {
  contains(entries, target.module <> separator <> target.name)
  || is_module_listed(target, entries, separator:)
}

pub fn get_module_alias(definition: Definition(Import)) -> #(String, String) {
  let import_ = definition.definition
  case import_.alias {
    Some(alias) -> #(get_assignment_text(alias), import_.module)
    None -> #(get_last_segment(import_.module), import_.module)
  }
}

pub fn is_external_attribute(attribute: Attribute) -> Bool {
  attribute.name == "external"
}

pub fn has_function_name(
  definition: Definition(Function),
  name: String,
) -> Bool {
  definition.definition.name == name
}

/// A whole module on the list counts for each of its functions, when the
/// separator is a dot.
fn is_module_listed(
  target: Target,
  entries: List(String),
  separator separator: String,
) -> Bool {
  separator == "." && contains(entries, target.module)
}

fn get_name_text(name: Name) -> String {
  name.text
}

fn is_visible_alias(alias: #(String, String), hidden: List(String)) -> Bool {
  !contains(hidden, alias.0)
}

fn is_visible_value(value: #(String, Target), hidden: List(String)) -> Bool {
  !contains(hidden, value.0)
}

fn get_imported_values(
  definition: Definition(Import),
) -> List(#(String, Target)) {
  let import_ = definition.definition
  map(import_.unqualified_values, get_imported_value(_, import_.module))
}

fn get_imported_value(
  value: UnqualifiedImport,
  module: String,
) -> #(String, Target) {
  let target = Target(module:, name: value.name)
  case value.alias {
    Some(alias) -> #(alias, target)
    None -> #(value.name, target)
  }
}

fn create_target(module: String, name: String) -> Target {
  Target(module:, name:)
}

fn get_pipe_step_function(step: Expression) -> Result(Expression, Nil) {
  case step {
    Variable(..) | FieldAccess(..) -> Ok(step)
    FnCapture(function:, ..) -> Ok(function)
    _ -> Error(Nil)
  }
}

fn get_external_target(attribute: Attribute) -> Result(Target, Nil) {
  case attribute.name, attribute.arguments {
    "external", [_, String(value: module, ..), String(value: name, ..)] ->
      Ok(Target(module:, name:))
    _, _ -> Error(Nil)
  }
}

fn is_internal_attribute(attribute: Attribute) -> Bool {
  attribute.name == "internal"
}

fn get_unlabelled_argument(
  labels: List(String),
  arguments: List(Field(Expression)),
  index index: Int,
) -> Result(Expression, Nil) {
  let given = filter_map(arguments, get_label)
  let free = filter(take(labels, index), is_not_given(_, given))
  let unlabelled = filter_map(arguments, get_unlabelled_item)
  get_at(unlabelled, length(free))
}

fn is_not_given(label: String, given: List(String)) -> Bool {
  label == "" || !contains(given, label)
}

fn get_label(argument: Field(Expression)) -> Result(String, Nil) {
  case argument {
    LabelledField(label:, ..) | ShorthandField(label:, ..) -> Ok(label)
    UnlabelledField(..) -> Error(Nil)
  }
}

/// The value of the argument with the label. A shorthand argument `label:`
/// gives the variable of the same name.
fn get_item_with_label(
  argument: Field(Expression),
  label: String,
) -> Result(Expression, Nil) {
  case argument {
    LabelledField(label: given, item:, ..) if given == label && label != "" ->
      Ok(item)
    ShorthandField(label: given, location:) if given == label && label != "" ->
      Ok(Variable(location:, name: label))
    _ -> Error(Nil)
  }
}

fn get_unlabelled_item(argument: Field(Expression)) -> Result(Expression, Nil) {
  case argument {
    UnlabelledField(item) -> Ok(item)
    _ -> Error(Nil)
  }
}

fn get_at(items: List(item), index: Int) -> Result(item, Nil) {
  items
  |> drop(index)
  |> first
}

fn get_piped_call_span(expression: Expression) -> Result(Span, Nil) {
  case expression {
    BinaryOperator(name: Pipe, right: Call(location:, ..), ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn get_full_call(
  expression: Expression,
  piped: List(Span),
) -> Result(FullCall, Nil) {
  case expression {
    Call(location:, function:, arguments:) ->
      get_direct_call(FullCall(function:, arguments:, at: location), piped)
    BinaryOperator(name: Pipe, left:, right:, location:) ->
      get_piped_call(left, right, location)
    _ -> Error(Nil)
  }
}

fn get_direct_call(call: FullCall, piped: List(Span)) -> Result(FullCall, Nil) {
  case contains(piped, call.at) {
    True -> Error(Nil)
    False -> Ok(call)
  }
}

fn get_piped_call(
  left: Expression,
  right: Expression,
  at at: Span,
) -> Result(FullCall, Nil) {
  place_piped_value(right, value: UnlabelledField(left), at:)
}

/// The call that a pipe makes: the value goes first, or in the place of
/// the hole of a capture.
fn place_piped_value(
  right: Expression,
  value value: Field(Expression),
  at at: Span,
) -> Result(FullCall, Nil) {
  case right {
    Call(function:, arguments:, ..) ->
      Ok(FullCall(function:, arguments: [value, ..arguments], at:))
    Variable(..) | FieldAccess(..) ->
      Ok(FullCall(function: right, arguments: [value], at:))
    FnCapture(function:, arguments_before:, arguments_after:, ..) ->
      Ok(FullCall(
        function:,
        arguments: flatten([arguments_before, [value], arguments_after]),
        at:,
      ))
    _ -> Error(Nil)
  }
}
