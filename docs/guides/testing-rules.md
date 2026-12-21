# Testing rules

You wrote a rule, and you want to know that it reports the right code and nothing else. This guide tests the rule `Team.LongFunctionName` of the [writing rules guide](writing-rules.md) with the test kit, from the first test to a test that fails.

The kit runs one rule on sample code in memory. It runs the rule the same way as the command does: the same check, input, include and exclude, and the same `nolint` comments. So a rule that passes its tests acts the same way in a real run.

## Contents

- [Add the matcher](#add-the-matcher)
- [Write the tests](#write-the-tests)
- [Read a failed test](#read-a-failed-test)
- [Test a rule that compares files](#test-a-rule-that-compares-files)
- [Test a rule that reads types](#test-a-rule-that-reads-types)
- [Test a fix](#test-a-fix)
- [Test without Dream Test](#test-without-dream-test)
- [How the kit runs a rule](#how-the-kit-runs-a-rule)
- [Try to make the rule fail](#try-to-make-the-rule-fail)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Add the matcher

The kit is the module `dream_quality/sample`. It needs no test framework. For Dream Test, one matcher connects the two. Copy this file to `test/matchers/have_problems.gleam` in your package:

### The matcher <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/matchers/have_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
//// The Dream Test matcher of the test kit. All the logic is in
//// `dream_quality/sample`; this file only turns a mismatch into a failure
//// that Dream Test can show.

import dream_quality/sample.{
  type ExpectedProblem, type SampleError, type SampleRun, OtherProblems,
  format_mismatch, format_problems, validate_problems,
}
import dream_test/types.{
  type MatchResult, AssertionFailure, CustomMatcherFailure, EqualityFailure,
  MatchFailed, MatchOk,
}
import gleam/option.{Some}

/// Pass when the rule ran and reported exactly the expected problems. An
/// empty list expects no problem.
///
/// ## Example
///
/// ```gleam
/// sample
/// |> run_rule(no_module_prefix())
/// |> should
/// |> have_problems([create_expected_problem(at: "pub fn cart_total", message:)])
/// |> or_fail_with("Expected a problem on cart_total")
/// ```
pub fn have_problems(
  result: MatchResult(Result(SampleRun, SampleError)),
  expected: List(ExpectedProblem),
) -> MatchResult(Result(SampleRun, SampleError)) {
  case result {
    MatchFailed(failure) -> MatchFailed(failure)
    MatchOk(run) -> compare_problems(run, expected)
  }
}

fn compare_problems(
  run: Result(SampleRun, SampleError),
  expected: List(ExpectedProblem),
) -> MatchResult(Result(SampleRun, SampleError)) {
  case validate_problems(run, expected) {
    Ok(Nil) -> MatchOk(run)
    Error(OtherProblems(expected:, reported:)) ->
      MatchFailed(AssertionFailure(
        operator: "have_problems",
        message: "",
        payload: Some(EqualityFailure(
          actual: format_problems(reported),
          expected: format_problems(expected),
        )),
      ))
    Error(mismatch) ->
      MatchFailed(AssertionFailure(
        operator: "have_problems",
        message: "",
        payload: Some(CustomMatcherFailure(
          actual: "nothing was compared",
          description: format_mismatch(mismatch),
        )),
      ))
  }
}
```

## Write the tests

Each test makes a sample with `create_sample`, runs the rule with `run_rule`, and states each problem that it expects with `create_expected_problem`:

- `at` is the code where the problem starts. It must be in the sample exactly once.
- `message` is the whole message of the problem.

The path of the sample decides the module name and the kind, as in a real run: a path under `src` is source code, under `test` test code and under `dev` dev code.

### The tests of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/team/long_function_name_test.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}
import team/long_function_name.{long_function_name}

const message = "shorten the function name"

pub fn tests() -> TestSuite {
  describe("Team.LongFunctionName", [
    it("reports a public name one character past the limit", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() { 1 }\npub fn get_totals() { 2 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([
        create_expected_problem(at: "pub fn get_totals", message:),
      ])
      |> or_fail_with("Expected get_totals only")
    }),
    it("passes a private name of any length", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "fn get_the_total_of_the_whole_cart() { 1 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no problem for a private function")
    }),
    it("passes a name at the limit", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() { 1 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected get_total, with 9 characters, to pass")
    }),
    it("lets a nolint comment cover a name, with its reason", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "// nolint:Team.LongFunctionName -- callers outside use this name\npub fn get_totals() { 2 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the comment to cover the name")
    }),
  ])
}
```

`have_problems` passes only when the rule reported exactly these problems. The order does not matter. `have_problems([])` expects no problem, and it fails when the rule did not run. So a test never passes because the rule was off, had a wrong setting or saw no file.

Keep the message in a `const`. Then a new wording is one change.

## Read a failed test

This test expects the wrong message:

### A test with the wrong message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/team/long_function_name_failure.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}
import team/long_function_name.{long_function_name}

pub fn tests() -> TestSuite {
  describe("Team.LongFunctionName", [
    it("reports a public name one character past the limit", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub fn get_total() { 1 }\npub fn get_totals() { 2 }\n",
        )

      // Act
      let run = sample |> run_rule(long_function_name(max_length: 9))

      // Assert
      run
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_totals",
          message: "get_totals is too long",
        ),
      ])
      |> or_fail_with("Expected get_totals only")
    }),
  ])
}
```

Dream Test shows the place and the code, then the expected and the reported message. The times are left out here:

### The report of the failed test <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/failed_rule_test.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Team.LongFunctionName
  ✗ reports a public name one character past the limit
    have_problems
      Message: Expected get_totals only
      Diff (- expected, + actual):
          src/shop/cart.gleam:2:1  pub fn get_totals() { 2 }
        -     get_totals is too long
        +     shorten the function name
    Run it alone: gleam test -- --only "Team.LongFunctionName/reports a public name one character past the limit"

Summary: 1 run, 1 failed, 0 passed
```

The other failures say what to change:

- **The text of `at` is not in the sample.** The report lists what the rule reported, so you can copy the right code.
- **The text is in the sample more than once.** The report lists each place. Write a longer text, use other names in the sample, or name the file with `set_path`.
- **The rule did not run.** The report gives the reason: a file that does not parse, with its line and column, a rule that is off, a setting below its least value, an input that the rule does not allow, or a rule that covers no file of the sample.

## Test a rule that compares files

Add each file with `add_file`. A rule with the input `AllFiles` gets all the files of the sample in one call. When two files have the same code, `set_path` says which file holds the problem:

### Two files with the same code <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/sample_two_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/sample.{
  type ExpectedProblem, type Sample, add_file, create_expected_problem,
  create_sample, set_path,
}

/// A source module and its test module, with the same function in both.
pub fn create_cart_and_test_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub fn cart_total() { 1 }",
  )
  |> add_file(path: "test/cart.gleam", source: "pub fn cart_total() { 1 }")
}

/// The problem in the source module only.
pub fn expect_source_problem() -> ExpectedProblem {
  create_expected_problem(
    at: "pub fn cart_total",
    message: "the function name starts with the module name cart: remove it, or name the module after its subject",
  )
  |> set_path("src/shop/cart.gleam")
}
```

A rule that forgets `set_input(AllFiles)` fails its test, because each call then gets one file, as in a real run.

## Test a rule that reads types

A rule with the check `OnTypes` needs the types from the compiler, so the kit writes the sample to a new folder as a package, asks the compiler, and deletes the folder. The code of the sample must compile:

### A sample that compiles <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/sample_types.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/sample.{
  type ExpectedProblem, type Sample, add_file, create_expected_file_problem,
  create_expected_problem, create_sample,
}

/// A total with no written type. The kit asks the compiler for the types,
/// so the code of the sample must compile.
pub fn create_untyped_total_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "import shop/price\n\npub fn get_total() {\n  price.get_price() *. 2.0\n}\n",
  )
  |> add_file(
    path: "src/shop/price.gleam",
    source: "pub fn get_price() -> Float {\n  1.5\n}\n",
  )
}

/// The problem of the total, which the compiler typed as a Float.
pub fn expect_untyped_total_problem() -> ExpectedProblem {
  create_expected_problem(
    at: "pub fn get_total",
    message: "get_total returns a Float: give the cents as an Int",
  )
}

/// A package with two public modules and a hidden one. The rule of the
/// size of the public API reports only on the public modules.
pub fn create_cart_api_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub type Cart {\n  Cart(items: List(Int))\n}\n\npub const empty = Cart([])\n\npub fn add(cart: Cart, item: Int) -> Cart {\n  Cart([item, ..cart.items])\n}\n\npub fn get_size(_cart: Cart) -> Int {\n  0\n}\n",
  )
  |> add_file(
    path: "src/shop/price.gleam",
    source: "pub fn get_price() -> Int {\n  1\n}\n",
  )
  |> add_file(
    path: "src/shop/internal/secret.gleam",
    source: "pub fn get_secret() -> Int {\n  2\n}\n",
  )
}

/// The size of each public module, on the module itself.
pub fn expect_cart_api_problems() -> List(ExpectedProblem) {
  [
    create_expected_file_problem(
      path: "src/shop/cart.gleam",
      message: "shop/cart of shop on erlang, 1 of 2 public modules: 2 functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int. It has the type Cart.",
    ),
    create_expected_file_problem(
      path: "src/shop/price.gleam",
      message: "shop/price of shop on erlang, 1 of 2 public modules: 1 function, 0 types, 0 aliases, 0 constants. Its functions use Int.",
    ),
  ]
}
```

The first sample is for `Shop.NoFloatTotalResult` of [Write a rule that reads types](writing-rules.md#write-a-rule-that-reads-types). The second is for `Shop.PublicApiSize`, the example of the module [`dream_quality/types`](https://hexdocs.pm/dream_quality/dream_quality/types.html).

Run it with `run_rule` and `validate_problems`, as the other tests do. The package of the sample:

- **Has the name of the first folder under `src`**, `shop` here. A file `gleam.toml` in the sample gives the name, the `target` and the other settings instead. Write no dependencies in it.
- **Has the packages that its imports name**, from the `build/packages` folder of your project, and the packages that they need. The kit downloads nothing. So `import gleam/option` works when your project has `gleam_stdlib`.
- **Shows only its public API.** The problem must be in a public module under `src`. When no file that the rule covers is one, the test fails with `NoPublicFile`.

When the sample does not compile, the test fails with `TypesUnavailable`, which shows the error of the compiler and its place, such as `error: Type mismatch at src/shop.gleam:2:3`.

## Test a fix

`get_fixed_source` makes the fixes of a run on a file of the sample, as the command `fix` makes them in one round, and gives the new source. It does not format the source, and it does not build it: the command `fix` does that. When two fixes change the same place, it gives the error `EditsOverlap`, because one round can make only one of them: the command `fix` makes the first, and the other in the next round. `get_fixes` gives each fix with its problem.

### Test the fix of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/sample_fixes.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/modules.{no_needless_qualification}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixed_source, run_rule,
}
import gleam/result.{try}

/// Runs a rule on a sample, makes its fixes, and gives the new source.
pub fn show_fixed_import() -> Result(String, SampleError) {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
  )
  |> run_rule(no_needless_qualification())
  |> try(get_fixed_source(_, path: "src/shop/cart.gleam"))
}
```

The result is an error with `NoSuchFile` when the sample has no file at the path, and with `EditsOverlap` when two edits in the file overlap.

## Test without Dream Test

`validate_problems` gives `Ok(Nil)` or a `Mismatch`, and `format_mismatch` makes the text of the mismatch. With gleeunit, compare with plain `assert`:

### A gleeunit test <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/sample_assert.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{
  create_expected_problem, create_sample, format_mismatch, run_rule,
  validate_problems,
}
import gleam/result.{map_error}

/// A gleeunit test: plain `assert`, with the text of a mismatch when the
/// rule reports something else.
pub fn reports_a_name_that_repeats_the_module_test() {
  let outcome =
    create_sample(
      path: "src/shop/cart.gleam",
      source: "pub fn cart_total() { 1 }",
    )
    |> run_rule(no_module_prefix())
    |> validate_problems([
      create_expected_problem(
        at: "pub fn cart_total",
        message: "the function name starts with the module name cart: remove it, or name the module after its subject",
      ),
    ])
    |> map_error(format_mismatch)
  assert outcome == Ok(Nil)
}
```

`get_problems` gives the problems of a run, each with its rule, severity, line, column, message and line of code. Use it to check what the matcher does not compare, such as the severity or the rule name of a copy.

## How the kit runs a rule

`run_rule` runs the rule and the four rules of the exceptions, as `--only` does. A rule of the exceptions runs alone. So:

- A `nolint` comment that covers the problem removes it.
- A `nolint` comment that covers nothing is a problem of `Exceptions.Unused`, and the test sees it.
- A `nolint` comment for another rule is a problem of `Exceptions.UnknownRule`, because the sample knows only the rule of the test.

The four rules of the exceptions run with their defaults, not with the settings of your standards.

The tests of this tool run each case on the kit and on the command, and compare the problems line by line: includes, excludes, exceptions, copies of a rule, a rule that compares files, and a file that does not parse.

The kit is stricter than the command in two places:

- A file that does not parse stops the whole sample. The command reports the file and still checks the other files.
- A rule that covers no file of the sample is an error. The command runs it and reports nothing.

A pattern of the rule that matches no file of the sample is not an error, if the rule still covers a file. A sample is small, and a rule often leaves out folders that the sample does not have.

## Try to make the rule fail

One test that passes is never enough. Try each attack that applies to your rule:

- An empty file.
- Characters of many bytes before the problem, in a comment or a string.
- Two problems on one line.
- A setting at its limit, and one step past it.
- The same code in a test file, and in a dev file.
- Code that looks like the problem and is correct.
- A `nolint` comment that covers the problem, and one that covers nothing.

## Common pitfalls

- **A sample that does not parse.** The test fails with the line and the column. A Gleam name has only ASCII letters, digits and `_`.
- **A double quote in sample code.** Write it as `\"`, because the sample is a Gleam string.
- **A problem at the very end of a file.** There is no code at that place to write in `at`. Use `get_problems`, and compare the line and the column.
- **Types.** The kit checks the syntax only, as a real run does. A typo in a name of the sample does not fail the test. A rule that reads types is the exception: its sample must compile.
- **The end of a problem.** The kit compares only where a problem starts, because the reporters show only the start.

## Where to go next

- [Writing rules](writing-rules.md): the rules that this guide tests.
- [Configuration and the command line](configuration.md): add your rules to the standards of your package.
- [Exceptions](exceptions.md): the `nolint` comments and the four rules that check them.
