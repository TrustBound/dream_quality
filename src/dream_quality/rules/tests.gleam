//// Optional rules about tests: an assertion whose result is lost, a
//// matcher of `Bool` on a comparison, one matcher in each file, a test
//// file for each module, no use of hidden code, and the comment lines of the
//// sections of a test. The functions and the types come from the team, so
//// the rules hold no names of a test package. No rule is on until a team
//// adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type SettingValue,
  type Settings, type Texts, type TextsSetting, AllFiles, OnModules,
  OnModulesAndTexts, Source, Test, TextsValue, create_finding,
  create_line_finding, create_rule, create_texts_setting, get_files, get_kind,
  get_module_name, get_path, get_setting_values, get_source, get_syntax,
  get_texts, set_allowed_inputs, set_include, set_input, set_ordered, set_texts,
}
import dream_quality/internal/hidden/test_uses.{find_hidden_uses}
import dream_quality/internal/syntax/byte.{
  get_line_number, get_utf8_byte_count, get_utf8_slice,
}
import dream_quality/internal/syntax/calls.{
  type FullCall, type ImportTable, type Target, create_import_table,
  get_argument_at, get_full_calls, get_last_segment, get_target,
  has_internal_attribute, is_listed,
}
import dream_quality/internal/syntax/names.{
  get_assignment_text, walk_bound_names,
}
import dream_quality/internal/syntax/tree.{walk_module_expressions}
import glance.{
  type Definition, type Expression, type Function, type FunctionParameter,
  type Import, type Module, type Span, type Statement, type Type,
  type UnqualifiedImport, And, Assert, Assignment, BinaryOperator, Block, Call,
  Eq, Expression, FieldAccess, Fn, FnCapture, GtEqFloat, GtEqInt, GtFloat, GtInt,
  LtEqFloat, LtEqInt, LtFloat, LtInt, NamedType, NotEq, Or, PatternDiscard, Pipe,
  Public, Use, Variable,
}
import gleam/int.{compare, to_string}
import gleam/list.{
  all, any, append, chunk, contains, filter, filter_map, find, find_map,
  flat_map, length, map, reverse, sort, take_while,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/result.{try, unwrap}
import gleam/string.{join, split, starts_with, trim_start}

/// The functions of the rule `Tests.NoComparedBool`.
type BoolCheck {
  BoolCheck(table: ImportTable, matchers: List(String), steps: List(String))
}

/// A byte after the end of any source.
const max_byte = 1_000_000_000_000

/// The settings of `Tests.ArrangeActAssert` and what it reads of one file.
type SectionCheck {
  SectionCheck(
    module: Module,
    source: String,
    table: ImportTable,
    functions: List(String),
    sections: List(String),
    optional: List(String),
    runs: List(List(String)),
  )
}

/// The body of one test: where to report it, the span to read its lines
/// from, and its statements.
type TestBody {
  TestBody(at: Span, region: Span, statements: List(Statement))
}

/// A comment line of a test that names a section: the words that it
/// stands for, its text and the byte where it starts.
type SectionLine {
  SectionLine(words: List(String), text: String, byte: Int)
}

/// A line of the source with the byte where it starts.
type SourceLine {
  SourceLine(text: String, byte: Int)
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
/// pub fn create_shop_standards() -> Standards {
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
/// pub fn create_shop_standards() -> Standards {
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
/// pub fn create_shop_standards() -> Standards {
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
/// pub fn create_shop_standards() -> Standards {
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

/// Makes the rule `Tests.NoHiddenCode`: a test uses only the public API. It
/// reports a test that uses an item of `src` with `@internal`, and a test
/// that calls, with `@external`, an Erlang module that Gleam hides.
///
/// Returns the rule. It has no setting, and its include is `test/**`. It
/// reads all modules together, `gleam.toml` and the paths of the package,
/// so its input is always all files. It reports:
///
/// - an import of a function, a constant or a constructor with `@internal`,
///   or of a type with `@internal`, by its name alone;
/// - `cart.to_hidden`, a use of such an item by the alias of its module,
///   and `cart.Hidden`, a constructor of a type with `@internal`, in an
///   expression, a record update or a pattern;
/// - `@external(erlang, "shop@internal@codec", ..)`, a module of `src` that
///   Gleam hides, and an Erlang file of `src` in a place that Gleam hides.
///
/// The modules that Gleam hides come from the line `internal_modules` of
/// `gleam.toml`, or `<package>/internal` and the modules under it when the
/// line is not there. When the line has a pattern that the rule does not
/// read, such as one with `?` or `[`, or `gleam.toml` does not parse, an
/// Erlang module gets no report. A field of a value that has the name of an
/// alias, such as `cart.items` after `let cart = ..`, gets no report,
/// because the name may not be the module. A test file that must use hidden
/// code goes in the exclude of the rule.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/no_hidden_code.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{no_hidden_code}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team whose tests use only the public API.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_hidden_code())
/// }
/// ```
pub fn no_hidden_code() -> Rule {
  create_rule(
    name: "Tests.NoHiddenCode",
    description: "A test uses only the public API.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "src/**/*.erl"],
      find: find_hidden_code,
    ),
  )
  |> set_include(["test/**"])
}

/// Makes the rule `Tests.ArrangeActAssert`: each test has a comment line
/// for each of its sections, such as `// Act` and `// Assert`, in order.
///
/// Returns the rule with two settings. `functions` are the functions that
/// make a test, as `my_test/unit.it`: the rule reads the function that a
/// call of one gets as `run:`, or as its second argument. A function of
/// the same module counts too; a function of another module is not read.
/// `sections` are the words of the sections, in order, such as
/// `["Arrange", "Act", "Assert"]`. Each word is required until
/// `set_optional_sections` makes it optional.
///
/// A section line is a comment line of its own, `// Act`, directly in the
/// body of the test: between its statements, not inside one. Text can
/// follow the word after a space or a colon, as `// Arrange: a full cart`.
/// The rule reports a test with a required line missing, a line two times,
/// the lines out of order, or a line with no statement under it. So the
/// call that a test checks and its assertion cannot be one pipe, unless
/// `set_joined_sections` allows one line for both. It has no fix: the tool
/// cannot know where one section ends.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/arrange_act_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/tests.{arrange_act_assert, set_optional_sections}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Tests.ArrangeActAssert`. A
/// /// test with nothing to set up leaves out `// Arrange`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
///       "Arrange",
///       "Act",
///       "Assert",
///     ])
///     |> set_optional_sections(["Arrange"]),
///   )
/// }
/// ```
pub fn arrange_act_assert(
  functions functions: List(String),
  sections sections: List(String),
) -> Rule {
  create_rule(
    name: "Tests.ArrangeActAssert",
    description: "Each test has a comment line for each of its sections, in order.",
    check: OnModules(find_unsectioned_tests),
  )
  |> set_texts(test_functions_setting(), functions)
  |> set_texts(sections_setting(), sections)
}

/// Makes some sections of `Tests.ArrangeActAssert` optional, such as
/// `Arrange` for a test with nothing to set up.
///
/// Returns the rule. A test may leave out an optional line. When it has
/// the line, it has it one time and in its place in the order. A word that
/// is not one of the `sections` changes nothing.
///
/// ### A test with nothing to arrange <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/optional_sections.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/tests.{
///   arrange_act_assert, get_optional_sections, set_optional_sections,
/// }
///
/// /// The rule `Tests.ArrangeActAssert` with `// Arrange` optional.
/// pub fn create_optional_rule() -> Rule {
///   arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
///     "Arrange", "Act", "Assert",
///   ])
///   |> set_optional_sections(["Arrange"])
/// }
///
/// /// `["Arrange"]` for `create_optional_rule()`.
/// pub fn get_optional(rule: Rule) -> List(String) {
///   get_optional_sections(rule)
/// }
/// ```
pub fn set_optional_sections(rule: Rule, words: List(String)) -> Rule {
  set_texts(rule, setting: optional_sections_setting(), value: words)
}

/// Gets the optional sections of `Tests.ArrangeActAssert`.
///
/// Returns the words that `set_optional_sections` set, or `[]`.
///
/// ### Read the optional sections <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/optional_sections.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/tests.{
///   arrange_act_assert, get_optional_sections, set_optional_sections,
/// }
///
/// /// The rule `Tests.ArrangeActAssert` with `// Arrange` optional.
/// pub fn create_optional_rule() -> Rule {
///   arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
///     "Arrange", "Act", "Assert",
///   ])
///   |> set_optional_sections(["Arrange"])
/// }
///
/// /// `["Arrange"]` for `create_optional_rule()`.
/// pub fn get_optional(rule: Rule) -> List(String) {
///   get_optional_sections(rule)
/// }
/// ```
pub fn get_optional_sections(rule: Rule) -> List(String) {
  get_rule_texts(rule, optional_sections_setting())
}

/// Lets neighbouring sections of `Tests.ArrangeActAssert` share one line,
/// such as `// Act and Assert` above one pipe that acts and asserts.
///
/// Returns the rule. Each run of neighbouring `sections` that are all in
/// `words` may be one line, with the words joined: `// Act and Assert`,
/// or `// Arrange, Act and Assert` for three. The line stands in place of
/// the lines of its words, so a test has either the joined line or the
/// lines apart, never both. A word with no neighbour in `words` joins
/// nothing. The default is `[]`: no line is shared, so the call that a
/// test checks and its assertion are statements apart.
///
/// ### A team that acts and asserts in one pipe <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/joined_sections.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/tests.{
///   arrange_act_assert, get_joined_sections, set_joined_sections,
/// }
///
/// /// The rule `Tests.ArrangeActAssert` that allows `// Act and Assert`.
/// pub fn create_joined_rule() -> Rule {
///   arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
///     "Arrange", "Act", "Assert",
///   ])
///   |> set_joined_sections(["Act", "Assert"])
/// }
///
/// /// `["Act", "Assert"]` for `create_joined_rule()`.
/// pub fn get_joined(rule: Rule) -> List(String) {
///   get_joined_sections(rule)
/// }
/// ```
pub fn set_joined_sections(rule: Rule, words: List(String)) -> Rule {
  set_texts(rule, setting: joined_sections_setting(), value: words)
}

/// Gets the sections of `Tests.ArrangeActAssert` that may share one line.
///
/// Returns the words that `set_joined_sections` set, or `[]`.
///
/// ### Read the joined sections <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rules/joined_sections.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/tests.{
///   arrange_act_assert, get_joined_sections, set_joined_sections,
/// }
///
/// /// The rule `Tests.ArrangeActAssert` that allows `// Act and Assert`.
/// pub fn create_joined_rule() -> Rule {
///   arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
///     "Arrange", "Act", "Assert",
///   ])
///   |> set_joined_sections(["Act", "Assert"])
/// }
///
/// /// `["Act", "Assert"]` for `create_joined_rule()`.
/// pub fn get_joined(rule: Rule) -> List(String) {
///   get_joined_sections(rule)
/// }
/// ```
pub fn get_joined_sections(rule: Rule) -> List(String) {
  get_rule_texts(rule, joined_sections_setting())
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
  get_kind(file) == Source && is_public_under_src(file)
}

fn is_public_under_src(file: File) -> Bool {
  is_under_src(split(get_path(file), "/"))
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

fn test_functions_setting() -> TextsSetting {
  create_texts_setting(
    name: "functions",
    description: "The functions that make a test, as my_test/unit.it.",
    default: [],
  )
}

fn sections_setting() -> TextsSetting {
  create_texts_setting(
    name: "sections",
    description: "The words of the sections of a test, in order.",
    default: [],
  )
  |> set_ordered
}

fn optional_sections_setting() -> TextsSetting {
  create_texts_setting(
    name: "optional_sections",
    description: "The sections that a test may leave out.",
    default: [],
  )
}

fn joined_sections_setting() -> TextsSetting {
  create_texts_setting(
    name: "joined_sections",
    description: "The sections whose neighbours may share one line.",
    default: [],
  )
}

fn get_rule_texts(rule: Rule, setting: TextsSetting) -> List(String) {
  get_setting_values(rule)
  |> find_map(get_texts_of(_, setting))
  |> unwrap([])
}

fn get_texts_of(
  value: SettingValue,
  setting: TextsSetting,
) -> Result(List(String), Nil) {
  case value {
    TextsValue(setting: found, value:) if found == setting -> Ok(value)
    _ -> Error(Nil)
  }
}

fn find_unsectioned_tests(files: Files, settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_unsectioned_in_file(_, settings))
}

fn find_unsectioned_in_file(file: File, settings: Settings) -> List(Finding) {
  let module = get_syntax(file)
  let sections = get_texts(settings, sections_setting())
  let check =
    SectionCheck(
      module:,
      source: get_source(file),
      table: create_import_table(module, walk_bound_names(module)),
      functions: get_texts(settings, test_functions_setting()),
      sections:,
      optional: get_texts(settings, optional_sections_setting()),
      runs: get_joined_runs(
        sections,
        get_texts(settings, joined_sections_setting()),
      ),
    )
  get_full_calls(walk_module_expressions(module))
  |> filter_map(get_test_body(_, check))
  |> filter_map(get_section_finding(_, file:, check:))
}

/// The runs of two or more neighbouring sections that are all joined.
fn get_joined_runs(
  sections: List(String),
  joined: List(String),
) -> List(List(String)) {
  sections
  |> chunk(contains(joined, _))
  |> filter(is_joined_run(_, joined))
}

fn is_joined_run(run: List(String), joined: List(String)) -> Bool {
  length(run) > 1 && all(run, contains(joined, _))
}

fn get_test_body(call: FullCall, check: SectionCheck) -> Result(TestBody, Nil) {
  use target <- try(get_target(check.table, call.function))
  use run <- try(get_listed_run(target, call:, functions: check.functions))
  get_run_body(run, check.module)
}

fn get_listed_run(
  target: Target,
  call call: FullCall,
  functions functions: List(String),
) -> Result(Expression, Nil) {
  case is_listed(target, functions, separator: ".") {
    True ->
      get_argument_at(
        labels: ["name", "run"],
        arguments: call.arguments,
        index: 1,
      )
    False -> Error(Nil)
  }
}

/// The body of the function that a test runs: an anonymous function, or a
/// function of the same module.
fn get_run_body(run: Expression, module: Module) -> Result(TestBody, Nil) {
  case run {
    Fn(location:, body:, ..) ->
      Ok(TestBody(at: location, region: location, statements: body))
    Variable(name:, location:) ->
      module.functions
      |> find(has_function_name(_, name))
      |> result.map(create_named_body(_, location))
    _ -> Error(Nil)
  }
}

fn has_function_name(definition: Definition(Function), name: String) -> Bool {
  definition.definition.name == name
}

fn create_named_body(definition: Definition(Function), at: Span) -> TestBody {
  TestBody(
    at:,
    region: definition.definition.location,
    statements: definition.definition.body,
  )
}

fn get_section_finding(
  body: TestBody,
  file file: File,
  check check: SectionCheck,
) -> Result(Finding, Nil) {
  let starts = map(body.statements, get_statement_start)
  let lines =
    get_body_lines(check.source, body.region)
    |> filter(is_between_statements(_, body.statements))
    |> filter_map(get_section_line(_, check))
  use message <- try(get_section_message(lines, starts:, check:))
  Ok(create_finding(file, at: body.at, message:))
}

/// The lines of a body, the first from the start of the function. That
/// line starts with the function itself, so it is never a comment line.
fn get_body_lines(source: String, region: Span) -> List(SourceLine) {
  get_utf8_slice(source, start: region.start, length: region.end - region.start)
  |> split("\n")
  |> split_source_lines(byte: region.start)
}

fn split_source_lines(lines: List(String), byte byte: Int) -> List(SourceLine) {
  case lines {
    [] -> []
    [line, ..rest] -> [
      SourceLine(text: line, byte:),
      ..split_source_lines(rest, byte: byte + get_utf8_byte_count(line) + 1)
    ]
  }
}

/// Whether the line starts outside every statement of the body.
fn is_between_statements(
  line: SourceLine,
  statements: List(Statement),
) -> Bool {
  !any(statements, holds_byte(_, line.byte))
}

fn holds_byte(statement: Statement, byte: Int) -> Bool {
  let span = get_statement_span(statement)
  span.start <= byte && byte < span.end
}

fn get_statement_span(statement: Statement) -> Span {
  case statement {
    Use(location:, ..) | Assignment(location:, ..) | Assert(location:, ..) ->
      location
    Expression(expression) -> expression.location
  }
}

fn get_statement_start(statement: Statement) -> Int {
  get_statement_span(statement).start
}

/// The section that a comment line names: a joined line first, then one
/// word, each as the whole comment or followed by a space or a colon.
fn get_section_line(
  line: SourceLine,
  check: SectionCheck,
) -> Result(SectionLine, Nil) {
  let trimmed = trim_start(line.text)
  use comment <- try(get_comment_text(trimmed))
  let byte =
    line.byte + get_utf8_byte_count(line.text) - get_utf8_byte_count(trimmed)
  let candidates = append(check.runs, map(check.sections, wrap_word))
  candidates
  |> find(is_named_by(comment, _))
  |> result.map(create_section_line(_, byte))
}

fn wrap_word(word: String) -> List(String) {
  [word]
}

fn get_comment_text(line: String) -> Result(String, Nil) {
  case line {
    "///" <> _ -> Error(Nil)
    "// " <> comment -> Ok(comment)
    _ -> Error(Nil)
  }
}

fn is_named_by(comment: String, words: List(String)) -> Bool {
  let text = format_section_text(words)
  comment == text || is_text_start(comment, text)
}

/// Whether the comment starts with the text, and a space or a colon.
fn is_text_start(comment: String, text: String) -> Bool {
  starts_with(comment, text <> " ") || starts_with(comment, text <> ":")
}

fn create_section_line(words: List(String), byte: Int) -> SectionLine {
  SectionLine(words:, text: "// " <> format_section_text(words), byte:)
}

/// The words of a line as it writes them: `Act`, `Act and Assert`, or
/// `Arrange, Act and Assert`.
fn format_section_text(words: List(String)) -> String {
  format_word_list(words)
}

/// The first problem of the lines of a test: a word two times, a required
/// word missing, the lines out of order, or a line with no statement under
/// it.
fn get_section_message(
  lines: List(SectionLine),
  starts starts: List(Int),
  check check: SectionCheck,
) -> Result(String, Nil) {
  case get_repeat_message(lines, check.sections) {
    Ok(message) -> Ok(message)
    Error(Nil) -> get_missing_or_order_message(lines, starts:, check:)
  }
}

fn get_missing_or_order_message(
  lines: List(SectionLine),
  starts starts: List(Int),
  check check: SectionCheck,
) -> Result(String, Nil) {
  case get_missing_words(lines, check) {
    [] -> get_order_or_empty_message(lines, starts:, check:)
    missing -> Ok(format_missing_message(missing, starts:, check:))
  }
}

fn get_order_or_empty_message(
  lines: List(SectionLine),
  starts starts: List(Int),
  check check: SectionCheck,
) -> Result(String, Nil) {
  case get_order_message(lines, check.sections) {
    Ok(message) -> Ok(message)
    Error(Nil) -> get_empty_message(lines, starts)
  }
}

fn get_repeat_message(
  lines: List(SectionLine),
  sections: List(String),
) -> Result(String, Nil) {
  sections
  |> find_map(get_word_repeat(_, lines))
}

fn get_word_repeat(
  word: String,
  lines: List(SectionLine),
) -> Result(String, Nil) {
  case filter(lines, holds_word(_, word)) {
    [first, second, ..] as holding ->
      Ok(format_repeat_message(first, second:, times: length(holding)))
    _ -> Error(Nil)
  }
}

fn holds_word(line: SectionLine, word: String) -> Bool {
  contains(line.words, word)
}

fn format_repeat_message(
  first: SectionLine,
  second second: SectionLine,
  times times: Int,
) -> String {
  case first.text == second.text {
    True ->
      "this test has the line `"
      <> first.text
      <> "` "
      <> to_string(times)
      <> " times: keep one"
    False ->
      "this test has the lines `"
      <> first.text
      <> "` and `"
      <> second.text
      <> "`, which name one section two times: keep one of them"
  }
}

fn get_missing_words(
  lines: List(SectionLine),
  check: SectionCheck,
) -> List(String) {
  let present = flat_map(lines, get_line_words)
  filter(check.sections, is_missing(_, present:, optional: check.optional))
}

fn get_line_words(line: SectionLine) -> List(String) {
  line.words
}

fn is_missing(
  word: String,
  present present: List(String),
  optional optional: List(String),
) -> Bool {
  !contains(present, word) && !contains(optional, word)
}

fn format_missing_message(
  missing: List(String),
  starts starts: List(Int),
  check check: SectionCheck,
) -> String {
  let lines = map(missing, format_line_text)
  let required =
    filter(check.sections, is_missing(_, present: [], optional: check.optional))
  format_missing_start(lines)
  <> format_word_list(lines)
  <> ": put "
  <> format_word_list(map(check.sections, format_guide_word(_, check.optional)))
  <> " each on a line of its own between the statements of the test, in that order"
  <> format_runs_hint(check.runs)
  <> format_split_hint(length(starts) < length(required))
}

fn format_missing_start(lines: List(String)) -> String {
  case lines {
    [_] -> "this test has no line "
    _ -> "this test has no lines "
  }
}

fn format_line_text(word: String) -> String {
  "`// " <> word <> "`"
}

fn format_guide_word(word: String, optional: List(String)) -> String {
  case contains(optional, word) {
    True -> format_line_text(word) <> " (when the test has it)"
    False -> format_line_text(word)
  }
}

fn format_word_list(items: List(String)) -> String {
  case reverse(items) {
    [last, before, ..rest] ->
      join(reverse([before, ..rest]), ", ") <> " and " <> last
    _ -> join(items, "")
  }
}

fn format_runs_hint(runs: List(List(String))) -> String {
  case runs {
    [] -> ""
    _ -> ", or " <> format_word_list(map(runs, format_run_hint))
  }
}

fn format_run_hint(run: List(String)) -> String {
  "`// "
  <> format_section_text(run)
  <> "` in place of "
  <> format_word_list(map(run, format_line_text))
}

fn format_split_hint(too_few: Bool) -> String {
  case too_few {
    True ->
      "; the test has fewer statements than lines, so give the result of the call a name with `let`, then assert on that name"
    False -> ""
  }
}

fn get_order_message(
  lines: List(SectionLine),
  sections: List(String),
) -> Result(String, Nil) {
  case lines {
    [first, second, ..rest] -> check_pair_order(first, second, rest:, sections:)
    _ -> Error(Nil)
  }
}

fn check_pair_order(
  first: SectionLine,
  second: SectionLine,
  rest rest: List(SectionLine),
  sections sections: List(String),
) -> Result(String, Nil) {
  case
    get_section_index(first, sections) < get_section_index(second, sections)
  {
    True -> get_order_message([second, ..rest], sections)
    False -> Ok(format_order_message(first, second:, sections:))
  }
}

fn get_section_index(line: SectionLine, sections: List(String)) -> Int {
  sections
  |> take_while(is_before_line(_, line))
  |> length
}

fn is_before_line(word: String, line: SectionLine) -> Bool {
  !contains(line.words, word)
}

fn format_order_message(
  first: SectionLine,
  second second: SectionLine,
  sections sections: List(String),
) -> String {
  "the line `"
  <> second.text
  <> "` comes after the line `"
  <> first.text
  <> "`: put the lines in the order "
  <> join(map(sections, format_line_text), ", ")
}

fn get_empty_message(
  lines: List(SectionLine),
  starts: List(Int),
) -> Result(String, Nil) {
  case lines {
    [] -> Error(Nil)
    [line, ..rest] -> check_line_has_statement(line, rest:, starts:)
  }
}

fn check_line_has_statement(
  line: SectionLine,
  rest rest: List(SectionLine),
  starts starts: List(Int),
) -> Result(String, Nil) {
  let end = get_next_line_byte(rest)
  case any(starts, is_between(_, from: line.byte, to: end)) {
    True -> get_empty_message(rest, starts)
    False -> Ok(format_empty_message(line))
  }
}

fn get_next_line_byte(lines: List(SectionLine)) -> Int {
  case lines {
    [next, ..] -> next.byte
    [] -> max_byte
  }
}

fn is_between(byte: Int, from from: Int, to to: Int) -> Bool {
  from < byte && byte < to
}

fn format_empty_message(line: SectionLine) -> String {
  "the line `"
  <> line.text
  <> "` has no statement under it: give each line a statement of its own; when the call and the assertion are one pipe, give the result of the call a name with `let`, then assert on that name"
}

fn find_hidden_code(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_hidden_uses(files, texts)
}
