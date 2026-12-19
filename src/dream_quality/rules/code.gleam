//// Optional rules about the shape of code: how deep a `case` goes, what a
//// `case` does with the reason of an error, how many parameters have no
//// label, the code that crashes, anonymous functions, the paths and the
//// lines of a function, banned calls, copies, and the values that each
//// call gives. No rule is on until a team adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule,
  type RuleProblem, type Settings, type TextsSetting, OnModules, add_fix,
  create_file_finding, create_finding, create_int_setting, create_line_finding,
  create_rule, create_texts_setting, get_files, get_int, get_path, get_source,
  get_syntax, get_texts, set_int, set_texts,
}
import dream_quality/internal/rule_fixes/echo_removal.{
  type EchoContext, type EchoParts, get_echo_context, get_echo_fix,
  get_echo_parts,
}
import dream_quality/internal/settings/choices.{
  type Choices, type UnknownChoice, Choices, create_choices_setting,
  find_rule_choice, find_settings_choice, format_unknown_choice,
}
import dream_quality/internal/syntax/byte.{
  count_line_breaks, get_line_number, get_utf8_slice,
}
import dream_quality/internal/syntax/calls.{
  type CallSite, type FullCall, type ImportTable, type Target,
  create_import_table, get_argument_at, get_call_site, get_external_targets,
  get_full_calls, get_target, is_external, is_listed, is_only_definition,
}
import dream_quality/internal/syntax/copies.{
  type Shape, get_copy_key, get_node_count, get_shape,
}
import dream_quality/internal/syntax/names.{
  get_assignment_text, walk_bound_names,
}
import dream_quality/internal/syntax/paths.{
  type Part, CasePart, ConditionPart, count_paths, get_largest_part, is_router,
}
import dream_quality/internal/syntax/tree.{
  compare_function_places, get_variable_name, guard, walk_body_expressions,
  walk_module_expressions, walk_module_statements,
}
import dream_quality/internal/syntax/walker.{
  get_dropped_reason_spans, get_nested_case_spans, walk_case_sites,
}
import glance.{
  type Clause, type CustomType, type Definition, type Expression, type Field,
  type Function, type FunctionParameter, type Import, type Module, type Pattern,
  type RecordUpdateField, type Span, type Statement, type Type, type TypeAlias,
  type UnqualifiedImport, type Variant, type VariantField, Assert, Assignment,
  BinaryOperator, Block, Call, Case, Discarded, Expression, FieldAccess, Float,
  Fn, FnCapture, Int, LabelledField, LabelledVariantField, LetAssert, List,
  Named, NamedType, Panic, PatternDiscard, PatternString, Pipe, Private, Public,
  RecordUpdate, ShorthandField, String, Todo, Tuple, TupleIndex, UnlabelledField,
  UnlabelledVariantField, Variable,
}
import gleam/int.{add, to_string}
import gleam/list.{
  all, any, append, contains, drop, filter, filter_map, flat_map, flatten,
  index_map, key_find, last, length, map, sort, take,
}
import gleam/option.{None, Some, to_result, unwrap}
import gleam/result.{partition, try}
import gleam/string.{lowercase, slice, starts_with, trim_end, uppercase}

/// How the module uses each name: every `Variable`, and the ones in the
/// place of the function of a call. It also keeps the functions of the
/// module, to find two definitions with one name.
type UseCount {
  UseCount(
    variables: List(String),
    called: List(String),
    functions: List(Definition(Function)),
  )
}

/// What a place that builds a value gives one field.
type Given {
  GivenSome
  GivenNone
  GivenOther
}

/// One place that builds the constructor: what it gives each field.
type Build {
  Build(given: List(#(String, Given)))
}

/// The place where `Functions.ClientPlace` lets the client be.
pub type ClientPlace {
  /// The first parameter, as the subject, or the last parameter without
  /// a label. This is the default.
  FirstOrLast
  /// Only the first parameter.
  FirstOnly
  /// Only the last parameter without a label.
  LastOnly
}

/// The written names that mean the `Bool` of Gleam in one module: the
/// plain names, and the names of the module `gleam` for `gleam.Bool`.
type BoolNames {
  BoolNames(plain: List(String), modules: List(String))
}

/// Makes the rule `Lint.NoNestedCase`: a `case` inside another `case` goes into
/// a function of its own, with a name that says what the inner choice is about.
///
/// Returns the rule with the setting `max_depth`: the most levels of `case`
/// inside one another, at least 1. With 1, no `case` can hold another `case`.
///
/// ### Pick your rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// What one team picked, with its own numbers. Leave out each rule that
/// /// your team does not want.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_nested_case(max_depth max_depth: Int) -> Rule {
  create_rule(
    name: "Lint.NoNestedCase",
    description: "Cases are nested at most `max_depth` levels deep.",
    check: OnModules(find_nested_cases),
  )
  |> set_int(max_depth_setting(), max_depth)
}

/// Makes the rule `Lint.NoErrorDiscard`: a `case` directly on a call names the
/// reason of each `Error`, and does not write `Error(_)`. When the call gives
/// no reason, the code writes `Error(Nil)`.
///
/// Returns the rule. It has no setting. `Lint.NoDroppedError`
/// (`dream_quality/rules/errors.no_dropped_error`) is the rule for a
/// function, such as `result.unwrap`, that drops the error.
///
/// ### Pick your rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// What one team picked, with its own numbers. Leave out each rule that
/// /// your team does not want.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_error_discard() -> Rule {
  create_rule(
    name: "Lint.NoErrorDiscard",
    description: "A case directly on a call names the reason of each Error.",
    check: OnModules(find_dropped_reasons),
  )
}

/// Makes the rule `Functions.FewParameters`: a function with more parameters
/// without a label than the most labels them, or takes a record.
///
/// Returns the rule with the setting `max_unlabelled`: the most parameters
/// without a label in one function, at least 0.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn few_parameters(max_unlabelled max_unlabelled: Int) -> Rule {
  create_rule(
    name: "Functions.FewParameters",
    description: "A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.",
    check: OnModules(find_unlabelled_parameters),
  )
  |> set_int(max_unlabelled_setting(), max_unlabelled)
}

/// Makes the rule `Lint.NoPanic`: the code has no `panic`.
///
/// Returns the rule. It has no setting. It reports each `panic` in the files
/// that it checks, so pick the files with `set_include`, such as `src/**`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_panic.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_panic}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoPanic`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_panic())
/// }
/// ```
pub fn no_panic() -> Rule {
  create_rule(
    name: "Lint.NoPanic",
    description: "The code has no panic.",
    check: OnModules(find_panics),
  )
}

/// Makes the rule `Lint.NoTodo`: the code has no `todo`.
///
/// Returns the rule. It has no setting. It reports each `todo` in the files
/// that it checks.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_todo.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_todo}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoTodo`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_todo())
/// }
/// ```
pub fn no_todo() -> Rule {
  create_rule(
    name: "Lint.NoTodo",
    description: "The code has no todo.",
    check: OnModules(find_todos),
  )
}

/// Makes the rule `Lint.NoEcho`: the code has no `echo`.
///
/// Returns the rule. It has no setting. It reports each `echo` in the files
/// that it checks.
///
/// It has an unsafe fix, which `fix --unsafe` makes: `echo x` gives `x`,
/// `x |> echo` gives `x`, and `as "label"` goes with its `echo`. In a
/// statement whose value is not used, a variable or a literal goes with
/// its statement, a call stays, and another value gets no fix.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_echo.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_echo}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoEcho`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_echo())
/// }
/// ```
pub fn no_echo() -> Rule {
  create_rule(
    name: "Lint.NoEcho",
    description: "The code has no echo.",
    check: OnModules(find_echoes),
  )
}

/// Makes the rule `Lint.NoLetAssert`: the code has no `let assert`.
///
/// Returns the rule. It has no setting. It reports each `let assert` in the
/// files that it checks.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_let_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_let_assert}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoLetAssert`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_let_assert())
/// }
/// ```
pub fn no_let_assert() -> Rule {
  create_rule(
    name: "Lint.NoLetAssert",
    description: "The code has no let assert.",
    check: OnModules(find_let_asserts),
  )
}

/// Makes the rule `Lint.NoAssert`: the code has no `assert`.
///
/// Returns the rule. It has no setting. It reports each `assert` in the
/// files that it checks. A `let assert` is the rule `Lint.NoLetAssert`.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_assert}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoAssert`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_assert())
/// }
/// ```
pub fn no_assert() -> Rule {
  create_rule(
    name: "Lint.NoAssert",
    description: "The code has no assert.",
    check: OnModules(find_asserts),
  )
}

/// Makes the rule `Lint.NoAnonymousLogic`: the body of an anonymous
/// function is one call of a named function on plain values, such as
/// `fn() { send_count(result, limit) }`.
///
/// Returns the rule. It has no setting. A plain value runs no call: a name,
/// a literal, a field, a constructor or a record update that holds plain
/// values, a list or a tuple of them, or a function value. The rule reports
/// any other body: more than one statement, a block, a call in an argument
/// such as `fn(x) { f(g(x)) }`, a call before a pipe such as
/// `fn(x) { g(x) |> f }`, a pipe of two steps, or no call. It does not
/// report a body that uses a name from outside the function, because the
/// code does not show whether the team allows that closure, such as at the
/// start of a process. A `use` is not an anonymous function here.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_anonymous_logic.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_anonymous_logic}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoAnonymousLogic`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_anonymous_logic())
/// }
/// ```
pub fn no_anonymous_logic() -> Rule {
  create_rule(
    name: "Lint.NoAnonymousLogic",
    description: "The body of an anonymous function is one call.",
    check: OnModules(find_anonymous_logic),
  )
}

/// Makes the rule `Lint.NoKeptCapture`: a capture such as
/// `discount(_, percent)` goes straight to a function. It is not returned,
/// and no `let` keeps it.
///
/// Returns the rule. It has no setting. A capture is returned when it is the
/// last expression of a function, also in a branch of a `case` or a block
/// there.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_kept_capture.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_kept_capture}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoKeptCapture`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_kept_capture())
/// }
/// ```
pub fn no_kept_capture() -> Rule {
  create_rule(
    name: "Lint.NoKeptCapture",
    description: "A capture goes straight to a function.",
    check: OnModules(find_kept_captures),
  )
}

/// Makes the rule `Lint.NoHiddenUnusedParameter`: a private function has no
/// parameter that `_` hides, when each use of the function is a call.
///
/// Returns the rule. It has no setting. It reports a parameter such as
/// `_reason` of a private function when the module only calls the
/// function. When the module passes the function as a value, an interface
/// can need the parameter, so the rule says nothing. When the module has a
/// definition of the function for each `@target`, the calls are the same
/// for each one, so the rule says nothing.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_hidden_unused_parameter.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_hidden_unused_parameter}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoHiddenUnusedParameter`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_hidden_unused_parameter())
/// }
/// ```
pub fn no_hidden_unused_parameter() -> Rule {
  create_rule(
    name: "Lint.NoHiddenUnusedParameter",
    description: "A private function that the module only calls has no _ parameter.",
    check: OnModules(find_hidden_unused_parameters),
  )
}

/// Makes the rule `Functions.FewPaths`: a function that does more than
/// route has at most `max_paths` paths.
///
/// Returns the rule with the setting `max_paths`, at least 1. A path is the
/// function itself, plus one for each extra branch of a `case`, each `&&`
/// and each `||`, also in anonymous functions inside it. A function only
/// routes when its whole body is one `case`, its subject has no branches,
/// and each branch is one expression with no `case` in it and no block with
/// steps. Such a function can have any number of branches.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/few_paths.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{few_paths}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.FewPaths`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(few_paths(max_paths: 3))
/// }
/// ```
pub fn few_paths(max_paths max_paths: Int) -> Rule {
  create_rule(
    name: "Functions.FewPaths",
    description: "A function has at most `max_paths` paths, unless its whole body is one case with no branch in its subject, and each branch is one expression with no case and no block.",
    check: OnModules(find_many_paths),
  )
  |> set_int(max_paths_setting(), max_paths)
}

/// Makes the rule `Functions.MaxLines`: a function has at most `max_lines`
/// lines.
///
/// Returns the rule with the setting `max_lines`, at least 1. The lines go
/// from `fn` or `pub fn` to the closing `}`, also the empty ones. The doc
/// comment does not count.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/function_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{function_lines}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.MaxLines`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(function_lines(max_lines: 5))
/// }
/// ```
pub fn function_lines(max_lines max_lines: Int) -> Rule {
  create_rule(
    name: "Functions.MaxLines",
    description: "A function has at most `max_lines` lines.",
    check: OnModules(find_long_functions),
  )
  |> set_int(max_lines_setting(), max_lines)
}

/// Makes the rule `Files.MaxLines`: a file has at most `max_lines` lines.
///
/// Returns the rule with the setting `max_lines`, at least 1. Every line
/// counts, also the empty ones and the comments. The report is on the
/// first line over the limit.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/file_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{file_lines}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Files.MaxLines`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(file_lines(max_lines: 12))
/// }
/// ```
pub fn file_lines(max_lines max_lines: Int) -> Rule {
  create_rule(
    name: "Files.MaxLines",
    description: "A file has at most `max_lines` lines.",
    check: OnModules(find_long_files),
  )
  |> set_int(max_lines_setting(), max_lines)
}

/// Makes the rule `Lint.BannedCalls`: the code calls no function on the
/// list `calls`.
///
/// Returns the rule with the setting `calls`. An entry is a Gleam function,
/// `gleam/erlang/process.sleep`, all functions of a module,
/// `gleam/erlang/process`, or a function that an external function names,
/// in the form `persistent_term:put`. The rule reports a call through an
/// import, and an external function that names a function on the list. It
/// does not read Erlang or JavaScript files.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/banned_calls.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{banned_calls}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.BannedCalls`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(banned_calls(calls: ["gleam/io", "gleam/string.inspect"]))
/// }
/// ```
pub fn banned_calls(calls calls: List(String)) -> Rule {
  create_rule(
    name: "Lint.BannedCalls",
    description: "The code calls no function on the list.",
    check: OnModules(find_banned_calls),
  )
  |> set_texts(calls_setting(), calls)
}

/// Makes the rule `Lint.NoCopiedFunction`: no two functions of a module have
/// the same parameter types, the same result type and the same body.
///
/// Returns the rule with the setting `min_body_nodes`, at least 1. The rule
/// compares two functions only when each body has at least that many nodes
/// of the syntax tree: each expression, each pattern, each shorthand field
/// and each `let`, `use` and `assert`, at every level. Other names for the
/// parameters do not hide a pair. It compares only functions with a type on
/// each parameter and a result type, and only in one module, because the
/// same name can mean another function in another module. It reports the
/// second function, with the count of nodes. A body of only `todo` holds no
/// code yet, so it is not compared. Two definitions of one name, each for
/// its own `@target`, are not compared.
///
/// Small bodies often state two facts that are the same today, such as two
/// limits that are both `10`. Pick the count below which your team says
/// two bodies can be two facts; the section of the rule in docs/rules.md
/// shows six pairs with their counts. No count makes each report one piece
/// of logic, so a report says that two functions are the same, and a
/// person decides.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_copied_function.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_copied_function}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Lint.NoCopiedFunction`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_copied_function(min_body_nodes: 12))
/// }
/// ```
pub fn no_copied_function(min_body_nodes min_body_nodes: Int) -> Rule {
  create_rule(
    name: "Lint.NoCopiedFunction",
    description: "No two functions have the same types and the same body.",
    check: OnModules(find_copied_functions),
  )
  |> set_int(min_body_nodes_setting(), min_body_nodes)
}

/// Makes the rule `Types.MaxBoolFields`: a constructor of a type has at most
/// `max_fields` fields of the type `Bool`.
///
/// Returns the rule with the setting `max_fields`, at least 0. It counts the
/// fields of each constructor apart.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/bool_fields.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{bool_fields}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Types.MaxBoolFields`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(bool_fields(max_fields: 2))
/// }
/// ```
pub fn bool_fields(max_fields max_fields: Int) -> Rule {
  create_rule(
    name: "Types.MaxBoolFields",
    description: "A constructor has at most `max_fields` Bool fields.",
    check: OnModules(find_bool_fields),
  )
  |> set_int(max_fields_setting(), max_fields)
}

/// Makes the rule `Types.NoPairedOptions`: two `Option` fields of an opaque
/// or private type are not both set or both empty at each place that builds
/// it.
///
/// Returns the rule. It has no setting. Only the module can build an opaque
/// or a private type, so the rule sees each place. A place that gives a
/// variable, or a record update that sets one of the two fields, can be
/// either, so the rule then says nothing about the pair.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_paired_options.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_paired_options}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Types.NoPairedOptions`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_paired_options())
/// }
/// ```
pub fn no_paired_options() -> Rule {
  create_rule(
    name: "Types.NoPairedOptions",
    description: "No two Option fields of a private or opaque type are both set or both empty at each place that builds it.",
    check: OnModules(find_paired_options),
  )
}

/// Makes the rule `Functions.NoFixedOption`: each call of a private function
/// does not give the same kind of value to an `Option` parameter.
///
/// Returns the rule. It has no setting. It reports a parameter with the type
/// `Option` when each call gives `Some`, or each call gives `None`. Only
/// the module can call a private function, so the rule sees each call. When
/// the module passes the function as a value, or has a definition of it for
/// each `@target`, the rule says nothing.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_fixed_option.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_fixed_option}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.NoFixedOption`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_fixed_option())
/// }
/// ```
pub fn no_fixed_option() -> Rule {
  create_rule(
    name: "Functions.NoFixedOption",
    description: "No Option parameter gets the same kind of value from each call.",
    check: OnModules(find_fixed_options),
  )
}

/// Makes the rule `Functions.NoFixedText`: a private function with a `case`
/// on a parameter does not get a fixed text for it from each call.
///
/// Returns the rule. It has no setting. It reports a parameter when each
/// call of the private function gives a string literal for it, and the
/// function uses it only as the subject of a `case` whose patterns are
/// texts or `_`. Such a text only picks a branch, and a typo in it compiles.
/// A text that the function also writes, such as a label for people, is
/// not reported. When the module passes the function as a value, or has
/// another definition with its name, the rule says nothing.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_fixed_text.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_fixed_text}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.NoFixedText`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_fixed_text())
/// }
/// ```
pub fn no_fixed_text() -> Rule {
  create_rule(
    name: "Functions.NoFixedText",
    description: "No parameter that only picks a branch of a case gets a fixed text from each call.",
    check: OnModules(find_fixed_texts),
  )
}

/// Makes the rule `Functions.ClientPlace`: a parameter of a type on the list
/// `types`, such as a connection, is the first parameter, or the last one
/// without a label.
///
/// Returns the rule with the setting `types`: the names of the types, such
/// as `Connection`. The rule checks a function with exactly one parameter
/// of such a type, and only a parameter with a type written on it.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/client_place.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{client_place}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.ClientPlace`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(client_place(types: ["Connection"]))
/// }
/// ```
pub fn client_place(types types: List(String)) -> Rule {
  create_rule(
    name: "Functions.ClientPlace",
    description: "A client is the first parameter, or the last one without a label.",
    check: OnModules(find_client_places),
  )
  |> set_texts(types_setting(), types)
  |> set_client_place(FirstOrLast)
}

/// Makes the rule `Functions.BoolPrefix`: a function whose name starts with
/// one of `prefixes`, such as `is_`, writes its return type, and that type
/// is `Bool`.
///
/// Returns the rule with the setting `prefixes`. It checks each function,
/// public and private. It reads the type that is written, so a function
/// with no return type gets a problem, and so does an alias of `Bool`,
/// such as `Flag`: give that function an exception with a reason. It
/// takes `Bool`, `gleam.Bool` and a name from `import gleam.{type Bool as
/// Flag}` as `Bool`. A module that makes or imports another type named
/// `Bool` gets a problem for it.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/bool_prefix.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{bool_prefix}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.BoolPrefix`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(bool_prefix(prefixes: ["is_", "has_"]))
/// }
/// ```
pub fn bool_prefix(prefixes prefixes: List(String)) -> Rule {
  create_rule(
    name: "Functions.BoolPrefix",
    description: "A function whose name starts with a listed prefix returns a written Bool.",
    check: OnModules(find_bool_prefixes),
  )
  |> set_texts(get_prefixes_setting(), prefixes)
}

/// Makes the rule `Functions.WrittenReturnType`: each public function
/// writes its return type.
///
/// Returns the rule. It has no setting. A private function, and a
/// function in a test, can leave the type out.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/written_return_type.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{written_return_type}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Functions.WrittenReturnType`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(written_return_type())
/// }
/// ```
pub fn written_return_type() -> Rule {
  create_rule(
    name: "Functions.WrittenReturnType",
    description: "Each public function writes its return type.",
    check: OnModules(find_unwritten_returns),
  )
}

/// Sets the place where `Functions.ClientPlace` lets the client be.
///
/// Returns the rule. With `LastOnly`, `close(connection: Connection, timeout:
/// Int)` gets a problem, because the connection is first and not last.
///
/// ### Need the client last <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/client_place_last.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, type RuleProblem}
/// import dream_quality/rules/code.{
///   type ClientPlace, LastOnly, client_place, get_client_place, set_client_place,
/// }
///
/// /// The rule `Functions.ClientPlace` that needs the connection last.
/// pub fn create_last_rule() -> Rule {
///   client_place(types: ["Connection"])
///   |> set_client_place(LastOnly)
/// }
///
/// /// Ok(LastOnly) for `create_last_rule()`, and Ok(FirstOrLast) for a rule
/// /// that kept the default.
/// pub fn get_place(rule: Rule) -> Result(ClientPlace, RuleProblem) {
///   get_client_place(rule)
/// }
/// ```
pub fn set_client_place(rule: Rule, place: ClientPlace) -> Rule {
  set_texts(rule, setting: get_place_setting(), value: [format_place(place)])
}

/// Gets the place where `Functions.ClientPlace` lets the client be.
///
/// Returns the place, `FirstOrLast` for a rule that `set_client_place`
/// never changed, or the `SettingValueUnknown` of a value that is not
/// `first`, `last` or `both`, also for a rule without the setting.
///
/// ### Need the client last <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/client_place_last.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, type RuleProblem}
/// import dream_quality/rules/code.{
///   type ClientPlace, LastOnly, client_place, get_client_place, set_client_place,
/// }
///
/// /// The rule `Functions.ClientPlace` that needs the connection last.
/// pub fn create_last_rule() -> Rule {
///   client_place(types: ["Connection"])
///   |> set_client_place(LastOnly)
/// }
///
/// /// Ok(LastOnly) for `create_last_rule()`, and Ok(FirstOrLast) for a rule
/// /// that kept the default.
/// pub fn get_place(rule: Rule) -> Result(ClientPlace, RuleProblem) {
///   get_client_place(rule)
/// }
/// ```
pub fn get_client_place(rule: Rule) -> Result(ClientPlace, RuleProblem) {
  find_rule_choice(rule, get_place_choices())
}

fn max_depth_setting() -> IntSetting {
  create_int_setting(
    name: "max_depth",
    description: "The most levels of case inside one another.",
    default: 1,
    minimum: 1,
  )
}

fn find_nested_cases(files: Files, settings: Settings) -> List(Finding) {
  let max_depth = get_int(settings, max_depth_setting())
  list.flat_map(get_files(files), find_nested_cases_in_file(_, max_depth))
}

fn find_nested_cases_in_file(file: File, max_depth: Int) -> List(Finding) {
  walk_case_sites(get_syntax(file))
  |> get_nested_case_spans(max_depth)
  |> list.map(create_finding(
    file,
    at: _,
    message: "case nested inside case, factor it into a helper",
  ))
}

fn find_dropped_reasons(files: Files, _settings: Settings) -> List(Finding) {
  list.flat_map(get_files(files), find_dropped_reasons_in_file)
}

fn find_dropped_reasons_in_file(file: File) -> List(Finding) {
  get_dropped_reason_spans(get_syntax(file))
  |> list.map(create_finding(
    file,
    at: _,
    message: "This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`.",
  ))
}

fn max_unlabelled_setting() -> IntSetting {
  create_int_setting(
    name: "max_unlabelled",
    description: "The most parameters without a label in one function.",
    default: 2,
    minimum: 0,
  )
}

fn find_unlabelled_parameters(
  files: Files,
  settings: Settings,
) -> List(Finding) {
  let max_unlabelled = get_int(settings, max_unlabelled_setting())
  list.flat_map(get_files(files), find_unlabelled_parameters_in_file(
    _,
    max_unlabelled,
  ))
}

fn find_unlabelled_parameters_in_file(
  file: File,
  max_unlabelled: Int,
) -> List(Finding) {
  get_syntax(file).functions
  |> sort(compare_function_places)
  |> list.filter_map(find_unlabelled_parameters_in_function(
    file: file,
    definition: _,
    most: max_unlabelled,
  ))
}

fn find_unlabelled_parameters_in_function(
  file file: File,
  definition definition: Definition(Function),
  most max_unlabelled: Int,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let count = list.count(function.parameters, is_unlabelled)
  case count > max_unlabelled {
    True ->
      Ok(create_finding(
        file,
        at: function.location,
        message: format_unlabelled_message(function.name, count, max_unlabelled),
      ))
    False -> Error(Nil)
  }
}

fn is_unlabelled(parameter: FunctionParameter) -> Bool {
  parameter.label == None
}

fn format_unlabelled_message(
  name name: String,
  count count: Int,
  most most: Int,
) -> String {
  name
  <> " has "
  <> int.to_string(count)
  <> " parameters without a label, the most is "
  <> int.to_string(most)
  <> ": label them, or take a record"
}

fn find_panics(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_expressions(
    _,
    match: get_panic_span,
    message: "panic stops the program: return a Result",
  ))
}

fn get_panic_span(expression: Expression) -> Result(Span, Nil) {
  case expression {
    Panic(location:, ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn find_todos(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_expressions(
    _,
    match: get_todo_span,
    message: "todo crashes when the code runs: write the code, or leave the function out",
  ))
}

fn get_todo_span(expression: Expression) -> Result(Span, Nil) {
  case expression {
    Todo(location:, ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn find_echoes(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_file_echoes)
}

fn find_file_echoes(file: File) -> List(Finding) {
  let module = get_syntax(file)
  let context = get_echo_context(module, source: get_source(file))
  walk_module_expressions(module)
  |> filter_map(get_echo_parts)
  |> map(create_echo_finding(_, file:, context:))
}

fn create_echo_finding(
  parts: EchoParts,
  file file: File,
  context context: EchoContext,
) -> Finding {
  let finding =
    create_finding(
      file,
      at: parts.location,
      message: "echo prints the file and the line into the program: remove it, or use io.println for real output",
    )
  case get_echo_fix(parts, path: get_path(file), context:) {
    Ok(fix) -> add_fix(finding, fix)
    Error(Nil) -> finding
  }
}

fn find_let_asserts(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_statements(
    _,
    match: get_let_assert_span,
    message: "let assert crashes when the value has another shape: use a case, and return a Result",
  ))
}

fn get_let_assert_span(statement: Statement) -> Result(Span, Nil) {
  case statement {
    Assignment(location:, kind: LetAssert(..), ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn find_asserts(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_statements(
    _,
    match: get_assert_span,
    message: "assert crashes when the condition is false: return a Result",
  ))
}

fn get_assert_span(statement: Statement) -> Result(Span, Nil) {
  case statement {
    Assert(location:, ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn find_expressions(
  file: File,
  match match: fn(Expression) -> Result(Span, Nil),
  message message: String,
) -> List(Finding) {
  get_syntax(file)
  |> walk_module_expressions
  |> filter_map(match)
  |> map(create_finding(file, at: _, message:))
}

fn find_statements(
  file: File,
  match match: fn(Statement) -> Result(Span, Nil),
  message message: String,
) -> List(Finding) {
  get_syntax(file)
  |> walk_module_statements
  |> filter_map(match)
  |> map(create_finding(file, at: _, message:))
}

fn find_anonymous_logic(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_expressions(
    _,
    match: get_logic_function_span,
    message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
  ))
}

fn get_logic_function_span(expression: Expression) -> Result(Span, Nil) {
  case expression {
    Fn(location:, body: [Expression(single)], ..) ->
      get_span_unless_call(single, location)
    Fn(location:, ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn get_span_unless_call(body: Expression, at: Span) -> Result(Span, Nil) {
  case is_one_call(body) {
    True -> Error(Nil)
    False -> Ok(at)
  }
}

fn is_one_call(expression: Expression) -> Bool {
  case expression {
    Call(function: Variable(..), arguments:, ..)
    | Call(function: FieldAccess(..), arguments:, ..) ->
      all(arguments, is_plain_field)
    BinaryOperator(name: Pipe, left:, right:, ..) ->
      is_plain_value(left) && is_piped_call(right)
    _ -> False
  }
}

fn is_piped_call(expression: Expression) -> Bool {
  case expression {
    Variable(..) | FieldAccess(..) -> True
    Call(..) -> is_one_call(expression)
    FnCapture(function: Variable(..), arguments_before:, arguments_after:, ..)
    | FnCapture(
        function: FieldAccess(..),
        arguments_before:,
        arguments_after:,
        ..,
      ) -> all(append(arguments_before, arguments_after), is_plain_field)
    _ -> False
  }
}

/// A value that runs no call of a function: a name, a literal, a field of
/// one, a constructor or a record update of such values, or a function
/// value, which the rule checks on its own.
fn is_plain_value(expression: Expression) -> Bool {
  case expression {
    Variable(..) | Int(..) | Float(..) | String(..) | Fn(..) -> True
    FieldAccess(container:, ..) -> is_plain_value(container)
    TupleIndex(tuple:, ..) -> is_plain_value(tuple)
    Tuple(elements:, ..) | List(elements:, rest: None, ..) ->
      all(elements, is_plain_value)
    List(elements:, rest: Some(rest), ..) ->
      all([rest, ..elements], is_plain_value)
    Call(function:, arguments:, ..) ->
      is_constructor(function) && all(arguments, is_plain_field)
    FnCapture(arguments_before:, arguments_after:, ..) ->
      all(append(arguments_before, arguments_after), is_plain_field)
    RecordUpdate(record:, fields:, ..) ->
      is_plain_value(record) && all(fields, is_plain_update_field)
    _ -> False
  }
}

fn is_plain_field(field: Field(Expression)) -> Bool {
  case field {
    LabelledField(item:, ..) | UnlabelledField(item) -> is_plain_value(item)
    ShorthandField(..) -> True
  }
}

fn is_plain_update_field(field: RecordUpdateField(Expression)) -> Bool {
  case field.item {
    Some(item) -> is_plain_value(item)
    None -> True
  }
}

/// A constructor starts with a capital letter, alone or after the name of
/// its module.
fn is_constructor(function: Expression) -> Bool {
  case function {
    Variable(name:, ..) | FieldAccess(label: name, ..) -> is_capitalized(name)
    _ -> False
  }
}

fn is_capitalized(name: String) -> Bool {
  let first = slice(name, 0, 1)
  first != "" && is_upper_only(first)
}

/// Whether the letter is in upper case, and has a lower case.
fn is_upper_only(letter: String) -> Bool {
  letter == uppercase(letter) && letter != lowercase(letter)
}

fn find_kept_captures(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_kept_captures_in_file)
}

fn find_kept_captures_in_file(file: File) -> List(Finding) {
  let module = get_syntax(file)
  let bodies =
    append(
      map(module.functions, get_function_statements),
      filter_map(walk_module_expressions(module), get_fn_body),
    )
  append(
    bodies
      |> flat_map(get_tail_captures)
      |> map(create_finding(
        file,
        at: _,
        message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
      )),
    walk_module_statements(module)
      |> filter_map(get_let_capture)
      |> map(create_finding(
        file,
        at: _,
        message: "a let keeps this capture, so it is a closure: pass it straight to a function",
      )),
  )
}

fn get_function_statements(
  definition: Definition(Function),
) -> List(Statement) {
  definition.definition.body
}

fn get_fn_body(expression: Expression) -> Result(List(Statement), Nil) {
  case expression {
    Fn(body:, ..) -> Ok(body)
    _ -> Error(Nil)
  }
}

fn get_tail_captures(body: List(Statement)) -> List(Span) {
  case last(body) {
    Ok(Expression(tail)) -> get_tail_expression_captures(tail)
    Ok(_) | Error(Nil) -> []
  }
}

fn get_tail_expression_captures(expression: Expression) -> List(Span) {
  case expression {
    FnCapture(location:, ..) -> [location]
    Case(clauses:, ..) -> flat_map(clauses, get_clause_tail_captures)
    Block(statements:, ..) -> get_tail_captures(statements)
    _ -> []
  }
}

fn get_clause_tail_captures(clause: Clause) -> List(Span) {
  get_tail_expression_captures(clause.body)
}

fn get_let_capture(statement: Statement) -> Result(Span, Nil) {
  case statement {
    Assignment(value: FnCapture(location:, ..), ..) -> Ok(location)
    _ -> Error(Nil)
  }
}

fn find_hidden_unused_parameters(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_hidden_unused_parameters_in_file)
}

fn find_hidden_unused_parameters_in_file(file: File) -> List(Finding) {
  let module = get_syntax(file)
  let uses = create_use_count(module)
  module.functions
  |> filter(is_only_called(_, uses))
  |> flat_map(create_hidden_parameter_findings(file, _))
}

fn create_use_count(module: Module) -> UseCount {
  let expressions = walk_module_expressions(module)
  UseCount(
    variables: filter_map(expressions, get_variable_name),
    called: expressions
      |> get_full_calls
      |> filter_map(get_called_variable_name),
    functions: module.functions,
  )
}

fn get_called_variable_name(call: FullCall) -> Result(String, Nil) {
  get_variable_name(call.function)
}

/// Whether the function is private, has a body, has no other definition
/// for another target, and each use of its name in the module is a call.
fn is_only_called(definition: Definition(Function), uses: UseCount) -> Bool {
  is_private_local(definition, uses)
  && is_called_at_each_use(definition.definition.name, uses)
}

/// A private function that the module defines once, with a body.
fn is_private_local(definition: Definition(Function), uses: UseCount) -> Bool {
  definition.definition.publicity == Private
  && is_local_definition(definition, uses)
}

fn is_local_definition(
  definition: Definition(Function),
  uses: UseCount,
) -> Bool {
  !is_external(definition) && is_only_definition(definition, uses.functions)
}

/// Each use of the name is a call.
fn is_called_at_each_use(name: String, uses: UseCount) -> Bool {
  list.count(uses.variables, is_text(_, name))
  == list.count(uses.called, is_text(_, name))
}

fn is_text(text: String, expected: String) -> Bool {
  text == expected
}

fn create_hidden_parameter_findings(
  file: File,
  definition: Definition(Function),
) -> List(Finding) {
  let function = definition.definition
  function.parameters
  |> filter_map(get_discarded_name)
  |> map(create_hidden_parameter_finding(file, function, _))
}

fn get_discarded_name(parameter: FunctionParameter) -> Result(String, Nil) {
  case parameter.name {
    Discarded(name) -> Ok("_" <> name)
    Named(..) -> Error(Nil)
  }
}

fn create_hidden_parameter_finding(
  file: File,
  function: Function,
  name name: String,
) -> Finding {
  create_finding(
    file,
    at: function.location,
    message: name
      <> " is never used, and each use of "
      <> function.name
      <> " is a call: remove the parameter from "
      <> function.name
      <> " and from each call",
  )
}

fn max_paths_setting() -> IntSetting {
  create_int_setting(
    name: "max_paths",
    description: "The most paths in a function that does more than route.",
    default: 1,
    minimum: 1,
  )
}

fn find_many_paths(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, max_paths_setting())
  flat_map(get_files(files), find_many_paths_in_file(_, most))
}

fn find_many_paths_in_file(file: File, most: Int) -> List(Finding) {
  get_syntax(file).functions
  |> filter_map(find_many_paths_in_function(file, _, most))
}

fn find_many_paths_in_function(
  file: File,
  definition: Definition(Function),
  most most: Int,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let count = count_paths(function)
  use <- guard(count > most && !is_router(function))
  use part <- try(get_largest_part(function))
  Ok(create_finding(
    file,
    at: function.location,
    message: function.name
      <> " has "
      <> to_string(count)
      <> " paths and does more than route, the most is "
      <> to_string(most)
      <> ": move the "
      <> describe_part(part)
      <> " at line "
      <> get_line_text(file, part.at)
      <> " into a function of its own",
  ))
}

fn describe_part(part: Part) -> String {
  case part {
    CasePart(..) -> "case"
    ConditionPart(..) -> "condition"
  }
}

fn get_line_text(file: File, at: Span) -> String {
  to_string(get_line(file, at.start))
}

fn get_line(file: File, byte: Int) -> Int {
  get_line_number(get_source(file), byte)
}

fn max_lines_setting() -> IntSetting {
  create_int_setting(
    name: "max_lines",
    description: "The most lines.",
    default: 1,
    minimum: 1,
  )
}

fn find_long_functions(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, max_lines_setting())
  flat_map(get_files(files), find_long_functions_in_file(_, most))
}

fn find_long_functions_in_file(file: File, most: Int) -> List(Finding) {
  get_syntax(file).functions
  |> filter_map(find_long_function(file, _, most))
}

fn find_long_function(
  file: File,
  definition: Definition(Function),
  most most: Int,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let count =
    get_source(file)
    |> get_utf8_slice(
      start: function.location.start,
      length: function.location.end - function.location.start,
    )
    |> count_line_breaks
    |> add(1)
  case count > most {
    True ->
      Ok(create_finding(
        file,
        at: function.location,
        message: function.name
          <> " has "
          <> to_string(count)
          <> " lines, the most is "
          <> to_string(most)
          <> ": move a step into a function of its own",
      ))
    False -> Error(Nil)
  }
}

fn find_long_files(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, max_lines_setting())
  filter_map(get_files(files), find_long_file(_, most))
}

fn find_long_file(file: File, most: Int) -> Result(Finding, Nil) {
  let count =
    get_source(file)
    |> trim_end
    |> count_line_breaks
    |> add(1)
  case count > most {
    True ->
      Ok(create_line_finding(
        file,
        line: most + 1,
        message: "this file has "
          <> to_string(count)
          <> " lines, the most is "
          <> to_string(most)
          <> ": move a part with its own job into a module of its own",
      ))
    False -> Error(Nil)
  }
}

fn calls_setting() -> TextsSetting {
  create_texts_setting(
    name: "calls",
    description: "The functions and the modules that the code must not call.",
    default: [],
  )
}

fn find_banned_calls(files: Files, settings: Settings) -> List(Finding) {
  let calls = get_texts(settings, calls_setting())
  flat_map(get_files(files), find_banned_calls_in_file(_, calls))
}

fn find_banned_calls_in_file(file: File, calls: List(String)) -> List(Finding) {
  let module = get_syntax(file)
  let table = create_import_table(module, walk_bound_names(module))
  append(
    walk_module_expressions(module)
      |> filter_map(get_call_site)
      |> filter_map(find_banned_call(file, table, _, calls)),
    flat_map(module.functions, find_banned_externals(file, _, calls)),
  )
}

fn find_banned_call(
  file: File,
  table: ImportTable,
  site site: CallSite,
  calls calls: List(String),
) -> Result(Finding, Nil) {
  use target <- try(get_target(table, site.function))
  case is_listed(target, calls, separator: ".") {
    True ->
      Ok(create_finding(
        file,
        at: site.at,
        message: "this code calls "
          <> target.module
          <> "."
          <> target.name
          <> ", which your standards ban: remove the call",
      ))
    False -> Error(Nil)
  }
}

fn find_banned_externals(
  file: File,
  definition: Definition(Function),
  calls calls: List(String),
) -> List(Finding) {
  get_external_targets(definition)
  |> filter(is_listed(_, calls, separator: ":"))
  |> map(create_external_finding(file, definition, _))
}

fn create_external_finding(
  file: File,
  definition: Definition(Function),
  target target: Target,
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "this external function calls "
      <> target.module
      <> ":"
      <> target.name
      <> ", which your standards ban: remove it",
  )
}

fn min_body_nodes_setting() -> IntSetting {
  create_int_setting(
    name: "min_body_nodes",
    description: "The fewest nodes of the syntax tree in a body that the rule compares.",
    default: 12,
    minimum: 1,
  )
}

fn find_copied_functions(files: Files, settings: Settings) -> List(Finding) {
  let least = get_int(settings, min_body_nodes_setting())
  flat_map(get_files(files), find_copied_functions_in_file(_, least))
}

fn find_copied_functions_in_file(file: File, least: Int) -> List(Finding) {
  let source = get_source(file)
  let functions =
    get_syntax(file).functions |> filter(has_enough_nodes(_, least))
  let shapes = map(functions, get_shape)
  functions
  |> filter(has_shared_shape(_, shapes))
  |> sort(compare_function_places)
  |> filter_map(get_keyed_function(source, _))
  |> find_copies(file, [], _)
}

/// Whether the body has at least the fewest nodes that the rule compares.
fn has_enough_nodes(definition: Definition(Function), least: Int) -> Bool {
  get_node_count(definition.definition) >= least
}

/// Whether another function has the same shape. Only such a function can
/// be a copy, so the rule makes the key of no other function.
fn has_shared_shape(
  definition: Definition(Function),
  shapes: List(Shape),
) -> Bool {
  let shape = get_shape(definition)
  list.count(shapes, is_same_shape(_, shape)) > 1
}

fn is_same_shape(other: Shape, shape: Shape) -> Bool {
  other == shape
}

fn get_keyed_function(
  source: String,
  definition: Definition(Function),
) -> Result(#(String, Function), Nil) {
  get_copy_key(source, definition)
  |> result.map(pair_key(_, definition.definition))
}

fn pair_key(key: String, function: Function) -> #(String, Function) {
  #(key, function)
}

fn find_copies(
  file: File,
  seen: List(#(String, Function)),
  rest rest: List(#(String, Function)),
) -> List(Finding) {
  case rest {
    [] -> []
    [#(key, function), ..rest] ->
      append(
        find_copy(file, seen, key, function),
        find_copies(file, [#(key, function), ..seen], rest),
      )
  }
}

fn find_copy(
  file: File,
  seen: List(#(String, Function)),
  key key: String,
  function function: Function,
) -> List(Finding) {
  case key_find(seen, key) {
    Ok(original) if original.name != function.name -> [
      create_copy_finding(file, function, original),
    ]
    Ok(_) | Error(Nil) -> []
  }
}

fn create_copy_finding(
  file: File,
  copy: Function,
  original original: Function,
) -> Finding {
  create_finding(
    file,
    at: copy.location,
    message: copy.name
      <> " has the same parameter types and result type as "
      <> original.name
      <> " at line "
      <> get_line_text(file, original.location)
      <> ", and the same body of "
      <> to_string(get_node_count(copy))
      <> " nodes when the parameters have the same names",
  )
}

fn max_fields_setting() -> IntSetting {
  create_int_setting(
    name: "max_fields",
    description: "The most Bool fields in one constructor.",
    default: 0,
    minimum: 0,
  )
}

fn find_bool_fields(files: Files, settings: Settings) -> List(Finding) {
  let most = get_int(settings, max_fields_setting())
  flat_map(get_files(files), find_bool_fields_in_file(_, most))
}

fn find_bool_fields_in_file(file: File, most: Int) -> List(Finding) {
  get_syntax(file).custom_types
  |> flat_map(find_bool_fields_in_type(file, _, most))
}

fn find_bool_fields_in_type(
  file: File,
  definition: Definition(CustomType),
  most most: Int,
) -> List(Finding) {
  let custom_type = definition.definition
  filter_map(custom_type.variants, find_bool_fields_in_variant(
    file,
    custom_type.location,
    _,
    most,
  ))
}

fn find_bool_fields_in_variant(
  file: File,
  at: Span,
  variant variant: Variant,
  most most: Int,
) -> Result(Finding, Nil) {
  let count = list.count(variant.fields, is_bool_field)
  case count > most {
    True ->
      Ok(create_finding(
        file,
        at:,
        message: variant.name
          <> " has "
          <> to_string(count)
          <> " Bool fields, the most is "
          <> to_string(most)
          <> ": make the states a type of their own",
      ))
    False -> Error(Nil)
  }
}

fn is_bool_field(field: VariantField) -> Bool {
  case field.item {
    NamedType(name: "Bool", module: None, parameters: [], ..) -> True
    _ -> False
  }
}

fn find_paired_options(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_paired_options_in_file)
}

fn find_paired_options_in_file(file: File) -> List(Finding) {
  let module = get_syntax(file)
  let expressions = walk_module_expressions(module)
  module.custom_types
  |> filter(is_closed_type)
  |> flat_map(get_located_variants)
  |> flat_map(find_paired_options_in_variant(file, _, expressions))
}

fn is_closed_type(definition: Definition(CustomType)) -> Bool {
  let custom_type = definition.definition
  custom_type.opaque_ || custom_type.publicity == Private
}

fn get_located_variants(
  definition: Definition(CustomType),
) -> List(#(Span, Variant)) {
  map(definition.definition.variants, pair_span(
    definition.definition.location,
    _,
  ))
}

fn pair_span(at: Span, variant: Variant) -> #(Span, Variant) {
  #(at, variant)
}

fn find_paired_options_in_variant(
  file: File,
  located: #(Span, Variant),
  expressions expressions: List(Expression),
) -> List(Finding) {
  let #(at, variant) = located
  let labels = map(variant.fields, get_variant_label)
  let options =
    filter_map(index_map(variant.fields, pair_index), get_option_label)
  case get_builds(variant.name, labels, expressions) {
    Ok([_, ..] as builds) ->
      options
      |> get_pairs
      |> filter(is_paired(_, builds))
      |> map(create_paired_finding(file, at, variant.name, _))
    Ok([]) | Error(Nil) -> []
  }
}

fn get_variant_label(field: VariantField) -> String {
  case field {
    LabelledVariantField(label:, ..) -> label
    UnlabelledVariantField(..) -> ""
  }
}

fn pair_index(field: VariantField, index: Int) -> #(VariantField, Int) {
  #(field, index)
}

fn get_option_label(
  indexed: #(VariantField, Int),
) -> Result(#(String, Int), Nil) {
  case indexed.0 {
    LabelledVariantField(label:, item: NamedType(name: "Option", ..)) ->
      Ok(#(label, indexed.1))
    _ -> Error(Nil)
  }
}

fn get_pairs(items: List(item)) -> List(#(item, item)) {
  case items {
    [] -> []
    [first, ..rest] -> append(map(rest, pair_with(first, _)), get_pairs(rest))
  }
}

fn pair_with(first: item, second: item) -> #(item, item) {
  #(first, second)
}

/// Each place that builds the constructor, or an error when a use of the
/// name is not a call: then the rule cannot see what each place gives.
fn get_builds(
  name: String,
  labels: List(String),
  expressions expressions: List(Expression),
) -> Result(List(Build), Nil) {
  let calls =
    expressions
    |> get_full_calls
    |> filter(is_call_of(_, name))
  let updates = filter_map(expressions, get_update_build(_, name))
  let uses =
    list.count(filter_map(expressions, get_variable_name), is_text(_, name))
  case uses == length(calls) {
    True -> Ok(append(map(calls, get_call_build(_, labels)), updates))
    False -> Error(Nil)
  }
}

fn is_call_of(call: FullCall, name: String) -> Bool {
  get_variable_name(call.function) == Ok(name)
}

fn get_call_build(call: FullCall, labels: List(String)) -> Build {
  Build(
    given: labels
    |> index_map(pair_label_index)
    |> map(get_given_field(_, labels, call.arguments)),
  )
}

fn pair_label_index(label: String, index: Int) -> #(String, Int) {
  #(label, index)
}

fn get_given_field(
  indexed: #(String, Int),
  labels: List(String),
  arguments arguments: List(Field(Expression)),
) -> #(String, Given) {
  let #(label, index) = indexed
  #(label, get_given(get_argument_at(labels:, arguments:, index:)))
}

fn get_given(argument: Result(Expression, Nil)) -> Given {
  case argument {
    Ok(Call(function: Variable(name: "Some", ..), ..))
    | Ok(Call(function: FieldAccess(label: "Some", ..), ..)) -> GivenSome
    Ok(Variable(name: "None", ..)) | Ok(FieldAccess(label: "None", ..)) ->
      GivenNone
    _ -> GivenOther
  }
}

fn get_update_build(
  expression: Expression,
  name: String,
) -> Result(Build, Nil) {
  case expression {
    RecordUpdate(module: None, constructor:, fields:, ..)
      if constructor == name
    -> Ok(Build(given: map(fields, get_update_given)))
    _ -> Error(Nil)
  }
}

fn get_update_given(field: RecordUpdateField(Expression)) -> #(String, Given) {
  #(field.label, get_given(to_result(field.item, Nil)))
}

fn is_paired(
  pair: #(#(String, Int), #(String, Int)),
  builds: List(Build),
) -> Bool {
  let #(#(first, _), #(second, _)) = pair
  all(builds, gives_same(_, first, second))
}

fn gives_same(build: Build, first: String, second second: String) -> Bool {
  case key_find(build.given, first), key_find(build.given, second) {
    Ok(GivenSome), Ok(GivenSome) | Ok(GivenNone), Ok(GivenNone) -> True
    _, _ -> False
  }
}

fn create_paired_finding(
  file: File,
  at: Span,
  constructor constructor: String,
  pair pair: #(#(String, Int), #(String, Int)),
) -> Finding {
  let #(#(first, _), #(second, _)) = pair
  create_finding(
    file,
    at:,
    message: "each place that builds "
      <> constructor
      <> " sets both "
      <> first
      <> " and "
      <> second
      <> ", or leaves both empty: put them together in one Option of a type of their own",
  )
}

fn find_fixed_options(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_fixed_arguments_in_file(
    _,
    find: find_fixed_option,
  ))
}

/// Runs `find` on each parameter of each private function that the module
/// only calls, with the argument of each call for that parameter.
fn find_fixed_arguments_in_file(
  file: File,
  find find: fn(Function, Int, List(Result(Expression, Nil))) ->
    Result(String, Nil),
) -> List(Finding) {
  let module = get_syntax(file)
  let uses = create_use_count(module)
  let calls = get_full_calls(walk_module_expressions(module))
  module.functions
  |> filter(is_only_called(_, uses))
  |> flat_map(find_fixed_arguments(file, _, calls, find))
}

fn find_fixed_arguments(
  file: File,
  definition: Definition(Function),
  calls calls: List(FullCall),
  find find: fn(Function, Int, List(Result(Expression, Nil))) ->
    Result(String, Nil),
) -> List(Finding) {
  let function = definition.definition
  let own_calls = filter(calls, is_call_of(_, function.name))
  let labels = map(function.parameters, get_parameter_label)
  case own_calls {
    [] -> []
    _ ->
      labels
      |> index_map(pair_label_index)
      |> map(get_parameter_arguments(_, own_calls, labels))
      |> filter_map(find_fixed_argument(function, _, find))
      |> map(create_finding(file, at: function.location, message: _))
  }
}

fn get_parameter_label(parameter: FunctionParameter) -> String {
  unwrap(parameter.label, "")
}

fn get_parameter_arguments(
  indexed: #(String, Int),
  calls: List(FullCall),
  labels labels: List(String),
) -> #(Int, List(Result(Expression, Nil))) {
  let index = indexed.1
  #(index, map(calls, get_call_argument(_, labels, index)))
}

fn get_call_argument(
  call: FullCall,
  labels: List(String),
  index index: Int,
) -> Result(Expression, Nil) {
  get_argument_at(labels:, arguments: call.arguments, index:)
}

fn find_fixed_argument(
  function: Function,
  indexed: #(Int, List(Result(Expression, Nil))),
  find find: fn(Function, Int, List(Result(Expression, Nil))) ->
    Result(String, Nil),
) -> Result(String, Nil) {
  find(function, indexed.0, indexed.1)
}

fn find_fixed_option(
  function: Function,
  index: Int,
  arguments arguments: List(Result(Expression, Nil)),
) -> Result(String, Nil) {
  use parameter <- try(get_parameter_at(function, index))
  use <- guard_option_type(parameter)
  format_fixed_option(
    map(arguments, get_given),
    function_name: function.name,
    name: get_assignment_text(parameter.name),
  )
}

/// The message when each call gives None, or each call gives Some.
fn format_fixed_option(
  given: List(Given),
  function_name function_name: String,
  name name: String,
) -> Result(String, Nil) {
  case all(given, is_given(_, GivenNone)), all(given, is_given(_, GivenSome)) {
    True, _ ->
      Ok(
        "each call of "
        <> function_name
        <> " gives None for "
        <> name
        <> ": remove the parameter",
      )
    _, True ->
      Ok(
        "each call of "
        <> function_name
        <> " gives Some for "
        <> name
        <> ": take the value without Option",
      )
    False, False -> Error(Nil)
  }
}

fn get_parameter_at(
  function: Function,
  index: Int,
) -> Result(FunctionParameter, Nil) {
  function.parameters
  |> drop(index)
  |> list.first
}

fn guard_option_type(
  parameter: FunctionParameter,
  next: fn() -> Result(String, Nil),
) -> Result(String, Nil) {
  case parameter.type_ {
    Some(NamedType(name: "Option", ..)) -> next()
    _ -> Error(Nil)
  }
}

fn is_given(given: Given, expected: Given) -> Bool {
  given == expected
}

fn find_fixed_texts(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_fixed_arguments_in_file(
    _,
    find: find_fixed_text,
  ))
}

fn find_fixed_text(
  function: Function,
  index: Int,
  arguments arguments: List(Result(Expression, Nil)),
) -> Result(String, Nil) {
  use parameter <- try(get_parameter_at(function, index))
  let name = get_assignment_text(parameter.name)
  case is_fixed_text(arguments, function:, name:) {
    True ->
      Ok(
        "each call of "
        <> function.name
        <> " gives a fixed text for "
        <> name
        <> ", and "
        <> function.name
        <> " uses it only to pick a branch of a case: make "
        <> name
        <> " a custom type",
      )
    False -> Error(Nil)
  }
}

fn is_string_literal(argument: Result(Expression, Nil)) -> Bool {
  case argument {
    Ok(glance.String(..)) -> True
    _ -> False
  }
}

/// Whether each use of the variable is the subject of a `case`, and each
/// pattern for it is a text or `_`. A pattern that binds the text, or a
/// guard that reads it, is a use of the text, so the function says nothing.
/// Each call gives a text, and the function uses the parameter only as the
/// subject of a case.
fn is_fixed_text(
  arguments: List(Result(Expression, Nil)),
  function function: Function,
  name name: String,
) -> Bool {
  all(arguments, is_string_literal) && is_only_case_subject(function, name)
}

fn is_only_case_subject(function: Function, name: String) -> Bool {
  let expressions = walk_body_expressions(function.body)
  let cases = filter_map(expressions, get_case_patterns(_, name))
  cases != [] && is_used_only_in_cases(expressions, cases:, name:)
}

/// Each use of the name is the subject of one of the cases, and each
/// pattern of them compares a value.
fn is_used_only_in_cases(
  expressions: List(Expression),
  cases cases: List(List(Pattern)),
  name name: String,
) -> Bool {
  count_uses(expressions, name) == length(cases)
  && all(flatten(cases), is_compared_pattern)
}

fn get_case_patterns(
  expression: Expression,
  name: String,
) -> Result(List(Pattern), Nil) {
  case expression {
    Case(subjects:, clauses:, ..) ->
      subjects
      |> index_map(pair_subject_index)
      |> key_find(Ok(name))
      |> result.map(get_clauses_patterns(clauses, _))
    _ -> Error(Nil)
  }
}

fn pair_subject_index(
  subject: Expression,
  index: Int,
) -> #(Result(String, Nil), Int) {
  #(get_variable_name(subject), index)
}

fn get_clauses_patterns(clauses: List(Clause), index: Int) -> List(Pattern) {
  clauses
  |> flat_map(get_alternatives)
  |> flat_map(get_pattern_at(_, index))
}

fn get_alternatives(clause: Clause) -> List(List(Pattern)) {
  clause.patterns
}

fn get_pattern_at(patterns: List(Pattern), index: Int) -> List(Pattern) {
  patterns
  |> drop(index)
  |> take(1)
}

fn is_compared_pattern(pattern: Pattern) -> Bool {
  case pattern {
    PatternString(..) | PatternDiscard(..) -> True
    _ -> False
  }
}

/// The uses of the variable: each `Variable` and each shorthand argument
/// `name:` of a call or a record update.
fn count_uses(expressions: List(Expression), name: String) -> Int {
  list.count(expressions, is_variable(_, name))
  + list.count(flat_map(expressions, get_shorthand_labels), is_text(_, name))
}

fn get_shorthand_labels(expression: Expression) -> List(String) {
  case expression {
    Call(arguments:, ..) -> filter_map(arguments, get_shorthand_label)
    FnCapture(arguments_before:, arguments_after:, ..) ->
      filter_map(append(arguments_before, arguments_after), get_shorthand_label)
    RecordUpdate(fields:, ..) -> filter_map(fields, get_update_shorthand)
    _ -> []
  }
}

fn get_shorthand_label(field: Field(Expression)) -> Result(String, Nil) {
  case field {
    ShorthandField(label:, ..) -> Ok(label)
    _ -> Error(Nil)
  }
}

fn get_update_shorthand(
  field: RecordUpdateField(Expression),
) -> Result(String, Nil) {
  case field.item {
    None -> Ok(field.label)
    Some(_) -> Error(Nil)
  }
}

fn is_variable(expression: Expression, name: String) -> Bool {
  get_variable_name(expression) == Ok(name)
}

fn types_setting() -> TextsSetting {
  create_texts_setting(
    name: "types",
    description: "The types of the clients, such as connections.",
    default: [],
  )
}

fn find_client_places(files: Files, settings: Settings) -> List(Finding) {
  find_settings_choice(settings, get_place_choices())
  |> result.map(find_client_places_in_files(files, settings:, place: _))
  |> get_choice_findings
}

fn find_client_places_in_files(
  files: Files,
  settings settings: Settings,
  place place: ClientPlace,
) -> List(Finding) {
  let types = get_texts(settings, types_setting())
  flat_map(get_files(files), find_client_places_in_file(_, types:, place:))
}

fn find_client_places_in_file(
  file: File,
  types types: List(String),
  place place: ClientPlace,
) -> List(Finding) {
  get_syntax(file).functions
  |> filter_map(find_client_place(file, _, types:, place:))
}

fn find_client_place(
  file: File,
  definition: Definition(Function),
  types types: List(String),
  place place: ClientPlace,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let indexed = index_map(function.parameters, pair_parameter_index)
  let last_index =
    filter(indexed, is_unlabelled_pair)
    |> last
    |> result.map(get_pair_index)
  case filter(indexed, has_listed_type(_, types)) {
    [#(parameter, index)] ->
      check_place(file, function, parameter:, place:, at: #(
        index == 0,
        last_index == Ok(index),
      ))
    _ -> Error(Nil)
  }
}

/// A problem when the client is in no place that `place` allows. `at`
/// says whether it is first, then whether it is the last parameter
/// without a label.
fn check_place(
  file: File,
  function: Function,
  parameter parameter: FunctionParameter,
  place place: ClientPlace,
  at at: #(Bool, Bool),
) -> Result(Finding, Nil) {
  case place, at {
    FirstOrLast, #(True, _) | FirstOrLast, #(_, True) -> Error(Nil)
    FirstOnly, #(True, _) | LastOnly, #(_, True) -> Error(Nil)
    _, _ ->
      Ok(create_finding(
        file,
        at: function.location,
        message: get_assignment_text(parameter.name)
          <> format_place_message(place),
      ))
  }
}

fn format_place_message(place: ClientPlace) -> String {
  case place {
    FirstOrLast ->
      " is neither the first parameter nor the last one without a label: put it after the other parameters without a label"
    FirstOnly -> " is not the first parameter: put it first"
    LastOnly ->
      " is not the last parameter without a label: put it after the other parameters without a label"
  }
}

fn get_pair_index(pair: #(FunctionParameter, Int)) -> Int {
  pair.1
}

fn get_place_setting() -> TextsSetting {
  create_choices_setting(get_place_choices())
}

/// Each text of the setting place and the place that it means. The
/// setting, its check and `get_client_place` read this one list.
fn get_place_choices() -> Choices(ClientPlace) {
  Choices(
    name: "place",
    description: "Where the client can be: first, last, or both.",
    default: #("both", FirstOrLast),
    others: [#("first", FirstOnly), #("last", LastOnly)],
  )
}

fn format_place(place: ClientPlace) -> String {
  case place {
    FirstOrLast -> "both"
    FirstOnly -> "first"
    LastOnly -> "last"
  }
}

fn pair_parameter_index(
  parameter: FunctionParameter,
  index: Int,
) -> #(FunctionParameter, Int) {
  #(parameter, index)
}

fn is_unlabelled_pair(pair: #(FunctionParameter, Int)) -> Bool {
  { pair.0 }.label == None
}

fn has_listed_type(
  pair: #(FunctionParameter, Int),
  types: List(String),
) -> Bool {
  case { pair.0 }.type_ {
    Some(NamedType(name:, ..)) -> contains(types, name)
    _ -> False
  }
}

fn get_prefixes_setting() -> TextsSetting {
  create_texts_setting(
    name: "prefixes",
    description: "The starts of the names of functions that return a Bool.",
    default: [],
  )
}

fn find_bool_prefixes(files: Files, settings: Settings) -> List(Finding) {
  let prefixes = get_texts(settings, get_prefixes_setting())
  flat_map(get_files(files), find_bool_prefixes_in_file(_, prefixes))
}

fn find_bool_prefixes_in_file(
  file: File,
  prefixes: List(String),
) -> List(Finding) {
  let module = get_syntax(file)
  let names = get_bool_names(module)
  module.functions
  |> sort(compare_function_places)
  |> filter_map(check_bool_return(file, _, prefixes:, names:))
}

fn check_bool_return(
  file: File,
  definition: Definition(Function),
  prefixes prefixes: List(String),
  names names: BoolNames,
) -> Result(Finding, Nil) {
  create_return_finding(file, definition.definition, prefixes:, names:)
}

/// The problem of a function whose name has a prefix of a Bool, when it
/// writes no return type or not `Bool`.
fn create_return_finding(
  file: File,
  function: Function,
  prefixes prefixes: List(String),
  names names: BoolNames,
) -> Result(Finding, Nil) {
  case any(prefixes, starts_with(function.name, _)), function.return {
    False, _ -> Error(Nil)
    True, None ->
      Ok(create_finding(
        file,
        at: function.location,
        message: function.name
          <> " writes no return type: write -> Bool after its parameters",
      ))
    True, Some(written) -> check_bool_type(file, function, written:, names:)
  }
}

fn check_bool_type(
  file: File,
  function: Function,
  written written: Type,
  names names: BoolNames,
) -> Result(Finding, Nil) {
  case is_bool_type(written, names) {
    True -> Error(Nil)
    False ->
      Ok(create_finding(
        file,
        at: function.location,
        message: function.name
          <> " returns "
          <> get_utf8_slice(
          get_source(file),
          start: written.location.start,
          length: written.location.end - written.location.start,
        )
          <> ", not Bool: return a Bool, or give it a name without the prefix",
      ))
  }
}

fn is_bool_type(written: Type, names: BoolNames) -> Bool {
  case written {
    NamedType(name:, module: None, parameters: [], ..) ->
      contains(names.plain, name)
    NamedType(name: "Bool", module: Some(module), parameters: [], ..) ->
      contains(names.modules, module)
    _ -> False
  }
}

/// `Bool` is the `Bool` of Gleam unless the module makes a type of that
/// name or imports one from another module. An import of `gleam` adds
/// its names.
fn get_bool_names(module: Module) -> BoolNames {
  let imports = map(module.imports, get_import)
  let plain = case is_bool_shadowed(module, imports) {
    True -> []
    False -> ["Bool"]
  }
  BoolNames(
    plain: append(plain, flat_map(imports, get_bool_aliases)),
    modules: filter_map(imports, get_gleam_module_name),
  )
}

fn get_import(definition: Definition(Import)) -> Import {
  definition.definition
}

fn is_bool_shadowed(module: Module, imports: List(Import)) -> Bool {
  any(module.custom_types, has_custom_type_name(_, "Bool"))
  || is_bool_aliased_or_imported(module, imports)
}

fn is_bool_aliased_or_imported(module: Module, imports: List(Import)) -> Bool {
  any(module.type_aliases, has_alias_name(_, "Bool"))
  || any(imports, imports_other_bool)
}

fn has_custom_type_name(
  definition: Definition(CustomType),
  name: String,
) -> Bool {
  definition.definition.name == name
}

fn has_alias_name(definition: Definition(TypeAlias), name: String) -> Bool {
  definition.definition.name == name
}

/// An import from a module other than `gleam` that names a type `Bool`.
fn imports_other_bool(import_: Import) -> Bool {
  import_.module != "gleam"
  && any(import_.unqualified_types, has_local_name(_, "Bool"))
}

fn has_local_name(imported: UnqualifiedImport, name: String) -> Bool {
  unwrap(imported.alias, imported.name) == name
}

/// The names that `import gleam.{type Bool as Flag}` gives to `Bool`.
fn get_bool_aliases(import_: Import) -> List(String) {
  case import_.module {
    "gleam" -> filter_map(import_.unqualified_types, get_bool_alias)
    _ -> []
  }
}

fn get_bool_alias(imported: UnqualifiedImport) -> Result(String, Nil) {
  case imported.name, imported.alias {
    "Bool", Some(alias) -> Ok(alias)
    _, _ -> Error(Nil)
  }
}

/// The name of the module `gleam` in the module that imports it, which a
/// written `gleam.Bool` uses.
fn get_gleam_module_name(import_: Import) -> Result(String, Nil) {
  case import_.module, import_.alias {
    "gleam", None -> Ok("gleam")
    "gleam", Some(Named(alias)) -> Ok(alias)
    _, _ -> Error(Nil)
  }
}

fn find_unwritten_returns(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_unwritten_returns_in_file)
}

fn find_unwritten_returns_in_file(file: File) -> List(Finding) {
  get_syntax(file).functions
  |> sort(compare_function_places)
  |> filter_map(check_written_return(file, _))
}

fn check_written_return(
  file: File,
  definition: Definition(Function),
) -> Result(Finding, Nil) {
  let function = definition.definition
  case function.publicity, function.return {
    Public, None ->
      Ok(create_finding(
        file,
        at: function.location,
        message: "the public function "
          <> function.name
          <> " writes no return type: write -> and the type after its parameters",
      ))
    _, _ -> Error(Nil)
  }
}

/// The findings, or one finding with the words of an unknown choice.
fn get_choice_findings(
  found: Result(List(Finding), UnknownChoice),
) -> List(Finding) {
  let #(findings, unknown) = partition([found])
  unknown
  |> map(format_unknown_choice)
  |> map(create_file_finding("gleam.toml", message: _))
  |> append(flatten(findings), _)
}
