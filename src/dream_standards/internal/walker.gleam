//// Walks a glance module with an explicit traversal context.
////
//// The walker answers structural questions about the AST. Rules call it
//// instead of writing their own recursion. The context flag tracks whether
//// the traversal is already inside a case. Crossing into an anonymous
//// function does not reset the flag: a case inside a callback inside a
//// clause is still nested, which is the Dream standard's intent.

import glance.{
  type Clause, type Definition, type Expression, type Field, type Module,
  type Pattern, type RecordUpdateField, type Span, type Statement,
}
import gleam/list
import gleam/option.{type Option, None, Some}

/// The span of every `case` expression that sits inside another `case`:
/// reachable through a clause body, a clause guard, or a case subject. A
/// top-level case reports nothing; its inner cases report themselves.
pub fn find_nested_case_spans(module: Module) -> List(Span) {
  list.append(
    find_function_case_spans(module.functions),
    find_constant_case_spans(module.constants),
  )
}

fn find_function_case_spans(
  functions: List(Definition(glance.Function)),
) -> List(Span) {
  find_function_case_spans_loop(functions, [])
}

fn find_function_case_spans_loop(
  functions: List(Definition(glance.Function)),
  acc: List(Span),
) -> List(Span) {
  case functions {
    [] -> acc
    [first, ..rest] ->
      find_function_case_spans_loop(
        rest,
        list.append(find_function_definition_case_spans(first), acc),
      )
  }
}

fn find_function_definition_case_spans(
  definition: Definition(glance.Function),
) -> List(Span) {
  find_statement_case_spans(definition.definition.body, False)
}

fn find_constant_case_spans(
  constants: List(Definition(glance.Constant)),
) -> List(Span) {
  find_constant_case_spans_loop(constants, [])
}

fn find_constant_case_spans_loop(
  constants: List(Definition(glance.Constant)),
  acc: List(Span),
) -> List(Span) {
  case constants {
    [] -> acc
    [first, ..rest] ->
      find_constant_case_spans_loop(
        rest,
        list.append(find_constant_definition_case_spans(first), acc),
      )
  }
}

fn find_constant_definition_case_spans(
  definition: Definition(glance.Constant),
) -> List(Span) {
  find_expression_case_spans(definition.definition.value, False)
}

fn find_statement_case_spans(
  statements: List(Statement),
  inside_case: Bool,
) -> List(Span) {
  find_statement_case_spans_loop(statements, inside_case, [])
}

fn find_statement_case_spans_loop(
  statements: List(Statement),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case statements {
    [] -> acc
    [first, ..rest] ->
      find_statement_case_spans_loop(
        rest,
        inside_case,
        list.append(find_statement_case_span(first, inside_case), acc),
      )
  }
}

fn find_statement_case_span(
  statement: Statement,
  inside_case: Bool,
) -> List(Span) {
  case statement {
    glance.Use(_, _, function) ->
      find_expression_case_spans(function, inside_case)
    glance.Assignment(_, _, _, _, value) ->
      find_expression_case_spans(value, inside_case)
    glance.Assert(_, expression, _) ->
      find_expression_case_spans(expression, inside_case)
    glance.Expression(expression) ->
      find_expression_case_spans(expression, inside_case)
  }
}

fn find_expression_case_spans(
  expression: Expression,
  inside_case: Bool,
) -> List(Span) {
  case expression {
    glance.Case(location, subjects, clauses) -> {
      // The case's own span is reported only when it is already inside a
      // case. Subjects and clauses are part of the case machinery: a case
      // found in either sits inside a case, whatever context the outer case
      // came from. That is what makes `case case x { ... } { ... }` report
      // the inner case even at the top of a function.
      list.append(
        own_case_span(location, inside_case),
        list.append(
          find_expression_list_case_spans(subjects, True),
          find_clause_case_spans(clauses),
        ),
      )
    }
    glance.Fn(_, _, _, body) -> find_statement_case_spans(body, inside_case)
    glance.Block(_, statements) ->
      find_statement_case_spans(statements, inside_case)
    glance.Int(_, _) -> []
    glance.Float(_, _) -> []
    glance.String(_, _) -> []
    glance.Variable(_, _) -> []
    glance.NegateInt(_, value) -> find_expression_case_spans(value, inside_case)
    glance.NegateBool(_, value) ->
      find_expression_case_spans(value, inside_case)
    glance.Panic(_, message) ->
      find_optional_expression_case_spans(message, inside_case)
    glance.Todo(_, message) ->
      find_optional_expression_case_spans(message, inside_case)
    glance.Tuple(_, elements) ->
      find_expression_list_case_spans(elements, inside_case)
    glance.List(_, elements, rest) ->
      list.append(
        find_expression_list_case_spans(elements, inside_case),
        find_optional_expression_case_spans(rest, inside_case),
      )
    glance.RecordUpdate(_, _, _, record, fields) ->
      list.append(
        find_expression_case_spans(record, inside_case),
        find_record_update_field_case_spans(fields, inside_case),
      )
    glance.FieldAccess(_, container, _) ->
      find_expression_case_spans(container, inside_case)
    glance.Call(_, function, arguments) ->
      list.append(
        find_expression_case_spans(function, inside_case),
        find_field_case_spans(arguments, inside_case),
      )
    glance.TupleIndex(_, tuple, _) ->
      find_expression_case_spans(tuple, inside_case)
    glance.FnCapture(_, _, function, before, after) ->
      list.append(
        list.append(
          find_expression_case_spans(function, inside_case),
          find_field_case_spans(before, inside_case),
        ),
        find_field_case_spans(after, inside_case),
      )
    glance.BitString(_, segments) ->
      find_bit_string_segment_case_spans(segments, inside_case)
    glance.BinaryOperator(_, _, left, right) ->
      list.append(
        find_expression_case_spans(left, inside_case),
        find_expression_case_spans(right, inside_case),
      )
    glance.Echo(_, expression, message) ->
      list.append(
        find_optional_expression_case_spans(expression, inside_case),
        find_optional_expression_case_spans(message, inside_case),
      )
  }
}

fn find_expression_list_case_spans(
  expressions: List(Expression),
  inside_case: Bool,
) -> List(Span) {
  find_expression_list_case_spans_loop(expressions, inside_case, [])
}

fn find_expression_list_case_spans_loop(
  expressions: List(Expression),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case expressions {
    [] -> acc
    [first, ..rest] ->
      find_expression_list_case_spans_loop(
        rest,
        inside_case,
        list.append(find_expression_case_spans(first, inside_case), acc),
      )
  }
}

fn find_optional_expression_case_spans(
  expression: Option(Expression),
  inside_case: Bool,
) -> List(Span) {
  case expression {
    Some(value) -> find_expression_case_spans(value, inside_case)
    None -> []
  }
}

fn find_clause_case_spans(clauses: List(Clause)) -> List(Span) {
  find_clause_case_spans_loop(clauses, [])
}

fn find_clause_case_spans_loop(
  clauses: List(Clause),
  acc: List(Span),
) -> List(Span) {
  case clauses {
    [] -> acc
    [first, ..rest] ->
      find_clause_case_spans_loop(
        rest,
        list.append(find_clause_case_span(first), acc),
      )
  }
}

fn find_clause_case_span(clause: Clause) -> List(Span) {
  // The guard and the body are inside the clause, so a case in either is
  // nested.
  list.append(
    find_optional_expression_case_spans(clause.guard, True),
    find_expression_case_spans(clause.body, True),
  )
}

fn find_field_case_spans(
  fields: List(Field(Expression)),
  inside_case: Bool,
) -> List(Span) {
  find_field_case_spans_loop(fields, inside_case, [])
}

fn find_field_case_spans_loop(
  fields: List(Field(Expression)),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case fields {
    [] -> acc
    [first, ..rest] ->
      find_field_case_spans_loop(
        rest,
        inside_case,
        list.append(find_field_case_span(first, inside_case), acc),
      )
  }
}

fn find_field_case_span(
  field: Field(Expression),
  inside_case: Bool,
) -> List(Span) {
  case field {
    glance.LabelledField(_, _, item) ->
      find_expression_case_spans(item, inside_case)
    glance.ShorthandField(_, _) -> []
    glance.UnlabelledField(item) ->
      find_expression_case_spans(item, inside_case)
  }
}

fn find_record_update_field_case_spans(
  fields: List(RecordUpdateField(Expression)),
  inside_case: Bool,
) -> List(Span) {
  find_record_update_field_case_spans_loop(fields, inside_case, [])
}

fn find_record_update_field_case_spans_loop(
  fields: List(RecordUpdateField(Expression)),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case fields {
    [] -> acc
    [first, ..rest] ->
      find_record_update_field_case_spans_loop(
        rest,
        inside_case,
        list.append(find_record_update_field_case_span(first, inside_case), acc),
      )
  }
}

fn find_record_update_field_case_span(
  field: RecordUpdateField(Expression),
  inside_case: Bool,
) -> List(Span) {
  case field.item {
    Some(item) -> find_expression_case_spans(item, inside_case)
    None -> []
  }
}

fn find_bit_string_segment_case_spans(
  segments: List(#(Expression, List(glance.BitStringSegmentOption(Expression)))),
  inside_case: Bool,
) -> List(Span) {
  find_bit_string_segment_case_spans_loop(segments, inside_case, [])
}

fn find_bit_string_segment_case_spans_loop(
  segments: List(#(Expression, List(glance.BitStringSegmentOption(Expression)))),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case segments {
    [] -> acc
    [first, ..rest] ->
      find_bit_string_segment_case_spans_loop(
        rest,
        inside_case,
        list.append(find_bit_string_segment_case_span(first, inside_case), acc),
      )
  }
}

fn find_bit_string_segment_case_span(
  segment: #(Expression, List(glance.BitStringSegmentOption(Expression))),
  inside_case: Bool,
) -> List(Span) {
  let #(value, options) = segment
  list.append(
    find_expression_case_spans(value, inside_case),
    find_bit_string_option_case_spans(options, inside_case),
  )
}

fn find_bit_string_option_case_spans(
  options: List(glance.BitStringSegmentOption(Expression)),
  inside_case: Bool,
) -> List(Span) {
  find_bit_string_option_case_spans_loop(options, inside_case, [])
}

fn find_bit_string_option_case_spans_loop(
  options: List(glance.BitStringSegmentOption(Expression)),
  inside_case: Bool,
  acc: List(Span),
) -> List(Span) {
  case options {
    [] -> acc
    [first, ..rest] ->
      find_bit_string_option_case_spans_loop(
        rest,
        inside_case,
        list.append(find_bit_string_option_case_span(first, inside_case), acc),
      )
  }
}

fn find_bit_string_option_case_span(
  option: glance.BitStringSegmentOption(Expression),
  inside_case: Bool,
) -> List(Span) {
  case option {
    // Only SizeValueOption carries an expression. The rest are flags and
    // integer sizes with no AST inside.
    glance.SizeValueOption(value) ->
      find_expression_case_spans(value, inside_case)
    glance.SizeOption(_) -> []
    glance.UnitOption(_) -> []
    glance.BytesOption -> []
    glance.IntOption -> []
    glance.FloatOption -> []
    glance.BitsOption -> []
    glance.Utf8Option -> []
    glance.Utf16Option -> []
    glance.Utf32Option -> []
    glance.Utf8CodepointOption -> []
    glance.Utf16CodepointOption -> []
    glance.Utf32CodepointOption -> []
    glance.SignedOption -> []
    glance.UnsignedOption -> []
    glance.BigOption -> []
    glance.LittleOption -> []
    glance.NativeOption -> []
  }
}

/// One Error discard the two rules tell apart. The span is the Error
/// pattern's own location.
pub type ErrorDiscard {
  /// `Error(_) -> Nil`: an unbound payload and a Nil body. The clause
  /// discards the reason entirely.
  NilBodyDiscard(span: Span)
  /// `Error(_)` with a value body, or `Error(_reason)` with any body: the
  /// clause recovers while the reason never reaches the body.
  ReasonDiscard(span: Span)
}

/// The span of every `Error` pattern whose payload is an unbound discard:
/// `Error(_)` or `Error(_reason)`. The reason is thrown away, and the Dream
/// standard says errors are never thrown away. Patterns are found in case
/// clause alternatives, at any depth: tuple patterns, list patterns, as
/// patterns, and nested variants. The clause body decides which of the two
/// kinds a discard is.
pub fn find_unbound_error_payload_spans(module: Module) -> List(ErrorDiscard) {
  list.append(
    find_function_error_payload_spans(module.functions),
    find_constant_error_payload_spans(module.constants),
  )
}

fn find_function_error_payload_spans(
  functions: List(Definition(glance.Function)),
) -> List(ErrorDiscard) {
  find_function_error_payload_spans_loop(functions, [])
}

fn find_function_error_payload_spans_loop(
  functions: List(Definition(glance.Function)),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case functions {
    [] -> acc
    [first, ..rest] ->
      find_function_error_payload_spans_loop(
        rest,
        list.append(
          find_statement_error_payload_spans(first.definition.body),
          acc,
        ),
      )
  }
}

fn find_constant_error_payload_spans(
  constants: List(Definition(glance.Constant)),
) -> List(ErrorDiscard) {
  find_constant_error_payload_spans_loop(constants, [])
}

fn find_constant_error_payload_spans_loop(
  constants: List(Definition(glance.Constant)),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case constants {
    [] -> acc
    [first, ..rest] ->
      find_constant_error_payload_spans_loop(
        rest,
        list.append(
          find_expression_error_payload_spans(first.definition.value),
          acc,
        ),
      )
  }
}

fn find_statement_error_payload_spans(
  statements: List(Statement),
) -> List(ErrorDiscard) {
  find_statement_error_payload_spans_loop(statements, [])
}

fn find_statement_error_payload_spans_loop(
  statements: List(Statement),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case statements {
    [] -> acc
    [first, ..rest] ->
      find_statement_error_payload_spans_loop(
        rest,
        list.append(find_statement_error_payload_span(first), acc),
      )
  }
}

fn find_statement_error_payload_span(
  statement: Statement,
) -> List(ErrorDiscard) {
  case statement {
    glance.Use(_, _, function) -> find_expression_error_payload_spans(function)
    glance.Assignment(_, _, _, _, value) ->
      find_expression_error_payload_spans(value)
    glance.Assert(_, expression, _) ->
      find_expression_error_payload_spans(expression)
    glance.Expression(expression) ->
      find_expression_error_payload_spans(expression)
  }
}

fn find_expression_error_payload_spans(
  expression: Expression,
) -> List(ErrorDiscard) {
  case expression {
    glance.Case(_, subjects, clauses) ->
      list.append(
        find_expression_error_payload_spans_list(subjects),
        find_clause_error_payload_spans(clauses),
      )
    glance.Fn(_, _, _, body) -> find_statement_error_payload_spans(body)
    glance.Block(_, statements) ->
      find_statement_error_payload_spans(statements)
    glance.Int(_, _) -> []
    glance.Float(_, _) -> []
    glance.String(_, _) -> []
    glance.Variable(_, _) -> []
    glance.NegateInt(_, value) -> find_expression_error_payload_spans(value)
    glance.NegateBool(_, value) -> find_expression_error_payload_spans(value)
    glance.Panic(_, message) ->
      find_optional_expression_error_payload_spans(message)
    glance.Todo(_, message) ->
      find_optional_expression_error_payload_spans(message)
    glance.Tuple(_, elements) ->
      find_expression_error_payload_spans_list(elements)
    glance.List(_, elements, rest) ->
      list.append(
        find_expression_error_payload_spans_list(elements),
        find_optional_expression_error_payload_spans(rest),
      )
    glance.RecordUpdate(_, _, _, record, fields) ->
      list.append(
        find_expression_error_payload_spans(record),
        find_record_update_field_error_payload_spans(fields),
      )
    glance.FieldAccess(_, container, _) ->
      find_expression_error_payload_spans(container)
    glance.Call(_, function, arguments) ->
      list.append(
        find_expression_error_payload_spans(function),
        find_field_error_payload_spans(arguments),
      )
    glance.TupleIndex(_, tuple, _) -> find_expression_error_payload_spans(tuple)
    glance.FnCapture(_, _, function, before, after) ->
      list.append(
        list.append(
          find_expression_error_payload_spans(function),
          find_field_error_payload_spans(before),
        ),
        find_field_error_payload_spans(after),
      )
    glance.BitString(_, segments) ->
      find_bit_string_segment_error_payload_spans(segments)
    glance.BinaryOperator(_, _, left, right) ->
      list.append(
        find_expression_error_payload_spans(left),
        find_expression_error_payload_spans(right),
      )
    glance.Echo(_, expression, message) ->
      list.append(
        find_optional_expression_error_payload_spans(expression),
        find_optional_expression_error_payload_spans(message),
      )
  }
}

fn find_expression_error_payload_spans_list(
  expressions: List(Expression),
) -> List(ErrorDiscard) {
  find_expression_error_payload_spans_list_loop(expressions, [])
}

fn find_expression_error_payload_spans_list_loop(
  expressions: List(Expression),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case expressions {
    [] -> acc
    [first, ..rest] ->
      find_expression_error_payload_spans_list_loop(
        rest,
        list.append(find_expression_error_payload_spans(first), acc),
      )
  }
}

fn find_optional_expression_error_payload_spans(
  expression: Option(Expression),
) -> List(ErrorDiscard) {
  case expression {
    Some(value) -> find_expression_error_payload_spans(value)
    None -> []
  }
}

fn find_field_error_payload_spans(
  fields: List(Field(Expression)),
) -> List(ErrorDiscard) {
  find_field_error_payload_spans_loop(fields, [])
}

fn find_field_error_payload_spans_loop(
  fields: List(Field(Expression)),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case fields {
    [] -> acc
    [first, ..rest] ->
      find_field_error_payload_spans_loop(
        rest,
        list.append(find_field_error_payload_span(first), acc),
      )
  }
}

fn find_field_error_payload_span(
  field: Field(Expression),
) -> List(ErrorDiscard) {
  case field {
    glance.LabelledField(_, _, item) ->
      find_expression_error_payload_spans(item)
    glance.ShorthandField(_, _) -> []
    glance.UnlabelledField(item) -> find_expression_error_payload_spans(item)
  }
}

fn find_record_update_field_error_payload_spans(
  fields: List(RecordUpdateField(Expression)),
) -> List(ErrorDiscard) {
  find_record_update_field_error_payload_spans_loop(fields, [])
}

fn find_record_update_field_error_payload_spans_loop(
  fields: List(RecordUpdateField(Expression)),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case fields {
    [] -> acc
    [first, ..rest] ->
      find_record_update_field_error_payload_spans_loop(
        rest,
        list.append(find_record_update_field_error_payload_span(first), acc),
      )
  }
}

fn find_record_update_field_error_payload_span(
  field: RecordUpdateField(Expression),
) -> List(ErrorDiscard) {
  case field.item {
    Some(item) -> find_expression_error_payload_spans(item)
    None -> []
  }
}

fn find_bit_string_segment_error_payload_spans(
  segments: List(#(Expression, List(glance.BitStringSegmentOption(Expression)))),
) -> List(ErrorDiscard) {
  find_bit_string_segment_error_payload_spans_loop(segments, [])
}

fn find_bit_string_segment_error_payload_spans_loop(
  segments: List(#(Expression, List(glance.BitStringSegmentOption(Expression)))),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case segments {
    [] -> acc
    [first, ..rest] ->
      find_bit_string_segment_error_payload_spans_loop(
        rest,
        list.append(find_bit_string_segment_error_payload_span(first), acc),
      )
  }
}

fn find_bit_string_segment_error_payload_span(
  segment: #(Expression, List(glance.BitStringSegmentOption(Expression))),
) -> List(ErrorDiscard) {
  let #(value, options) = segment
  list.append(
    find_expression_error_payload_spans(value),
    find_bit_string_option_error_payload_spans(options),
  )
}

fn find_bit_string_option_error_payload_spans(
  options: List(glance.BitStringSegmentOption(Expression)),
) -> List(ErrorDiscard) {
  find_bit_string_option_error_payload_spans_loop(options, [])
}

fn find_bit_string_option_error_payload_spans_loop(
  options: List(glance.BitStringSegmentOption(Expression)),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case options {
    [] -> acc
    [first, ..rest] ->
      find_bit_string_option_error_payload_spans_loop(
        rest,
        list.append(find_bit_string_option_error_payload_span(first), acc),
      )
  }
}

fn find_bit_string_option_error_payload_span(
  option: glance.BitStringSegmentOption(Expression),
) -> List(ErrorDiscard) {
  case option {
    glance.SizeValueOption(value) -> find_expression_error_payload_spans(value)
    glance.SizeOption(_) -> []
    glance.UnitOption(_) -> []
    glance.BytesOption -> []
    glance.IntOption -> []
    glance.FloatOption -> []
    glance.BitsOption -> []
    glance.Utf8Option -> []
    glance.Utf16Option -> []
    glance.Utf32Option -> []
    glance.Utf8CodepointOption -> []
    glance.Utf16CodepointOption -> []
    glance.Utf32CodepointOption -> []
    glance.SignedOption -> []
    glance.UnsignedOption -> []
    glance.BigOption -> []
    glance.LittleOption -> []
    glance.NativeOption -> []
  }
}

fn find_clause_error_payload_spans(
  clauses: List(Clause),
) -> List(ErrorDiscard) {
  find_clause_error_payload_spans_loop(clauses, [])
}

fn find_clause_error_payload_spans_loop(
  clauses: List(Clause),
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case clauses {
    [] -> acc
    [first, ..rest] ->
      find_clause_error_payload_spans_loop(
        rest,
        list.append(find_clause_error_payload_span(first), acc),
      )
  }
}

fn find_clause_error_payload_span(clause: Clause) -> List(ErrorDiscard) {
  list.append(
    find_pattern_alternative_error_payload_spans(clause.patterns, clause.body),
    list.append(
      find_optional_expression_error_payload_spans(clause.guard),
      find_expression_error_payload_spans(clause.body),
    ),
  )
}

fn find_pattern_alternative_error_payload_spans(
  patterns: List(List(Pattern)),
  body: Expression,
) -> List(ErrorDiscard) {
  find_pattern_alternative_error_payload_spans_loop(patterns, body, [])
}

fn find_pattern_alternative_error_payload_spans_loop(
  patterns: List(List(Pattern)),
  body: Expression,
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case patterns {
    [] -> acc
    [first, ..rest] ->
      find_pattern_alternative_error_payload_spans_loop(
        rest,
        body,
        list.append(find_patterns_error_payload_spans(first, body), acc),
      )
  }
}

fn find_patterns_error_payload_spans(
  patterns: List(Pattern),
  body: Expression,
) -> List(ErrorDiscard) {
  find_patterns_error_payload_spans_loop(patterns, body, [])
}

fn find_patterns_error_payload_spans_loop(
  patterns: List(Pattern),
  body: Expression,
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case patterns {
    [] -> acc
    [first, ..rest] ->
      find_patterns_error_payload_spans_loop(
        rest,
        body,
        list.append(find_pattern_error_payload_spans(first, body), acc),
      )
  }
}

fn find_pattern_error_payload_spans(
  pattern: Pattern,
  body: Expression,
) -> List(ErrorDiscard) {
  case pattern {
    glance.PatternVariant(location, _, constructor, arguments, _) -> {
      list.append(
        own_error_payload_span(location, constructor, arguments, body),
        find_pattern_field_error_payload_spans(arguments, body),
      )
    }
    glance.PatternTuple(_, elements) ->
      find_pattern_error_payload_spans_list(elements, body)
    glance.PatternList(_, elements, tail) ->
      list.append(
        find_pattern_error_payload_spans_list(elements, body),
        find_optional_pattern_error_payload_spans(tail, body),
      )
    glance.PatternAssignment(_, pattern, _) ->
      find_pattern_error_payload_spans(pattern, body)
    glance.PatternConcatenate(_, _, _, _) -> []
    glance.PatternBitString(_, segments) ->
      find_pattern_bit_string_segment_error_payload_spans(segments, body)
    glance.PatternInt(_, _) -> []
    glance.PatternFloat(_, _) -> []
    glance.PatternString(_, _) -> []
    glance.PatternDiscard(_, _) -> []
    glance.PatternVariable(_, _) -> []
  }
}

fn find_pattern_field_error_payload_spans(
  fields: List(Field(Pattern)),
  body: Expression,
) -> List(ErrorDiscard) {
  find_pattern_field_error_payload_spans_loop(fields, body, [])
}

fn find_pattern_field_error_payload_spans_loop(
  fields: List(Field(Pattern)),
  body: Expression,
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case fields {
    [] -> acc
    [first, ..rest] ->
      find_pattern_field_error_payload_spans_loop(
        rest,
        body,
        list.append(find_pattern_field_error_payload_span(first, body), acc),
      )
  }
}

fn find_pattern_field_error_payload_span(
  field: Field(Pattern),
  body: Expression,
) -> List(ErrorDiscard) {
  case field {
    glance.LabelledField(_, _, item) ->
      find_pattern_error_payload_spans(item, body)
    glance.ShorthandField(_, _) -> []
    glance.UnlabelledField(item) -> find_pattern_error_payload_spans(item, body)
  }
}

fn find_pattern_error_payload_spans_list(
  patterns: List(Pattern),
  body: Expression,
) -> List(ErrorDiscard) {
  find_pattern_error_payload_spans_list_loop(patterns, body, [])
}

fn find_pattern_error_payload_spans_list_loop(
  patterns: List(Pattern),
  body: Expression,
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case patterns {
    [] -> acc
    [first, ..rest] ->
      find_pattern_error_payload_spans_list_loop(
        rest,
        body,
        list.append(find_pattern_error_payload_spans(first, body), acc),
      )
  }
}

fn find_optional_pattern_error_payload_spans(
  pattern: Option(Pattern),
  body: Expression,
) -> List(ErrorDiscard) {
  case pattern {
    Some(value) -> find_pattern_error_payload_spans(value, body)
    None -> []
  }
}

fn find_pattern_bit_string_segment_error_payload_spans(
  segments: List(
    #(Pattern, List(glance.BitStringSegmentOption(glance.BitArraySize))),
  ),
  body: Expression,
) -> List(ErrorDiscard) {
  find_pattern_bit_string_segment_error_payload_spans_loop(segments, body, [])
}

fn find_pattern_bit_string_segment_error_payload_spans_loop(
  segments: List(
    #(Pattern, List(glance.BitStringSegmentOption(glance.BitArraySize))),
  ),
  body: Expression,
  acc: List(ErrorDiscard),
) -> List(ErrorDiscard) {
  case segments {
    [] -> acc
    [first, ..rest] ->
      find_pattern_bit_string_segment_error_payload_spans_loop(
        rest,
        body,
        list.append(find_pattern_error_payload_spans(first.0, body), acc),
      )
  }
}

/// An Error pattern is an unbound discard when its single payload is a
/// discard: `_` or `_reason`. The reason never reaches the body.
fn is_unbound_error_payload(
  constructor: String,
  arguments: List(Field(Pattern)),
) -> Bool {
  case constructor, arguments {
    "Error", [field] -> is_discard_payload(pattern_from_field(field))
    _, _ -> False
  }
}

fn is_discard_payload(maybe_pattern: Option(Pattern)) -> Bool {
  case maybe_pattern {
    Some(pattern) -> pattern_is_discard(pattern)
    None -> False
  }
}

fn pattern_is_discard(pattern: Pattern) -> Bool {
  case pattern {
    glance.PatternDiscard(_, _) -> True
    _ -> False
  }
}

fn pattern_from_field(field: Field(Pattern)) -> Option(Pattern) {
  case field {
    glance.LabelledField(_, _, item) -> Some(item)
    glance.ShorthandField(_, _) -> None
    glance.UnlabelledField(item) -> Some(item)
  }
}

/// A case reports its own span only when it already sits inside a case.
fn own_case_span(location: Span, inside_case: Bool) -> List(Span) {
  case inside_case {
    True -> [location]
    False -> []
  }
}

/// An Error pattern variant reports its own span when its payload is an
/// unbound discard; the clause body decides which of the two kinds it is.
fn own_error_payload_span(
  location: Span,
  constructor: String,
  arguments: List(Field(Pattern)),
  body: Expression,
) -> List(ErrorDiscard) {
  case is_unbound_error_payload(constructor, arguments) {
    True -> [classify_error_discard(location, body)]
    False -> []
  }
}

/// The clause body decides the kind: a Nil body is the total discard,
/// `Error(_) -> Nil`, the failure swallowed whole; any other body recovers
/// with a value while the reason never reaches it.
fn classify_error_discard(location: Span, body: Expression) -> ErrorDiscard {
  case nil_body(body) {
    True -> NilBodyDiscard(span: location)
    False -> ReasonDiscard(span: location)
  }
}

/// The Nil body: `Nil` parses as a variable named "Nil".
fn nil_body(body: Expression) -> Bool {
  case body {
    glance.Variable(_, "Nil") -> True
    _ -> False
  }
}
