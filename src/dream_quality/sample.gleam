//// The test kit for a rule. A test puts sample code in memory, runs one
//// rule on it, and states the exact problems that it expects. The rule
//// runs the same way as in a run of the command: the same check of the
//// rule, the same include and exclude, the same input, and the same
//// `nolint` comments with the four rules of the exceptions. The kit needs
//// no test framework.

import dream_errors.{type Error as DreamError, get_cause}
import dream_quality.{
  type Edit, type FileOutcome, type LintReport, type Problem, type ProblemFix,
  type QualityError, type Rule, type RuleProblem, type ValidRules, Problem,
  SourceFile, byte_to_position, get_name, get_severity, get_text_paths,
  is_text_check, is_types_check, run_rules_on_sources,
  run_typed_rules_on_sources, validate_rules,
}
import dream_quality/internal/cli/diagnostics.{
  format_lint_error, format_rule_problem,
}
import dream_quality/internal/cli/type_run.{format_types_error}
import dream_quality/internal/exceptions/exception_rules.{names}
import dream_quality/internal/files/glob.{is_match}
import dream_quality/internal/files/rule_files.{is_skipped}
import dream_quality/internal/fix/edits.{
  type EditFailure, OverlappingEdits, apply_edits,
}
import dream_quality/internal/report/lines.{format_diagnostic, join_lines}
import dream_quality/internal/syntax/byte.{get_utf8_byte_count}
import dream_quality/internal/types/sample_package.{
  SampleText, load_sample_types,
}
import dream_quality/rules/exceptions.{get_exception_rules}
import dream_quality/severity.{Off}
import dream_quality/types.{type PublicTypes, type TypesError, has_module}
import glance.{Span, module}
import gleam/int.{to_string}
import gleam/list.{
  all, any, append, drop, filter, find, flat_map, reverse, sort, try_each,
  try_map,
}
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order, break_tie}
import gleam/result.{is_ok, map_error, partition, replace_error, try}
import gleam/string.{drop_end, drop_start, ends_with, join, split, split_once}

/// Sample code for a test: one file, or several files that a rule sees
/// together. A sample always has a first file, so a test can never run a
/// rule on nothing.
pub opaque type Sample {
  Sample(first: SampleFile, rest: List(SampleFile))
}

type SampleFile {
  SampleFile(path: String, source: String)
}

/// The result of a rule that ran on a sample.
pub opaque type SampleRun {
  SampleRun(
    rule: Rule,
    files: List(SampleFile),
    problems: List(Problem),
    fixes: List(ProblemFix),
  )
}

/// Why a rule did not run on a sample. A test that expects no problem
/// fails on each of these, so it never passes for the wrong reason.
pub type SampleError {
  /// The path is not a path in a package: it must be relative, and have no
  /// empty, `.` or `..` part. A path that ends in `.gleam` is a module, and
  /// needs a module name before `.gleam`. Any other path is a text file,
  /// such as `gleam.toml`, for a rule with the check `OnTexts`.
  InvalidPath(path: String)
  /// Two files of the sample have the same path.
  DuplicatePath(path: String)
  /// The rule has a problem that stops a real run, such as a setting below
  /// its least value or an input that it does not allow.
  InvalidRule(problems: List(RuleProblem))
  /// The severity of the rule is `Off`, so a real run does not run it.
  RuleOff(rule: String)
  /// The include and the exclude of the rule leave out every file of the
  /// sample.
  NoFileCovered(rule: String)
  /// A file does not parse, or the rule reported a place that is not in
  /// its file. Each error names its file.
  BrokenFiles(errors: List(DreamError(QualityError)))
  /// The rule reads types, and the compiler gave none for the sample: its
  /// code does not compile, it imports a package that the project does
  /// not have, or the command `gleam` is missing.
  TypesUnavailable(error: TypesError)
  /// The rule reads types, and no file of the sample that it covers is a
  /// public module under `src`, so it looked at nothing.
  NoPublicFile(rule: String)
  /// `get_fixed_source` names a path that is not a file of the sample.
  NoSuchFile(path: String)
  /// Two edits of the fixes in the file overlap, so no order of them is
  /// certain.
  EditsOverlap(path: String)
  /// An edit of the fixes in the file has a span that is not in the text
  /// of the file.
  EditOutsideText(path: String)
}

/// A problem that a test expects: the code where it starts, and its
/// message, or a whole file and its message.
pub opaque type ExpectedProblem {
  ExpectedProblem(
    at: String,
    path: Option(String),
    message: String,
    whole_file: Bool,
  )
}

/// A place in a file of the sample where the text of an expected problem
/// starts.
pub type TextPlace {
  /// One place.
  TextPlace(
    /// The path of the file.
    path: String,
    /// The line, counted from 1.
    line: Int,
    /// The column, counted in graphemes from 1.
    column: Int,
  )
}

/// Why the problems of a run are not the problems that a test expects.
pub type Mismatch {
  /// The rule did not run.
  NotRun(error: SampleError)
  /// The text of an expected problem is not in the sample exactly once.
  /// `places` holds each place where it is: none, or more than one.
  UnclearPlace(
    /// The text of the expected problem.
    at: String,
    /// The path that the expected problem names, if any.
    path: Option(String),
    /// Each place of the text.
    places: List(TextPlace),
    /// What the rule reported, so the author can copy the right text.
    reported: List(Problem),
  )
  /// The rule reported other problems. Each expected problem carries the
  /// name and the severity of the rule that the test runs.
  OtherProblems(expected: List(Problem), reported: List(Problem))
}

/// Makes a sample with one file. The path decides the module name and the
/// kind, as in a real run: a path under `src` is source code, under `test`
/// test code and under `dev` dev code.
///
/// Returns the sample. The path is checked when a rule runs.
///
/// ### Make a sample <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/sample.{type Sample, create_sample}
///
/// /// A sample of one source module.
/// pub fn create_cart_sample() -> Sample {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn cart_total() { 1 }",
///   )
/// }
/// ```
pub fn create_sample(path path: String, source source: String) -> Sample {
  Sample(first: SampleFile(path:, source:), rest: [])
}

/// Adds a file to a sample, for a rule that compares files.
///
/// Returns the sample with the new file after the others. Each file of a
/// sample reports problems, and a rule with the input `AllFiles` sees them
/// all.
///
/// ### Make a sample of two files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_two_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/sample.{
///   type ExpectedProblem, type Sample, add_file, create_expected_problem,
///   create_sample, set_path,
/// }
///
/// /// A source module and its test module, with the same function in both.
/// pub fn create_cart_and_test_sample() -> Sample {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn cart_total() { 1 }",
///   )
///   |> add_file(path: "test/cart.gleam", source: "pub fn cart_total() { 1 }")
/// }
///
/// /// The problem in the source module only.
/// pub fn expect_source_problem() -> ExpectedProblem {
///   create_expected_problem(
///     at: "pub fn cart_total",
///     message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///   )
///   |> set_path("src/shop/cart.gleam")
/// }
/// ```
pub fn add_file(
  sample sample: Sample,
  path path: String,
  source source: String,
) -> Sample {
  Sample(..sample, rest: append(sample.rest, [SampleFile(path:, source:)]))
}

/// Runs one rule on the sample, the same way as a run of the command with
/// only this rule and the four rules of the exceptions. A rule of the
/// exceptions runs alone, as with `--only`.
///
/// Returns the run, or the `SampleError` that stopped it. The kit is
/// stricter than the command in two places: a file that does not parse
/// stops the whole sample, and a rule that covers no file of the sample is
/// an error. A pattern of the rule that matches no file is not an error.
/// The four rules of the exceptions run with their defaults.
///
/// ### Run a rule on a sample <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/sample.{
///   type Mismatch, create_expected_problem, create_sample, run_rule,
///   validate_problems,
/// }
///
/// /// Checks that the rule reports a name that repeats the module name, and
/// /// nothing else.
/// pub fn validate_cart_total() -> Result(Nil, Mismatch) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn cart_total() { 1 }",
///   )
///   |> run_rule(no_module_prefix())
///   |> validate_problems([
///     create_expected_problem(
///       at: "pub fn cart_total",
///       message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///     ),
///   ])
/// }
/// ```
pub fn run_rule(sample: Sample, rule: Rule) -> Result(SampleRun, SampleError) {
  let files = sort([sample.first, ..sample.rest], compare_files)
  use _ <- try(try_each(files, validate_path))
  use _ <- try(validate_unique_paths(files))
  use rules <- try(map_error(validate_rules(get_run_rules(rule)), InvalidRule))
  use _ <- try(validate_rule_on(rule))
  use _ <- try(validate_covered(rule, files))
  use types <- try(load_types(rule, files))
  use _ <- try(validate_public(rule, files:, types:))
  let outcomes =
    run_sources(list.map(files, create_source_file(_, rule)), rules, types:)
  case partition(list.map(outcomes, get_outcome_report)) {
    #(reports, []) ->
      Ok(SampleRun(
        rule:,
        files:,
        problems: reports
          |> flat_map(get_report_problems)
          |> sort(compare_problems),
        fixes: flat_map(reports, get_report_fixes),
      ))
    #(_, errors) -> Error(BrokenFiles(reverse(errors)))
  }
}

/// Gives the fixes of a run on a sample.
///
/// Returns each fix with the problem that it removes, in the order of the
/// files and the problems. A problem that a `nolint` comment covers has no
/// fix here.
///
/// ### List the fixes of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_fix_titles.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type ProblemFix}
/// import dream_quality/rules/modules.{no_needless_qualification}
/// import dream_quality/sample.{
///   type SampleError, create_sample, get_fixes, run_rule,
/// }
/// import gleam/list
/// import gleam/result.{map}
///
/// /// Runs a rule on a sample, and gives the title of each fix.
/// pub fn list_fix_titles() -> Result(List(String), SampleError) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
///   )
///   |> run_rule(no_needless_qualification())
///   |> map(get_fixes)
///   |> map(list.map(_, get_fix_title))
/// }
///
/// fn get_fix_title(found: ProblemFix) -> String {
///   found.fix.title
/// }
/// ```
pub fn get_fixes(run: SampleRun) -> List(ProblemFix) {
  run.fixes
}

/// Gives the source of a file of the sample after the fixes of the run, as
/// the command `fix` makes them in one round with one rule. Two fixes can
/// share an edit, such as the names that they add to one import.
///
/// Returns an error with the cause `NoSuchFile` when the sample has no file
/// at the path, with the cause `EditsOverlap` when two edits in the file
/// overlap, and with the cause `EditOutsideText` when an edit has a span
/// that is not in the text of the file.
///
/// ### Test the fix of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_fixes.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/modules.{no_needless_qualification}
/// import dream_quality/sample.{
///   type SampleError, create_sample, get_fixed_source, run_rule,
/// }
/// import gleam/result.{try}
///
/// /// Runs a rule on a sample, makes its fixes, and gives the new source.
/// pub fn show_fixed_import() -> Result(String, SampleError) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
///   )
///   |> run_rule(no_needless_qualification())
///   |> try(get_fixed_source(_, path: "src/shop/cart.gleam"))
/// }
/// ```
pub fn get_fixed_source(
  run: SampleRun,
  path path: String,
) -> Result(String, SampleError) {
  use file <- try(
    find(run.files, has_sample_path(_, path))
    |> replace_error(NoSuchFile(path)),
  )
  run.fixes
  |> flat_map(get_fix_edits)
  |> filter(is_edit_of(_, path))
  |> apply_edits(file.source, _)
  |> map_error(create_edit_error(_, path))
}

/// Gives the problems of a run on a sample.
///
/// Returns the problems in the order of their paths and places, each with
/// its rule, severity, line, column, message and line of code. A problem
/// of a `nolint` comment has the name of a rule of the exceptions.
///
/// ### Read the lines of the problems <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/sample.{
///   type SampleError, create_sample, format_problems, get_problems, run_rule,
/// }
/// import gleam/result.{map}
///
/// /// Runs a rule on a sample and shows what it reported.
/// pub fn show_nested_case() -> Result(String, SampleError) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn get_total(a, b) {\n  case a {\n    _ -> case b { _ -> 1 }\n  }\n}\n",
///   )
///   |> run_rule(no_nested_case(max_depth: 1))
///   |> map(get_problems)
///   |> map(format_problems)
/// }
/// ```
pub fn get_problems(run: SampleRun) -> List(Problem) {
  run.problems
}

/// Makes a problem that a test expects. `at` is the code where the problem
/// starts, and it must be in the sample exactly once. `message` is the
/// whole message of the problem.
///
/// Returns the expected problem. Give it to `validate_problems`.
///
/// ### Expect a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_run.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/sample.{
///   type Mismatch, create_expected_problem, create_sample, run_rule,
///   validate_problems,
/// }
///
/// /// Checks that the rule reports a name that repeats the module name, and
/// /// nothing else.
/// pub fn validate_cart_total() -> Result(Nil, Mismatch) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn cart_total() { 1 }",
///   )
///   |> run_rule(no_module_prefix())
///   |> validate_problems([
///     create_expected_problem(
///       at: "pub fn cart_total",
///       message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///     ),
///   ])
/// }
/// ```
pub fn create_expected_problem(
  at at: String,
  message message: String,
) -> ExpectedProblem {
  ExpectedProblem(at:, path: None, message:, whole_file: False)
}

/// Makes a problem that a test expects about a whole file, such as a file
/// that must exist and does not. It has no code, so `at` is not needed.
///
/// Returns the expected problem, which `validate_problems` compares by its
/// path and its message.
///
/// ### Expect a file that does not exist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_missing_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/sample.{
///   type Mismatch, create_expected_file_problem, create_sample, run_rule,
///   validate_problems,
/// }
/// import snippets/doc/necessary_file.{necessary_files}
///
/// /// Checks that the rule reports the files that a package with only a
/// /// README.md does not have.
/// pub fn validate_missing_files() -> Result(Nil, Mismatch) {
///   create_sample(path: "README.md", source: "# Shop\n")
///   |> run_rule(necessary_files())
///   |> validate_problems([
///     create_expected_file_problem(
///       path: "CHANGELOG.md",
///       message: "CHANGELOG.md does not exist: add it",
///     ),
///     create_expected_file_problem(
///       path: "LICENSE",
///       message: "LICENSE does not exist: add it",
///     ),
///   ])
/// }
/// ```
pub fn create_expected_file_problem(
  path path: String,
  message message: String,
) -> ExpectedProblem {
  ExpectedProblem(at: "", path: Some(path), message:, whole_file: True)
}

/// Says which file of the sample holds the code of an expected problem,
/// for files with the same code.
///
/// Returns the expected problem with the path.
///
/// ### Expect a problem in one of two files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_two_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/sample.{
///   type ExpectedProblem, type Sample, add_file, create_expected_problem,
///   create_sample, set_path,
/// }
///
/// /// A source module and its test module, with the same function in both.
/// pub fn create_cart_and_test_sample() -> Sample {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn cart_total() { 1 }",
///   )
///   |> add_file(path: "test/cart.gleam", source: "pub fn cart_total() { 1 }")
/// }
///
/// /// The problem in the source module only.
/// pub fn expect_source_problem() -> ExpectedProblem {
///   create_expected_problem(
///     at: "pub fn cart_total",
///     message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///   )
///   |> set_path("src/shop/cart.gleam")
/// }
/// ```
pub fn set_path(expected: ExpectedProblem, path: String) -> ExpectedProblem {
  ExpectedProblem(..expected, path: Some(path))
}

/// Compares the problems of a run with the problems that a test expects.
///
/// Returns `Ok(Nil)` only when the rule ran and reported exactly these
/// problems, each at the place where its text starts, with its message.
/// The order does not matter, and the same problem reported two times
/// counts two times. An empty list expects no problem. Returns the
/// `Mismatch` in all other cases, also when the rule did not run.
///
/// ### Check a rule with plain assert <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/sample.{
///   create_expected_problem, create_sample, format_mismatch, run_rule,
///   validate_problems,
/// }
/// import gleam/result.{map_error}
///
/// /// A gleeunit test: plain `assert`, with the text of a mismatch when the
/// /// rule reports something else.
/// pub fn reports_a_name_that_repeats_the_module_test() {
///   let outcome =
///     create_sample(
///       path: "src/shop/cart.gleam",
///       source: "pub fn cart_total() { 1 }",
///     )
///     |> run_rule(no_module_prefix())
///     |> validate_problems([
///       create_expected_problem(
///         at: "pub fn cart_total",
///         message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///       ),
///     ])
///     |> map_error(format_mismatch)
///   assert outcome == Ok(Nil)
/// }
/// ```
pub fn validate_problems(
  run: Result(SampleRun, SampleError),
  expected: List(ExpectedProblem),
) -> Result(Nil, Mismatch) {
  use run <- try(map_error(run, NotRun))
  use placed <- try(try_map(expected, validate_expected_place(_, run)))
  let placed = sort(placed, compare_problems)
  case
    list.map(placed, get_problem_key) == list.map(run.problems, get_problem_key)
  {
    True -> Ok(Nil)
    False -> Error(OtherProblems(expected: placed, reported: run.problems))
  }
}

/// Formats a mismatch as text for a test report.
///
/// Returns lines that say what went wrong and what to change. For other
/// problems, the text has the expected problems and then the reported
/// problems, in the form of `format_problems`.
///
/// ### Show a mismatch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/names.{no_module_prefix}
/// import dream_quality/sample.{
///   create_expected_problem, create_sample, format_mismatch, run_rule,
///   validate_problems,
/// }
/// import gleam/result.{map_error}
///
/// /// A gleeunit test: plain `assert`, with the text of a mismatch when the
/// /// rule reports something else.
/// pub fn reports_a_name_that_repeats_the_module_test() {
///   let outcome =
///     create_sample(
///       path: "src/shop/cart.gleam",
///       source: "pub fn cart_total() { 1 }",
///     )
///     |> run_rule(no_module_prefix())
///     |> validate_problems([
///       create_expected_problem(
///         at: "pub fn cart_total",
///         message: "the function name starts with the module name cart: remove it, or name the module after its subject",
///       ),
///     ])
///     |> map_error(format_mismatch)
///   assert outcome == Ok(Nil)
/// }
/// ```
pub fn format_mismatch(mismatch: Mismatch) -> String {
  case mismatch {
    NotRun(error:) -> "The rule did not run: " <> format_sample_error(error)
    UnclearPlace(at: "", ..) ->
      "The text of an expected problem is empty. Write the code where the problem starts."
    UnclearPlace(at:, path:, places: [], reported:) ->
      "The sample does not have the text \""
      <> at
      <> "\""
      <> format_in_path(path)
      <> ". Write the code where the problem starts.\nReported:\n"
      <> format_problems(reported)
    UnclearPlace(at:, path:, places:, reported:) ->
      "The sample has the text \""
      <> at
      <> "\""
      <> format_in_path(path)
      <> " "
      <> to_string(list.length(places))
      <> " times: at "
      <> join(list.map(places, format_text_place), ", ")
      <> ". Write a longer text, or name the file with set_path.\nReported:\n"
      <> format_problems(reported)
    OtherProblems(expected:, reported:) ->
      "Expected:\n"
      <> format_problems(expected)
      <> "\nReported:\n"
      <> format_problems(reported)
  }
}

/// Formats problems as text for a test report: for each problem, its
/// path, line, column and code from its place to the end of the line, and
/// under it the message.
///
/// Returns the lines, or `no problems` for an empty list.
///
/// ### Show the problems of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/sample_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/code.{no_nested_case}
/// import dream_quality/sample.{
///   type SampleError, create_sample, format_problems, get_problems, run_rule,
/// }
/// import gleam/result.{map}
///
/// /// Runs a rule on a sample and shows what it reported.
/// pub fn show_nested_case() -> Result(String, SampleError) {
///   create_sample(
///     path: "src/shop/cart.gleam",
///     source: "pub fn get_total(a, b) {\n  case a {\n    _ -> case b { _ -> 1 }\n  }\n}\n",
///   )
///   |> run_rule(no_nested_case(max_depth: 1))
///   |> map(get_problems)
///   |> map(format_problems)
/// }
/// ```
pub fn format_problems(problems: List(Problem)) -> String {
  case problems {
    [] -> "no problems"
    _ -> join(list.map(problems, format_problem), "\n")
  }
}

fn create_edit_error(failure: EditFailure, path: String) -> SampleError {
  case failure {
    OverlappingEdits -> EditsOverlap(path)
    edits.EditOutsideText -> EditOutsideText(path)
  }
}

fn has_sample_path(file: SampleFile, path: String) -> Bool {
  file.path == path
}

fn get_fix_edits(problem_fix: ProblemFix) -> List(Edit) {
  problem_fix.fix.edits
}

fn is_edit_of(edit: Edit, path: String) -> Bool {
  edit.path == path
}

/// A problem about a whole file has only its path and its message.
fn format_problem(problem: Problem) -> String {
  case problem.line {
    0 -> problem.path <> "\n    " <> join_lines(problem.message)
    _ -> format_line_problem(problem)
  }
}

fn format_line_problem(problem: Problem) -> String {
  problem.path
  <> ":"
  <> to_string(problem.line)
  <> ":"
  <> to_string(problem.column)
  <> "  "
  <> drop_start(problem.code, problem.column - 1)
  <> "\n    "
  <> join_lines(problem.message)
}

fn format_text_place(place: TextPlace) -> String {
  place.path <> ":" <> to_string(place.line) <> ":" <> to_string(place.column)
}

fn format_in_path(path: Option(String)) -> String {
  case path {
    Some(path) -> " in " <> path
    None -> ""
  }
}

fn format_sample_error(error: SampleError) -> String {
  case error {
    InvalidPath(path:) ->
      "the path \""
      <> path
      <> "\" is not a path in a package: give a relative path with no empty, . or .. part, such as src/shop/cart.gleam or gleam.toml"
    DuplicatePath(path:) ->
      "the sample has two files at " <> path <> ": give each file its own path"
    InvalidRule(problems:) ->
      problems
      |> list.map(format_rule_problem)
      |> list.map(format_diagnostic)
      |> join("; ")
    RuleOff(rule:) ->
      rule <> " is off: give it the severity Error or Warn to test it"
    NoFileCovered(rule:) ->
      rule
      <> " covers no file of the sample: check its include and exclude, and the paths of the sample"
    NoSuchFile(path:) ->
      "the sample has no file at "
      <> path
      <> ": give the path of one of its files"
    EditOutsideText(path:) ->
      "a fix changes a place that is not in the text of "
      <> path
      <> ": make each edit of the fix name a place in the text"
    EditsOverlap(path:) ->
      "two fixes change the same place in "
      <> path
      <> ": make each fix change its own place, or make one fix that does both"
    TypesUnavailable(error:) -> format_types_error(error)
    NoPublicFile(rule:) ->
      rule
      <> " reads the types of the public API, and no file of the sample that it covers is a public module under src: put the code in a public module"
    BrokenFiles(errors:) ->
      errors
      |> list.map(format_file_error)
      |> join("; ")
  }
}

fn format_file_error(error: DreamError(QualityError)) -> String {
  format_diagnostic(format_lint_error(error, get_error_path(error)))
}

/// The path that each error of a file names.
fn get_error_path(error: DreamError(QualityError)) -> String {
  error
  |> get_cause
  |> get_cause_path
}

fn get_cause_path(error: QualityError) -> String {
  error.path
}

fn compare_files(a: SampleFile, b: SampleFile) -> Order {
  string.compare(a.path, b.path)
}

fn validate_path(file: SampleFile) -> Result(Nil, SampleError) {
  case is_sample_path(file.path) {
    True -> Ok(Nil)
    False -> Error(InvalidPath(file.path))
  }
}

/// A relative path with no empty, `.` or `..` part and no backslash. A
/// module needs a name before `.gleam`.
fn is_sample_path(path: String) -> Bool {
  let parts = split(path, "/")
  !string.contains(path, "\\") && !any(parts, is_bad_path_part)
}

fn is_module_path(path: String) -> Bool {
  ends_with(path, ".gleam")
}

fn is_bad_path_part(part: String) -> Bool {
  list.contains(["", ".", "..", ".gleam"], part)
}

/// The first path that two files share. The files are in the order of
/// their paths, so two equal paths are next to each other.
fn validate_unique_paths(files: List(SampleFile)) -> Result(Nil, SampleError) {
  case files {
    [first, second, ..] if first.path == second.path ->
      Error(DuplicatePath(first.path))
    [_, ..rest] -> validate_unique_paths(rest)
    [] -> Ok(Nil)
  }
}

fn validate_rule_on(rule: Rule) -> Result(Nil, SampleError) {
  case get_severity(rule) {
    Off -> Error(RuleOff(get_name(rule)))
    _ -> Ok(Nil)
  }
}

fn validate_covered(
  rule: Rule,
  files: List(SampleFile),
) -> Result(Nil, SampleError) {
  case all(files, is_skipped_file(_, rule)), is_paths_only(rule) {
    True, False -> Error(NoFileCovered(get_name(rule)))
    _, _ -> Ok(Nil)
  }
}

/// A check of texts with no path reads no file, and gets only the paths
/// of the sample.
fn is_paths_only(rule: Rule) -> Bool {
  is_text_check(rule) && get_text_paths(rule) == []
}

/// A file that the rule does not report in: a module for a rule that reads
/// texts, a text that the rule does not name, or a file that its include
/// or exclude leave out.
fn is_skipped_file(file: SampleFile, rule: Rule) -> Bool {
  is_other_input(file, rule) || is_skipped(rule, file.path)
}

/// A file that the input of the rule does not read: not a module for a
/// rule of modules, and not one of its paths for a rule of texts.
fn is_other_input(file: SampleFile, rule: Rule) -> Bool {
  case is_text_check(rule) {
    False -> !is_module_path(file.path)
    True -> is_other_text(file.path, get_text_paths(rule))
  }
}

fn is_other_text(path: String, paths: List(String)) -> Bool {
  !any(paths, is_match(_, path)) || is_module_path(path)
}

fn create_source_file(
  file: SampleFile,
  rule: Rule,
) -> dream_quality.SourceFile {
  SourceFile(
    path: file.path,
    source: file.source,
    skipped_rules: filter([rule], is_skipped(_, file.path)),
  )
}

/// The types of the sample, for a rule that reads them. A sample with a
/// module that does not parse gets none, and the run then stops with the
/// parse error, as for any rule.
/// Whether the rule reads types, and each file of the sample parses.
fn is_typed_sample(rule: Rule, files: List(SampleFile)) -> Bool {
  is_types_check(rule) && all(files, is_parsed)
}

fn load_types(
  rule: Rule,
  files: List(SampleFile),
) -> Result(Option(PublicTypes), SampleError) {
  case is_typed_sample(rule, files) {
    True ->
      list.map(files, create_sample_text)
      |> load_sample_types
      |> result.map(Some)
      |> map_error(TypesUnavailable)
    False -> Ok(None)
  }
}

fn is_parsed(file: SampleFile) -> Bool {
  !ends_with(file.path, ".gleam") || is_ok(module(file.source))
}

fn create_sample_text(file: SampleFile) -> sample_package.SampleText {
  SampleText(path: file.path, text: file.source)
}

fn validate_public(
  rule: Rule,
  files files: List(SampleFile),
  types types: Option(PublicTypes),
) -> Result(Nil, SampleError) {
  case types {
    Some(types) -> validate_public_file(rule, files:, types:)
    None -> Ok(Nil)
  }
}

fn validate_public_file(
  rule: Rule,
  files files: List(SampleFile),
  types types: PublicTypes,
) -> Result(Nil, SampleError) {
  case any(files, is_covered_public_file(_, rule:, types:)) {
    True -> Ok(Nil)
    False -> Error(NoPublicFile(get_name(rule)))
  }
}

fn is_covered_public_file(
  file: SampleFile,
  rule rule: Rule,
  types types: PublicTypes,
) -> Bool {
  case split(file.path, "/"), ends_with(file.path, ".gleam") {
    ["src", ..], True ->
      !is_skipped(rule, file.path)
      && has_module(types, file.path |> drop_start(4) |> drop_end(6))
    _, _ -> False
  }
}

fn run_sources(
  files: List(dream_quality.SourceFile),
  rules: ValidRules,
  types types: Option(PublicTypes),
) -> List(FileOutcome) {
  case types {
    Some(types) -> run_typed_rules_on_sources(files, rules, types:)
    None -> run_rules_on_sources(files, rules)
  }
}

/// The rule and the four rules of the exceptions, as `--only` runs them.
/// A rule of the exceptions runs alone.
fn get_run_rules(rule: Rule) -> List(Rule) {
  case list.contains(names, get_name(rule)) {
    True -> [rule]
    False -> [rule, ..get_exception_rules()]
  }
}

fn get_outcome_report(
  outcome: FileOutcome,
) -> Result(LintReport, DreamError(QualityError)) {
  outcome.report
}

fn get_report_problems(report: LintReport) -> List(Problem) {
  report.problems
}

fn get_report_fixes(report: LintReport) -> List(ProblemFix) {
  report.fixes
}

/// What a test compares of a problem: its path, the byte where it
/// starts, and its message.
fn get_problem_key(problem: Problem) -> #(String, Int, String) {
  #(problem.path, problem.span.start, problem.message)
}

/// Problems sort by path, then by the byte where they start, then by
/// message, then by rule. A problem is compared by its path, its start and
/// its message; the rule and the severity of an expected problem come
/// from the run.
fn compare_problems(a: Problem, b: Problem) -> Order {
  string.compare(a.path, b.path)
  |> break_tie(int.compare(a.span.start, b.span.start))
  |> break_tie(string.compare(a.message, b.message))
}

/// The expected problem at the one place of its text, as a problem of the
/// rule of the run.
fn validate_expected_place(
  expected: ExpectedProblem,
  run: SampleRun,
) -> Result(Problem, Mismatch) {
  case expected.whole_file {
    True -> Ok(create_whole_file_problem(expected, run.rule))
    False -> validate_code_place(expected, run)
  }
}

/// A problem about a whole file, as a run makes it: the line 0, and no
/// code.
fn create_whole_file_problem(expected: ExpectedProblem, rule: Rule) -> Problem {
  Problem(
    suggestion: None,
    part: None,
    path: option.unwrap(expected.path, ""),
    rule: get_name(rule),
    severity: get_severity(rule),
    span: Span(start: 0, end: 0),
    line: 0,
    column: 0,
    message: expected.message,
    code: "",
  )
}

fn validate_code_place(
  expected: ExpectedProblem,
  run: SampleRun,
) -> Result(Problem, Mismatch) {
  let places =
    run.files
    |> filter(is_named_file(_, expected.path))
    |> flat_map(get_text_starts(_, expected.at))
  validate_single_place(expected, places:, run:)
}

/// The one place of the text, or an error when the text is empty or not at
/// one place.
fn validate_single_place(
  expected: ExpectedProblem,
  places places: List(#(SampleFile, Int)),
  run run: SampleRun,
) -> Result(Problem, Mismatch) {
  case expected.at, places {
    "", _ -> Error(create_unclear_place(expected, places: [], run:))
    _, [#(file, start)] ->
      Ok(create_placed_problem(expected, file:, start:, rule: run.rule))
    _, _ -> Error(create_unclear_place(expected, places:, run:))
  }
}

fn is_named_file(file: SampleFile, path: Option(String)) -> Bool {
  case path {
    Some(path) -> file.path == path
    None -> True
  }
}

fn create_unclear_place(
  expected: ExpectedProblem,
  places places: List(#(SampleFile, Int)),
  run run: SampleRun,
) -> Mismatch {
  UnclearPlace(
    at: expected.at,
    path: expected.path,
    places: list.map(places, create_text_place),
    reported: run.problems,
  )
}

fn create_text_place(place: #(SampleFile, Int)) -> TextPlace {
  let #(file, start) = place
  let #(line, column) = byte_to_position(file.source, start)
  TextPlace(path: file.path, line:, column:)
}

/// Each byte of the file where the text starts, also where two places of
/// the text overlap.
fn get_text_starts(file: SampleFile, text: String) -> List(#(SampleFile, Int)) {
  file.source
  |> walk_text_starts(text:, offset: 0)
  |> list.map(create_file_start(_, file))
}

fn create_file_start(start: Int, file: SampleFile) -> #(SampleFile, Int) {
  #(file, start)
}

fn walk_text_starts(
  source: String,
  text text: String,
  offset offset: Int,
) -> List(Int) {
  case split_once(source, text) {
    Error(Nil) -> []
    Ok(#(before, _)) -> {
      let from = drop_start(source, string.length(before))
      let start = offset + get_utf8_byte_count(before)
      let step = get_first_grapheme_bytes(from)
      [
        start,
        ..walk_text_starts(drop_start(from, 1), text:, offset: start + step)
      ]
    }
  }
}

fn get_first_grapheme_bytes(text: String) -> Int {
  text
  |> string.first
  |> result.unwrap("")
  |> get_utf8_byte_count
}

fn create_placed_problem(
  expected: ExpectedProblem,
  file file: SampleFile,
  start start: Int,
  rule rule: Rule,
) -> Problem {
  let #(line, column) = byte_to_position(file.source, start)
  Problem(
    suggestion: None,
    part: None,
    path: file.path,
    rule: get_name(rule),
    severity: get_severity(rule),
    span: Span(start: start, end: start + get_utf8_byte_count(expected.at)),
    line: line,
    column: column,
    message: expected.message,
    code: get_line_code(file.source, line),
  )
}

/// The text of a line of a source, without its line break.
fn get_line_code(source: String, line: Int) -> String {
  let text =
    source
    |> split("\n")
    |> drop(line - 1)
    |> list.first
    |> result.unwrap("")
  case ends_with(text, "\r") {
    True -> drop_end(text, 1)
    False -> text
  }
}
