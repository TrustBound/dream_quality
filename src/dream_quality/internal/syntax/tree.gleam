//// Walks the syntax tree of a module: every expression, every statement and
//// every function body, in source order. The rules read these lists, and
//// write no recursion of their own.

import glance.{
  type BitStringSegmentOption, type Clause, type Constant, type Definition,
  type Expression, type Field, type Function, type Import, type Module,
  type RecordUpdateField, type Statement, Assert, Assignment, BinaryOperator,
  BitString, Block, Call, Case, Echo, Expression, FieldAccess, Float, Fn,
  FnCapture, Int, LabelledField, List, NegateBool, NegateInt, Panic,
  RecordUpdate, ShorthandField, SizeValueOption, String, Todo, Tuple, TupleIndex,
  UnlabelledField, Use, Variable,
}
import gleam/int.{compare}
import gleam/list.{append, filter_map, flat_map}
import gleam/option.{type Option, None, Some, to_result}
import gleam/order.{type Order}

/// Every expression in the functions and the constants of the module, with
/// each expression before the expressions inside it.
pub fn walk_module_expressions(module: Module) -> List(Expression) {
  append(
    flat_map(module.functions, walk_function_expressions),
    flat_map(module.constants, walk_constant_expressions),
  )
}

/// Every expression in the body of a function, at every level.
pub fn walk_function_expressions(
  definition: Definition(Function),
) -> List(Expression) {
  walk_body_expressions(definition.definition.body)
}

/// Every expression in the statements, at every level.
pub fn walk_body_expressions(statements: List(Statement)) -> List(Expression) {
  flat_map(statements, walk_statement_expressions)
}

/// The expression and every expression inside it, at every level.
pub fn walk_expression(expression: Expression) -> List(Expression) {
  [expression, ..flat_map(get_children(expression), walk_expression)]
}

/// Every statement of the module, also the statements of each block and
/// each anonymous function, in source order.
pub fn walk_module_statements(module: Module) -> List(Statement) {
  append(
    flat_map(module.functions, get_function_body),
    flat_map(walk_module_expressions(module), get_inner_statements),
  )
}

/// The statements that an expression holds directly: those of a block or of
/// an anonymous function.
pub fn get_inner_statements(expression: Expression) -> List(Statement) {
  case expression {
    Block(statements:, ..) -> statements
    Fn(body:, ..) -> body
    _ -> []
  }
}

/// The expressions that a statement holds directly.
pub fn get_statement_expressions(statement: Statement) -> List(Expression) {
  case statement {
    Use(function:, ..) -> [function]
    Assignment(value:, ..) -> [value]
    Assert(expression:, message:, ..) -> [expression, ..get_optional(message)]
    Expression(expression) -> [expression]
  }
}

/// The expressions directly inside an expression, in source order.
pub fn get_children(expression: Expression) -> List(Expression) {
  case expression {
    Int(..) | Float(..) | String(..) | Variable(..) -> []
    NegateInt(value:, ..) | NegateBool(value:, ..) -> [value]
    Block(statements:, ..) | Fn(body: statements, ..) ->
      flat_map(statements, get_statement_expressions)
    Panic(message:, ..) | Todo(message:, ..) -> get_optional(message)
    Tuple(elements:, ..) -> elements
    List(elements:, rest:, ..) -> append(elements, get_optional(rest))
    RecordUpdate(record:, fields:, ..) -> [
      record,
      ..filter_map(fields, get_update_item)
    ]
    FieldAccess(container:, ..) -> [container]
    Call(function:, arguments:, ..) -> [
      function,
      ..filter_map(arguments, get_field_item)
    ]
    TupleIndex(tuple:, ..) -> [tuple]
    FnCapture(function:, arguments_before:, arguments_after:, ..) -> [
      function,
      ..filter_map(append(arguments_before, arguments_after), get_field_item)
    ]
    BitString(segments:, ..) -> flat_map(segments, get_segment_expressions)
    Case(subjects:, clauses:, ..) ->
      append(subjects, flat_map(clauses, get_clause_expressions))
    BinaryOperator(left:, right:, ..) -> [left, right]
    Echo(expression:, message:, ..) ->
      append(get_optional(expression), get_optional(message))
  }
}

/// The value of a labelled or unlabelled field. A shorthand field holds no
/// expression of its own.
pub fn get_field_item(field: Field(item)) -> Result(item, Nil) {
  case field {
    LabelledField(item:, ..) | UnlabelledField(item) -> Ok(item)
    ShorthandField(..) -> Error(Nil)
  }
}

pub fn get_function_body(definition: Definition(Function)) -> List(Statement) {
  definition.definition.body
}

pub fn get_update_item(
  field: RecordUpdateField(Expression),
) -> Result(Expression, Nil) {
  to_result(field.item, Nil)
}

pub fn get_segment_expressions(
  segment: #(Expression, List(BitStringSegmentOption(Expression))),
) -> List(Expression) {
  let #(value, options) = segment
  [value, ..filter_map(options, get_size_expression)]
}

pub fn get_size_expression(
  option: BitStringSegmentOption(Expression),
) -> Result(Expression, Nil) {
  case option {
    SizeValueOption(value) -> Ok(value)
    _ -> Error(Nil)
  }
}

/// The name of a function.
pub fn get_function_name(definition: Definition(Function)) -> String {
  definition.definition.name
}

/// The name of a constant.
pub fn get_constant_name(definition: Definition(Constant)) -> String {
  definition.definition.name
}

/// The module that an import names, such as `gleam/list`.
pub fn get_import_module(definition: Definition(Import)) -> String {
  definition.definition.module
}

/// Orders two functions by where they start in their file.
pub fn compare_function_places(
  a: Definition(Function),
  b: Definition(Function),
) -> Order {
  compare(a.definition.location.start, b.definition.location.start)
}

pub fn guard(
  condition: Bool,
  next: fn() -> Result(value, Nil),
) -> Result(value, Nil) {
  case condition {
    True -> next()
    False -> Error(Nil)
  }
}

pub fn get_variable_name(expression: Expression) -> Result(String, Nil) {
  case expression {
    Variable(name:, ..) -> Ok(name)
    _ -> Error(Nil)
  }
}

fn walk_constant_expressions(
  definition: Definition(Constant),
) -> List(Expression) {
  walk_expression(definition.definition.value)
}

fn walk_statement_expressions(statement: Statement) -> List(Expression) {
  flat_map(get_statement_expressions(statement), walk_expression)
}

fn get_clause_expressions(clause: Clause) -> List(Expression) {
  append(get_optional(clause.guard), [clause.body])
}

fn get_optional(expression: Option(Expression)) -> List(Expression) {
  case expression {
    Some(value) -> [value]
    None -> []
  }
}
