//// The tests of the module dream_quality/rules/errors: one group for each
//// of its rules. Each sample goes to the compiler, as in a real run.

import dream_quality/rules/errors.{no_dropped_error, no_inspected_error}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/errors", [
    group("Lint.NoDroppedError", [
      it("reports unwrap of a direct call to a public function", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/result.{unwrap}\n\npub fn get_price(text: String) -> Int {\n  unwrap(read_price(text), 0)\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_dropped_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "unwrap(read_price(text), 0)",
            message: "read_price returns a Result with the error PriceError, and unwrap drops it: handle the reason or pass it up",
          ),
        ])
        |> or_fail_with("Expected the unwrap to be reported")
      }),
      it("reports the step after the call in a pipe", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/result.{unwrap}\n\npub fn get_price(text: String) -> Int {\n  read_price(text) |> unwrap(0)\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_dropped_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "read_price(text) |> unwrap(0)",
            message: "read_price returns a Result with the error PriceError, and unwrap drops it: handle the reason or pass it up",
          ),
        ])
        |> or_fail_with("Expected the piped unwrap to be reported")
      }),
      it(
        "reports each function that drops the error, through an alias of its module",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/option as maybe\nimport gleam/result as outcome\n\npub fn get_all(text: String) -> List(Bool) {\n  let a = outcome.lazy_unwrap(read_price(text), fn() { 0 })\n  let b = outcome.or(read_price(text), Ok(a))\n  let c = outcome.lazy_or(read_price(text), fn() { b })\n  let d = outcome.replace_error(read_price(text), Nil)\n  let e = maybe.from_result(read_price(text))\n  [outcome.is_ok(read_price(text)), outcome.is_error(read_price(text)), c == Ok(1), d == Ok(1), e == maybe.None]\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "outcome.lazy_unwrap(",
              message: "read_price returns a Result with the error PriceError, and lazy_unwrap drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "outcome.or(",
              message: "read_price returns a Result with the error PriceError, and or drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "outcome.lazy_or(",
              message: "read_price returns a Result with the error PriceError, and lazy_or drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "outcome.replace_error(",
              message: "read_price returns a Result with the error PriceError, and replace_error drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "maybe.from_result(",
              message: "read_price returns a Result with the error PriceError, and from_result drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "outcome.is_ok(",
              message: "read_price returns a Result with the error PriceError, and is_ok drops it: handle the reason or pass it up",
            ),
            create_expected_problem(
              at: "outcome.is_error(",
              message: "read_price returns a Result with the error PriceError, and is_error drops it: handle the reason or pass it up",
            ),
          ])
          |> or_fail_with("Expected each of the seven calls to be reported")
        },
      ),
      it("reports an unwrap that an import gives another name", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/result.{unwrap as or_default}\n\npub fn get_price(text: String) -> Int {\n  or_default(read_price(text), 0)\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_dropped_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "or_default(read_price(text), 0)",
            message: "read_price returns a Result with the error PriceError, and unwrap drops it: handle the reason or pass it up",
          ),
        ])
        |> or_fail_with("Expected the renamed unwrap to be reported")
      }),
      it(
        "reports a public function of another module through the alias of its module",
        fn() {
          // Arrange
          let sample =
            create_sample(path: "src/shop/price.gleam", source: price_source)
            |> add_file(
              path: "src/shop.gleam",
              source: "import gleam/result.{unwrap}\nimport shop/price as cost\n\npub fn get_price(text: String) -> Int {\n  cost.read_price(text) |> unwrap(0)\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "cost.read_price(text) |> unwrap(0)",
              message: "read_price returns a Result with the error PriceError, and unwrap drops it: handle the reason or pass it up",
            )
            |> set_path("src/shop.gleam"),
          ])
          |> or_fail_with("Expected the call through the alias to be reported")
        },
      ),
      it(
        "names an error of a tuple type, and says nothing about a call of a call or a return of any type",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/result.{unwrap}\n\npub fn get_all(text: String) -> List(Int) {\n  [\n    unwrap(read_pair(text), 0),\n    unwrap(make_reader()(text), 0),\n    unwrap(pass_on(read_price(text)), 0),\n  ]\n}\n\npub fn read_pair(text: String) -> Result(Int, #(String, Int)) {\n  case text {\n    \"\" -> Error(#(text, 0))\n    _ -> Ok(1)\n  }\n}\n\npub fn make_reader() -> fn(String) -> Result(Int, PriceError) {\n  read_price\n}\n\npub fn pass_on(value: a) -> a {\n  value\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "unwrap(read_pair(text), 0)",
              message: "read_pair returns a Result with the error of a tuple or function type, and unwrap drops it: handle the reason or pass it up",
            ),
          ])
          |> or_fail_with("Expected only the unwrap of the tuple error")
        },
      ),
      it("says nothing about a local function with the name unwrap", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn get_price(text: String) -> Int {\n  unwrap(read_price(text), 0)\n}\n\nfn unwrap(result: Result(Int, PriceError), default: Int) -> Int {\n  case result {\n    Ok(value) -> value\n    Error(EmptyPrice) -> default\n  }\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_dropped_error())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for a local unwrap")
      }),
      it(
        "says nothing about a Result in a variable, or a call two pipe steps back",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/result.{unwrap}\n\npub fn get_price(text: String) -> Int {\n  let read = read_price(text)\n  unwrap(read, 0) + { text |> read_price |> unwrap(0) }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report where the type is not certain")
        },
      ),
      it(
        "says nothing about a private function, or an error of Nil or of a type variable",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/int\nimport gleam/result.{unwrap}\n\npub fn get_price(text: String) -> Int {\n  unwrap(read_hidden(text), 0) + unwrap(int.parse(text), 0) + unwrap(read_nil(text), 0) + unwrap(read_any(text, EmptyPrice), 0)\n}\n\nfn read_hidden(text: String) -> Result(Int, PriceError) {\n  read_price(text)\n}\n\npub fn read_nil(text: String) -> Result(Int, Nil) {\n  case text {\n    \"\" -> Error(Nil)\n    _ -> Ok(1)\n  }\n}\n\npub fn read_any(text: String, error: e) -> Result(Int, e) {\n  case text {\n    \"\" -> Error(error)\n    _ -> Ok(1)\n  }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report without a known error type")
        },
      ),
      it(
        "says nothing about a function that keeps the error, or a constructor",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/result.{map, map_error, unwrap, unwrap_error}\n\npub fn get_price(text: String) -> Int {\n  let _ = unwrap_error(read_price(text), EmptyPrice)\n  let _ = map_error(read_price(text), fn(e) { e })\n  unwrap(map(read_price(text), fn(p) { p + 1 }), 0) + unwrap(Ok(1), 0)\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected no report for a function that keeps the error",
          )
        },
      ),
      it(
        "follows the import when a dependency and the package have a function with one name",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/parse.gleam",
              source: "import shop/price.{type PriceError}\n\npub fn parse(text: String) -> Result(Int, PriceError) {\n  price.read_price(text)\n}\n\npub fn read_local(text: String) -> Int {\n  case parse(text) {\n    Ok(value) -> value\n    Error(_reason) -> 0\n  }\n}\n",
            )
            |> add_file(path: "src/shop/price.gleam", source: price_source)
            |> add_file(
              path: "src/shop.gleam",
              source: "import gleam/int.{parse}\nimport gleam/result.{unwrap}\n\npub fn get_count(text: String) -> Int {\n  unwrap(parse(text), 0)\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_dropped_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected int.parse, which the import names, to get no report",
          )
        },
      ),
    ]),
    group("Lint.NoInspectedError", [
      it("reports inspect of the error in a concatenation", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/string.{inspect}\n\npub fn describe(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> \"No price: \" <> inspect(reason)\n  }\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_inspected_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "inspect(reason)",
            message: "read_price returns a Result with the error PriceError, and inspect turns it into text: handle each case of PriceError, or pass it up",
          ),
        ])
        |> or_fail_with("Expected the inspect to be reported")
      }),
      it(
        "reports inspect as a step of a pipe, and through the name of its module",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/string\n\npub fn describe(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> reason |> string.inspect\n  }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_inspected_error())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "reason |> string.inspect",
              message: "read_price returns a Result with the error PriceError, and inspect turns it into text: handle each case of PriceError, or pass it up",
            ),
          ])
          |> or_fail_with("Expected the piped inspect to be reported")
        },
      ),
      it(
        "reports inspect that an import gives another name, for the second subject",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/string.{inspect as show}\n\npub fn describe(flag: Bool, text: String) -> String {\n  case flag, read_price(text) {\n    _, Ok(_) -> \"set\"\n    _, Error(reason) -> show(reason)\n  }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_inspected_error())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "show(reason)",
              message: "read_price returns a Result with the error PriceError, and inspect turns it into text: handle each case of PriceError, or pass it up",
            ),
          ])
          |> or_fail_with("Expected the renamed inspect to be reported")
        },
      ),
      it(
        "says nothing when a use binds the name again, or the clause names a constructor",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/string.{inspect}\n\npub fn describe(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> {\n      use reason <- apply_text(text)\n      inspect(reason)\n    }\n  }\n}\n\npub fn describe_known(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(EmptyPrice) -> \"empty\"\n  }\n}\n\nfn apply_text(text: String, next: fn(String) -> String) -> String {\n  next(text)\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_inspected_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no problem for a name that the use binds")
        },
      ),
      it("says nothing when the clause binds the name again", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/string.{inspect}\n\npub fn describe(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> {\n      let reason = \"empty\"\n      inspect(reason)\n    }\n  }\n}\n\npub fn describe_inner(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) ->\n      case read_price(text <> \"1\") {\n        Ok(_) -> \"set\"\n        Error(reason) -> inspect(reason)\n      }\n  }\n}\n\n"
              <> price_source,
          )

        // Act
        let problems = run_rule(sample, no_inspected_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "inspect(reason)\n      }\n  }",
            message: "read_price returns a Result with the error PriceError, and inspect turns it into text: handle each case of PriceError, or pass it up",
          ),
        ])
        |> or_fail_with(
          "Expected only the inspect of the inner clause, whose own name is certain",
        )
      }),
      it(
        "says nothing about a tuple, an anonymous function, alternatives or a variable",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/string.{inspect}\n\npub fn describe(text: String) -> String {\n  case read_price(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> inspect(#(reason, 1))\n  }\n}\n\npub fn describe_later(text: String) -> fn() -> String {\n  case read_price(text) {\n    Ok(_) -> fn() { \"set\" }\n    Error(reason) -> fn() { inspect(reason) }\n  }\n}\n\npub fn describe_two(a: String, b: String) -> String {\n  case read_price(a), read_price(b) {\n    Error(reason), _ | _, Error(reason) -> inspect(reason)\n    _, _ -> \"set\"\n  }\n}\n\npub fn describe_read(text: String) -> String {\n  let read = read_price(text)\n  case read {\n    Ok(_) -> \"set\"\n    Error(reason) -> inspect(reason)\n  }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_inspected_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report where the value is not certain")
        },
      ),
      it(
        "says nothing about a private function, or an error of a type variable",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/string.{inspect}\n\npub fn describe(text: String) -> String {\n  case read_hidden(text) {\n    Ok(_) -> \"set\"\n    Error(reason) -> inspect(reason)\n  }\n}\n\npub fn show_any(text: String, error: e) -> String {\n  case read_any(text, error) {\n    Ok(_) -> \"set\"\n    Error(reason) -> inspect(reason)\n  }\n}\n\nfn read_hidden(text: String) -> Result(Int, PriceError) {\n  read_price(text)\n}\n\npub fn read_any(text: String, error: e) -> Result(Int, e) {\n  case text {\n    \"\" -> Error(error)\n    _ -> Ok(1)\n  }\n}\n\n"
                <> price_source,
            )

          // Act
          let problems = run_rule(sample, no_inspected_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report without a known error type")
        },
      ),
    ]),
  ])
}

const price_source =
  "pub type PriceError {\n  EmptyPrice\n}\n\npub fn read_price(text: String) -> Result(Int, PriceError) {\n  case text {\n    \"\" -> Error(EmptyPrice)\n    _ -> Ok(1)\n  }\n}\n"
