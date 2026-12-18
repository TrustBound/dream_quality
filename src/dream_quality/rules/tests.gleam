//// Optional rules about tests: an assertion whose result is lost, a
//// matcher of `Bool` on a comparison, one matcher in each file, and a test
//// file for each module. The functions and the types come from the team, so
//// the rules hold no names of a test package. No rule is on until a team
//// adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings,
  type TextsSetting, AllFiles, OnModules, Source, Test, create_finding,
  create_line_finding, create_rule, create_texts_setting, get_files, get_kind,
  get_module_name, get_path, get_source, get_syntax, get_texts,
  set_allowed_inputs, set_input, set_texts,
}
import dream_quality/internal/syntax/byte.{get_line_number}
import dream_quality/internal/syntax/calls.{
  type ImportTable, type Target, create_import_table, get_last_segment,
  get_target, has_internal_attribute, is_listed,
}
import dream_quality/internal/syntax/names.{
  get_assignment_text, walk_bound_names,
}
import dream_quality/internal/syntax/tree.{walk_module_expressions}
import glance.{
  type Definition, type Expression, type Function, type FunctionParameter,
  type Import, type Module, type Span, type Statement, type Type,
  type UnqualifiedImport, And, Assignment, BinaryOperator, Block, Call, Eq,
  Expression, FieldAccess, Fn, FnCapture, GtEqFloat, GtEqInt, GtFloat, GtInt,
  LtEqFloat, LtEqInt, LtFloat, LtInt, NamedType, NotEq, Or, PatternDiscard, Pipe,
  Public, Variable,
}
import gleam/int.{compare, to_string}
import gleam/list.{
  any, append, contains, filter, filter_map, flat_map, map, sort,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/result.{try}
import gleam/string.{split}

/// The functions of the rule `Tests.NoComparedBool`.
type BoolCheck {
  BoolCheck(table: ImportTable, matchers: List(String), steps: List(String))
}

/// Makes the rule `Tests.NoLostAssertion`: no test throws the result of
/// an assertion away.
///
/// Returns the rule with the setting `assertions`: the functions whose
/// result is the result of an assertion, as `my_test/matchers.or_fail_with`.
/// An assertion is lost when a line follows it in the same block, or when
/// `let _` takes it. A lost assertion can never fail the test.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_lost_assertion.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{no_lost_assertion}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Tests.NoLostAssertion`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     no_lost_assertion(assertions: ["dream_test/matchers.or_fail_with"]),
///   )
/// }
/// ```
pub fn no_lost_assertion(assertions assertions: List(String)) -> Rule {
  create_rule(
    name: "Tests.NoLostAssertion",
    description: "No test throws the result of an assertion away.",
    check: OnModules(find_lost_assertions),
  )
  |> set_texts(assertions_setting(), assertions)
}

/// Makes the rule `Tests.NoComparedBool`: no matcher of `Bool` gets a
/// comparison that the test wrote, as `a == b`.
///
/// Returns the rule with two settings. `matchers` are the matchers of
/// `Bool`, as `my_test/matchers.be_true`. `steps` are the functions that
/// pass the value on to the matcher, as `my_test/matchers.should`. The rule
/// reports `a == b |> should |> be_true`: on failure, the test shows only
/// `False`. A function that gives a `Bool` gets no report.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_compared_bool.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{no_compared_bool}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Tests.NoComparedBool`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     no_compared_bool(matchers: ["dream_test/matchers.be_true"], steps: [
///       "dream_test/matchers.should",
///     ]),
///   )
/// }
/// ```
pub fn no_compared_bool(
  matchers matchers: List(String),
  steps steps: List(String),
) -> Rule {
  create_rule(
    name: "Tests.NoComparedBool",
    description: "No matcher of Bool gets a comparison.",
    check: OnModules(find_compared_bools),
  )
  |> set_texts(matchers_setting(), matchers)
  |> set_texts(steps_setting(), steps)
}

/// Makes the rule `Tests.OneMatcherPerFile`: a file has at most one
/// public function that takes and returns the result type of a matcher.
///
/// Returns the rule with the setting `type_name`: the type, with its
/// module, as `my_test/types.MatchResult`. The rule reports each matcher
/// of a file after the first one.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/one_matcher_per_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{one_matcher_per_file}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Tests.OneMatcherPerFile`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(one_matcher_per_file(type_name: "dream_test/types.MatchResult"))
/// }
/// ```
pub fn one_matcher_per_file(type_name type_name: String) -> Rule {
  create_rule(
    name: "Tests.OneMatcherPerFile",
    description: "A file has one matcher.",
    check: OnModules(find_extra_matchers),
  )
  |> set_texts(type_setting(), [type_name])
}

/// Makes the rule `Tests.TestFileForModule`: each public module in `src`
/// that has a public function has a test file of the same name, as
/// `test/shop/cart_test.gleam` for `src/shop/cart.gleam`.
///
/// Returns the rule. It has no setting. It reads all files together, so
/// its input is always all files, and the paths of the run must hold the
/// tests. A module under `<package>/internal/` is hidden, and a module with
/// only types or constants has nothing to call, so they need no test file.
/// A Gleam file in no `src` folder is no module, so it needs no test file.
/// A function with `@internal` is not in the docs, so it does not count as
/// a public function.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/test_file_for_module.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{test_file_for_module}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Tests.TestFileForModule`.
/// pub fn get_standards() -> Standards {
///   create_standards()
///   |> add_rule(test_file_for_module())
/// }
/// ```
pub fn test_file_for_module() -> Rule {
  create_rule(
    name: "Tests.TestFileForModule",
    description: "Each public module with a public function has a test file.",
    check: OnModules(find_modules_without_tests),
  )
  |> set_input(AllFiles)
  |> set_allowed_inputs([AllFiles])
}

fn assertions_setting() -> TextsSetting {
  create_texts_setting(
    name: "assertions",
    description: "The functions whose result is the result of an assertion.",
    default: [],
  )
}

fn find_lost_assertions(files: Files, settings: Settings) -> List(Finding) {
  let assertions = get_texts(settings, assertions_setting())
  flat_map(get_files(files), find_lost_assertions_in_file(_, assertions))
}

fn find_lost_assertions_in_file(
  file: File,
  assertions: List(String),
) -> List(Finding) {
  let module = get_syntax(file)
  let table = create_import_table(module, walk_bound_names(module))
  module
  |> get_statement_lists
  |> flat_map(get_lost_statements)
  |> filter_map(get_assertion(_, table:, assertions:))
  |> map(create_lost_finding(file, _))
}

/// Each list of statements of the module: the body of each function, of
/// each anonymous function and of each block.
fn get_statement_lists(module: Module) -> List(List(Statement)) {
  append(
    map(module.functions, get_function_body),
    filter_map(walk_module_expressions(module), get_inner_body),
  )
}

fn get_function_body(definition: Definition(Function)) -> List(Statement) {
  definition.definition.body
}

fn get_inner_body(expression: Expression) -> Result(List(Statement), Nil) {
  case expression {
    Block(statements:, ..) -> Ok(statements)
    Fn(body:, ..) -> Ok(body)
    _ -> Error(Nil)
  }
}

/// The expressions whose value the block throws away: each expression
/// that a line follows, and each value of `let _`.
fn get_lost_statements(statements: List(Statement)) -> List(Expression) {
  case statements {
    [] -> []
    [Expression(value), next, ..rest] -> [
      value,
      ..get_lost_statements([next, ..rest])
    ]
    [Assignment(pattern: PatternDiscard(..), value:, ..), ..rest] -> [
      value,
      ..get_lost_statements(rest)
    ]
    [_, ..rest] -> get_lost_statements(rest)
  }
}

/// The span of the expression when its last step calls a listed function.
fn get_assertion(
  expression: Expression,
  table table: ImportTable,
  assertions assertions: List(String),
) -> Result(Span, Nil) {
  use function <- try(get_last_function(expression))
  use target <- try(get_target(table, function))
  case is_listed(target, assertions, separator: ".") {
    True -> Ok(expression.location)
    False -> Error(Nil)
  }
}

/// The function of the last call of an expression: `f` in `f(x)`, and in
/// `x |> f` and `x |> f(y)`.
fn get_last_function(expression: Expression) -> Result(Expression, Nil) {
  case expression {
    Call(function:, ..) -> Ok(function)
    BinaryOperator(name: Pipe, right: Call(function:, ..), ..) -> Ok(function)
    BinaryOperator(name: Pipe, right: FnCapture(function:, ..), ..) ->
      Ok(function)
    BinaryOperator(name: Pipe, right: Variable(..) as function, ..)
    | BinaryOperator(name: Pipe, right: FieldAccess(..) as function, ..) ->
      Ok(function)
    _ -> Error(Nil)
  }
}

fn create_lost_finding(file: File, at: Span) -> Finding {
  create_finding(
    file,
    at:,
    message: "the result of this assertion is thrown away, so it can never fail the test: make it the last line of the test, and move the other check into a test of its own",
  )
}

fn matchers_setting() -> TextsSetting {
  create_texts_setting(
    name: "matchers",
    description: "The matchers of Bool.",
    default: [],
  )
}

fn steps_setting() -> TextsSetting {
  create_texts_setting(
    name: "steps",
    description: "The functions that pass the value on to the matcher.",
    default: [],
  )
}

fn find_compared_bools(files: Files, settings: Settings) -> List(Finding) {
  let matchers = get_texts(settings, matchers_setting())
  let steps = get_texts(settings, steps_setting())
  flat_map(get_files(files), find_compared_bools_in_file(_, matchers:, steps:))
}

fn find_compared_bools_in_file(
  file: File,
  matchers matchers: List(String),
  steps steps: List(String),
) -> List(Finding) {
  let module = get_syntax(file)
  let check =
    BoolCheck(
      table: create_import_table(module, walk_bound_names(module)),
      matchers:,
      steps:,
    )
  walk_module_expressions(module)
  |> filter_map(get_matched_comparison(_, check))
  |> map(create_compared_finding(file, _))
}

/// The pipe `value |> ... |> matcher` whose value is a comparison.
fn get_matched_comparison(
  expression: Expression,
  check: BoolCheck,
) -> Result(#(Span, String), Nil) {
  case expression {
    BinaryOperator(name: Pipe, left:, right:, location:) -> {
      use target <- try(get_step_target(right, check.table))
      use <- require(is_listed(target, check.matchers, separator: "."))
      use start <- try(get_chain_start(left, check))
      use <- require(is_comparison(start))
      Ok(#(location, target.name))
    }
    _ -> Error(Nil)
  }
}

fn require(
  condition: Bool,
  next: fn() -> Result(#(Span, String), Nil),
) -> Result(#(Span, String), Nil) {
  case condition {
    True -> next()
    False -> Error(Nil)
  }
}

fn get_step_target(
  step: Expression,
  table: ImportTable,
) -> Result(Target, Nil) {
  case step {
    Variable(..) | FieldAccess(..) -> get_target(table, step)
    _ -> Error(Nil)
  }
}

/// The start of a pipe whose steps are all listed steps.
fn get_chain_start(
  expression: Expression,
  check: BoolCheck,
) -> Result(Expression, Nil) {
  case expression {
    BinaryOperator(name: Pipe, left:, right:, ..) -> {
      use target <- try(get_step_target(right, check.table))
      use <- require_step(is_listed(target, check.steps, separator: "."))
      get_chain_start(left, check)
    }
    _ -> Ok(expression)
  }
}

fn require_step(
  condition: Bool,
  next: fn() -> Result(Expression, Nil),
) -> Result(Expression, Nil) {
  case condition {
    True -> next()
    False -> Error(Nil)
  }
}

/// Whether the expression is a comparison, alone or joined by `&&` or
/// `||` to another.
fn is_comparison(expression: Expression) -> Bool {
  case expression {
    Block(statements: [Expression(inner)], ..) -> is_comparison(inner)
    BinaryOperator(name: And, left:, right:, ..)
    | BinaryOperator(name: Or, left:, right:, ..) ->
      is_comparison(left) || is_comparison(right)
    BinaryOperator(name:, ..) -> is_comparing_operator(name)
    _ -> False
  }
}

fn is_comparing_operator(operator: glance.BinaryOperator) -> Bool {
  contains(
    [
      Eq, NotEq, LtInt, LtEqInt, LtFloat, LtEqFloat, GtInt, GtEqInt, GtFloat,
      GtEqFloat,
    ],
    operator,
  )
}

fn create_compared_finding(file: File, found: #(Span, String)) -> Finding {
  create_finding(
    file,
    at: found.0,
    message: found.1
      <> " gets a comparison, so a failure shows only True or False: give the values to a matcher that compares them, and that shows both",
  )
}

fn type_setting() -> TextsSetting {
  create_texts_setting(
    name: "type_name",
    description: "The result type of a matcher, with its module.",
    default: [],
  )
}

fn find_extra_matchers(files: Files, settings: Settings) -> List(Finding) {
  let types = get_texts(settings, type_setting())
  flat_map(get_files(files), find_extra_matchers_in_file(_, types))
}

fn find_extra_matchers_in_file(
  file: File,
  types: List(String),
) -> List(Finding) {
  let module = get_syntax(file)
  case
    module.functions
    |> filter(is_matcher(_, module.imports, types))
    |> sort(compare_functions)
  {
    [first, ..rest] -> map(rest, create_matcher_finding(file, _, first))
    [] -> []
  }
}

fn compare_functions(
  a: Definition(Function),
  b: Definition(Function),
) -> Order {
  compare(a.definition.location.start, b.definition.location.start)
}

fn is_matcher(
  definition: Definition(Function),
  imports: List(Definition(Import)),
  types types: List(String),
) -> Bool {
  let function = definition.definition
  function.publicity == Public && has_matcher_types(function, imports, types:)
}

/// A function that returns a matcher type, and takes one.
fn has_matcher_types(
  function: Function,
  imports: List(Definition(Import)),
  types types: List(String),
) -> Bool {
  is_listed_type(function.return, imports, types)
  && any(function.parameters, is_listed_parameter(_, imports, types))
}

fn is_listed_parameter(
  parameter: FunctionParameter,
  imports: List(Definition(Import)),
  types types: List(String),
) -> Bool {
  is_listed_type(parameter.type_, imports, types)
}

/// Whether the type is the listed type: `MatchResult` imported from its
/// module by name, or `types.MatchResult` through the module.
fn is_listed_type(
  type_: Option(Type),
  imports: List(Definition(Import)),
  types types: List(String),
) -> Bool {
  case type_ {
    Some(NamedType(name:, module: Some(alias), ..)) ->
      imports
      |> filter_map(get_module_with_alias(_, alias))
      |> any(is_type_listed(_, name, types))
    Some(NamedType(name:, module: None, ..)) ->
      imports
      |> filter_map(get_module_with_type(_, name))
      |> any(is_type_listed(_, name, types))
    _ -> False
  }
}

/// The name that the file gives the module: its alias, or its last part.
fn get_import_name(import_: Import) -> String {
  case import_.alias {
    Some(name) -> get_assignment_text(name)
    None -> get_last_segment(import_.module)
  }
}

fn get_module_with_alias(
  definition: Definition(Import),
  alias: String,
) -> Result(String, Nil) {
  let import_ = definition.definition
  case get_import_name(import_) == alias {
    True -> Ok(import_.module)
    False -> Error(Nil)
  }
}

fn get_module_with_type(
  definition: Definition(Import),
  name: String,
) -> Result(String, Nil) {
  let import_ = definition.definition
  case any(import_.unqualified_types, is_imported_as(_, name)) {
    True -> Ok(import_.module)
    False -> Error(Nil)
  }
}

/// Whether the import gives the type the name, with no other name.
fn is_imported_as(item: UnqualifiedImport, name: String) -> Bool {
  item.name == name && item.alias == None
}

fn is_type_listed(
  module: String,
  name: String,
  types types: List(String),
) -> Bool {
  contains(types, module <> "." <> name)
}

fn create_matcher_finding(
  file: File,
  definition: Definition(Function),
  first first: Definition(Function),
) -> Finding {
  let line = get_line_number(get_source(file), first.definition.location.start)
  create_finding(
    file,
    at: definition.definition.location,
    message: "this file has the matcher "
      <> first.definition.name
      <> " at line "
      <> to_string(line)
      <> " already: move "
      <> definition.definition.name
      <> " into a file of its own",
  )
}

fn find_modules_without_tests(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  let all = get_files(files)
  let tests =
    all
    |> filter(is_test)
    |> map(get_module_name)
  all
  |> filter(needs_test)
  |> filter_map(find_missing_test(_, tests))
}

fn is_test(file: File) -> Bool {
  get_kind(file) == Test
}

fn needs_test(file: File) -> Bool {
  is_public_source_module(file)
  && any(get_syntax(file).functions, is_public_function)
}

fn is_public_source_module(file: File) -> Bool {
  get_kind(file) == Source
  && is_under_src(split(get_path(file), "/"))
  && !is_internal(get_module_name(file))
}

/// Whether a folder of the path is `src`. A file is a `Source` file when
/// its first `src`, `test` or `dev` folder is `src`, or when it has none of
/// them, so a `src` folder is all that tells the two apart. A Gleam file in
/// no such folder, as a file that is kept out of the build on purpose, is
/// no module, so it needs no test file.
fn is_under_src(segments: List(String)) -> Bool {
  case segments {
    [] | [_] -> False
    ["src", ..] -> True
    [_, ..rest] -> is_under_src(rest)
  }
}

fn is_internal(name: String) -> Bool {
  case split(name, "/") {
    [_, "internal", ..] -> True
    _ -> False
  }
}

/// Whether the function is public and in the docs. Gleam leaves a function
/// with `@internal` out of the docs, so it is no public function.
fn is_public_function(definition: Definition(Function)) -> Bool {
  definition.definition.publicity == Public
  && !has_internal_attribute(definition)
}

fn find_missing_test(file: File, tests: List(String)) -> Result(Finding, Nil) {
  let name = get_module_name(file) <> "_test"
  case contains(tests, name) {
    True -> Error(Nil)
    False ->
      Ok(create_line_finding(
        file,
        line: 1,
        message: "this module has a public function, and no test file test/"
          <> name
          <> ".gleam: add the tests of the module there",
      ))
  }
}
