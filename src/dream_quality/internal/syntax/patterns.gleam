//// The patterns of a function: of `let`, `use` and each `case`, with the
//// patterns inside them.

import dream_quality/internal/syntax/tree.{
  get_inner_statements, walk_function_expressions,
}
import glance.{
  type Clause, type Definition, type Expression, type Field, type Function,
  type Pattern, type Statement, type UsePattern, Assignment, Case, LabelledField,
  PatternAssignment, PatternBitString, PatternList, PatternTuple, PatternVariant,
  ShorthandField, UnlabelledField, Use,
}
import gleam/list.{append, filter_map, flat_map, flatten, map}
import gleam/option.{values}

/// Gets each pattern of the function, with the patterns inside it.
pub fn walk_function_patterns(
  definition: Definition(Function),
) -> List(Pattern) {
  let expressions = walk_function_expressions(definition)
  let statements =
    append(
      definition.definition.body,
      flat_map(expressions, get_inner_statements),
    )
  append(
    flat_map(statements, get_statement_patterns),
    flat_map(expressions, get_case_patterns),
  )
  |> flat_map(walk_pattern)
}

pub fn get_case_patterns(expression: Expression) -> List(Pattern) {
  case expression {
    Case(clauses:, ..) -> flat_map(clauses, get_clause_patterns)
    _ -> []
  }
}

fn get_statement_patterns(statement: Statement) -> List(Pattern) {
  case statement {
    Assignment(pattern:, ..) -> [pattern]
    Use(patterns:, ..) -> map(patterns, get_use_pattern)
    _ -> []
  }
}

fn get_use_pattern(pattern: UsePattern) -> Pattern {
  pattern.pattern
}

fn get_clause_patterns(clause: Clause) -> List(Pattern) {
  flatten(clause.patterns)
}

fn walk_pattern(pattern: Pattern) -> List(Pattern) {
  [pattern, ..flat_map(get_inner_patterns(pattern), walk_pattern)]
}

fn get_inner_patterns(pattern: Pattern) -> List(Pattern) {
  case pattern {
    PatternTuple(elements:, ..) -> elements
    PatternList(elements:, tail:, ..) -> append(elements, values([tail]))
    PatternAssignment(pattern:, ..) -> [pattern]
    PatternVariant(arguments:, ..) -> filter_map(arguments, get_field_pattern)
    PatternBitString(segments:, ..) -> map(segments, get_segment_pattern)
    _ -> []
  }
}

fn get_field_pattern(field: Field(Pattern)) -> Result(Pattern, Nil) {
  case field {
    LabelledField(item:, ..) | UnlabelledField(item) -> Ok(item)
    ShorthandField(..) -> Error(Nil)
  }
}

fn get_segment_pattern(segment: #(Pattern, a)) -> Pattern {
  segment.0
}
