//// Walks the types that a module writes: in the signatures of its
//// functions, the fields of its types, its aliases and constants, and the
//// annotations of `let`, `use` and anonymous functions, at every level.

import dream_quality/internal/syntax/tree.{
  walk_module_expressions, walk_module_statements,
}
import glance.{
  type Constant, type CustomType, type Definition, type Expression,
  type FnParameter, type Function, type FunctionParameter, type Module,
  type Statement, type Type, type TypeAlias, type UsePattern, type Variant,
  type VariantField, Assignment, Fn, FunctionType, HoleType,
  LabelledVariantField, NamedType, TupleType, UnlabelledVariantField, Use,
  VariableType,
}
import gleam/list.{append, filter_map, flat_map, flatten, map}
import gleam/option.{type Option, None, Some, to_result}

/// Every type that the module writes, with each type before the types
/// inside it.
pub fn walk_module_types(module: Module) -> List(Type) {
  flatten([
    flat_map(module.functions, get_function_types),
    flat_map(module.custom_types, get_custom_type_types),
    flat_map(module.type_aliases, get_alias_types),
    flat_map(module.constants, get_constant_types),
    flat_map(walk_module_statements(module), get_statement_types),
    flat_map(walk_module_expressions(module), get_expression_types),
  ])
  |> flat_map(walk_type)
}

/// The type and each type inside it.
pub fn walk_type(type_: Type) -> List(Type) {
  [type_, ..flat_map(get_inner_types(type_), walk_type)]
}

pub fn get_parameter_type(parameter: FunctionParameter) -> Result(Type, Nil) {
  to_result(parameter.type_, Nil)
}

fn get_inner_types(type_: Type) -> List(Type) {
  case type_ {
    NamedType(parameters:, ..) -> parameters
    TupleType(elements:, ..) -> elements
    FunctionType(parameters:, return:, ..) -> [return, ..parameters]
    VariableType(..) | HoleType(..) -> []
  }
}

fn get_function_types(definition: Definition(Function)) -> List(Type) {
  let function = definition.definition
  append(
    filter_map(function.parameters, get_parameter_type),
    get_optional(function.return),
  )
}

fn get_custom_type_types(definition: Definition(CustomType)) -> List(Type) {
  flat_map(definition.definition.variants, get_variant_types)
}

fn get_variant_types(variant: Variant) -> List(Type) {
  map(variant.fields, get_field_type)
}

fn get_field_type(field: VariantField) -> Type {
  case field {
    LabelledVariantField(item:, ..) | UnlabelledVariantField(item:) -> item
  }
}

fn get_alias_types(definition: Definition(TypeAlias)) -> List(Type) {
  [definition.definition.aliased]
}

fn get_constant_types(definition: Definition(Constant)) -> List(Type) {
  get_optional(definition.definition.annotation)
}

fn get_statement_types(statement: Statement) -> List(Type) {
  case statement {
    Assignment(annotation:, ..) -> get_optional(annotation)
    Use(patterns:, ..) -> filter_map(patterns, get_use_type)
    _ -> []
  }
}

fn get_use_type(pattern: UsePattern) -> Result(Type, Nil) {
  to_result(pattern.annotation, Nil)
}

fn get_expression_types(expression: Expression) -> List(Type) {
  case expression {
    Fn(arguments:, return_annotation:, ..) ->
      append(
        filter_map(arguments, get_fn_parameter_type),
        get_optional(return_annotation),
      )
    _ -> []
  }
}

fn get_fn_parameter_type(parameter: FnParameter) -> Result(Type, Nil) {
  to_result(parameter.type_, Nil)
}

fn get_optional(type_: Option(Type)) -> List(Type) {
  case type_ {
    Some(found) -> [found]
    None -> []
  }
}
