//// The paths of a function, as one job for each function counts them: the
//// function itself, one more for each extra branch of a `case`, and one
//// more for each `&&` and each `||`. A function that only routes has one
//// `case` as its whole body, a subject with no branches, and branches that
//// each are one expression.

import dream_quality/internal/syntax/tree.{
  walk_body_expressions, walk_expression,
}
import glance.{
  type Clause, type Expression, type Function, type Span, And, BinaryOperator,
  Block, Case, Expression, Or,
}
import gleam/int.{add, sum}
import gleam/list.{all, any, filter_map, fold, length, map}
import gleam/result

/// The part that adds the most paths: the `case` with the most branches,
/// or, with no `case`, the first `&&` or `||`. It is the part to move into
/// a function of its own.
pub type Part {
  CasePart(at: Span)
  ConditionPart(at: Span)
}

/// Whether the function only routes: its whole body is one `case`, its
/// subjects have no branches, and each branch is one expression with no
/// `case` in it and no block with steps.
pub fn is_router(function: Function) -> Bool {
  case function.body {
    [Expression(Case(subjects:, clauses:, ..))] ->
      all(subjects, has_no_branches) && all(clauses, is_one_expression)
    _ -> False
  }
}

/// The paths of the function: 1, plus 1 for each extra branch of a `case`,
/// each `&&` and each `||`, also in anonymous functions inside it.
pub fn count_paths(function: Function) -> Int {
  walk_body_expressions(function.body)
  |> map(count_extra_paths)
  |> sum
  |> add(1)
}

/// The part of the function that adds the most paths, if it has one.
pub fn get_largest_part(function: Function) -> Result(Part, Nil) {
  walk_body_expressions(function.body)
  |> filter_map(get_branching_part)
  |> fold(Error(Nil), get_larger_part)
  |> result.map(get_part)
}

fn has_no_branches(subject: Expression) -> Bool {
  !any(walk_expression(subject), is_branch)
}

fn is_branch(expression: Expression) -> Bool {
  case expression {
    Case(..) | BinaryOperator(name: And, ..) | BinaryOperator(name: Or, ..) ->
      True
    _ -> False
  }
}

fn is_one_expression(clause: Clause) -> Bool {
  !is_block_with_steps(clause.body)
  && !any(walk_expression(clause.body), is_case)
}

fn is_block_with_steps(expression: Expression) -> Bool {
  case expression {
    Block(statements: [_, _, ..], ..) -> True
    _ -> False
  }
}

fn is_case(expression: Expression) -> Bool {
  case expression {
    Case(..) -> True
    _ -> False
  }
}

fn count_extra_paths(expression: Expression) -> Int {
  case expression {
    Case(clauses:, ..) -> length(clauses) - 1
    BinaryOperator(name: And, ..) | BinaryOperator(name: Or, ..) -> 1
    _ -> 0
  }
}

fn get_branching_part(expression: Expression) -> Result(#(Int, Part), Nil) {
  case expression {
    Case(clauses:, location:, ..) ->
      Ok(#(length(clauses) - 1, CasePart(location)))
    BinaryOperator(name: And, location:, ..)
    | BinaryOperator(name: Or, location:, ..) ->
      Ok(#(1, ConditionPart(location)))
    _ -> Error(Nil)
  }
}

fn get_larger_part(
  largest: Result(#(Int, Part), Nil),
  part: #(Int, Part),
) -> Result(#(Int, Part), Nil) {
  case largest {
    Ok(#(count, _)) if count >= part.0 -> largest
    _ -> Ok(part)
  }
}

fn get_part(part: #(Int, Part)) -> Part {
  part.1
}
