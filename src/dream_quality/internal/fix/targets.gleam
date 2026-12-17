//// The code of a module that the Erlang build leaves out. `fix` proves a
//// fix on the Erlang build, so it cannot prove a fix in a file with such
//// code: the compiled code can be the same while the code for another
//// target changes.

import glance.{
  type Attribute, type Definition, type Expression, type Function, type Module,
  Variable,
}
import gleam/list.{any}
import gleam/result.{map, unwrap}

/// Whether the Erlang build leaves out some code of the module: a function
/// or a constant for another target, or the Gleam body of a function with
/// an Erlang external. A module that glance cannot parse counts as one,
/// because nothing about its code is certain.
pub fn has_code_outside_erlang(source: String) -> Bool {
  glance.module(source)
  |> map(has_outside_definitions)
  |> unwrap(True)
}

fn has_outside_definitions(module: Module) -> Bool {
  any(module.functions, is_function_outside_erlang)
  || any(module.constants, is_for_other_target)
}

fn is_function_outside_erlang(definition: Definition(Function)) -> Bool {
  is_for_other_target(definition) || has_unused_body(definition)
}

/// A definition with `@target(javascript)`. Gleam has two targets, so each
/// other definition is in the Erlang build.
fn is_for_other_target(definition: Definition(a)) -> Bool {
  any(definition.attributes, is_other_target)
}

fn is_other_target(attribute: Attribute) -> Bool {
  attribute.name == "target" && names_javascript(attribute.arguments)
}

fn names_javascript(arguments: List(Expression)) -> Bool {
  case arguments {
    [Variable(name: "javascript", ..)] | [Variable(name: "js", ..)] -> True
    _ -> False
  }
}

/// A Gleam body that the Erlang build does not use, because an Erlang
/// external takes its place.
fn has_unused_body(definition: Definition(Function)) -> Bool {
  definition.definition.body != []
  && any(definition.attributes, is_erlang_external)
}

fn is_erlang_external(attribute: Attribute) -> Bool {
  attribute.name == "external" && starts_with_erlang(attribute.arguments)
}

fn starts_with_erlang(arguments: List(Expression)) -> Bool {
  case arguments {
    [Variable(name: "erlang", ..), ..] -> True
    _ -> False
  }
}
