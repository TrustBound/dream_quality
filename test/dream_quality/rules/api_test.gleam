//// The tests of the module dream_quality/rules/api: one group for each of
//// its rules. Each sample goes to the compiler, as in a real run.

import dream_quality/rules/api.{
  no_function_result, no_hidden_type, no_nil_error, no_text_error, shared_error,
}
import dream_quality/sample.{
  NoPublicFile, NotRun, add_file, create_expected_problem, create_sample,
  format_mismatch, run_rule, set_path,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import gleam/result.{map, map_error}
import matchers/have_problems.{have_problems}

const pool_module = "pub type Pool {\n  Pool(size: Int)\n}\n"

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/api", [
    // The rule Api.NoFunctionResult: a public function returns a value.
    group("Api.NoFunctionResult", [
      it("reports a function whose return type nobody wrote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn make_adder(step: Int) {\n  fn(total: Int) { total + step }\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_function_result())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn make_adder",
            message: "make_adder returns a function: return a value, and take what the function needs as parameters",
          ),
        ])
        |> or_fail_with("Expected the inferred function type to be reported")
      }),
      it("reports a type alias of a function type", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub type Step =\n  fn(Int) -> Int\n\npub fn get_step() -> Step {\n  double\n}\n\nfn double(total: Int) -> Int {\n  total * 2\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_function_result())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_step",
            message: "get_step returns a function: return a value, and take what the function needs as parameters",
          ),
        ])
        |> or_fail_with("Expected the alias to be seen through")
      }),
      it(
        "accepts a generic result, a function argument, a constant and a function inside a Result",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "pub fn keep(value: a) -> a {\n  value\n}\n\npub fn apply(total: Int, step: fn(Int) -> Int) -> Int {\n  step(total)\n}\n\npub const step = double\n\npub fn find_step() -> Result(fn(Int) -> Int, Nil) {\n  Ok(double)\n}\n\nfn double(total: Int) -> Int {\n  total * 2\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_function_result())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no function result at the top level")
        },
      ),
      it("does not see a private function or one with @internal", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "fn hidden() {\n  fn() { 1 }\n}\n\n@internal\npub fn inside() {\n  fn() { 2 }\n}\n\npub fn get_total() -> Int {\n  hidden()() + inside()()\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_function_result())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the public API to count")
      }),
      it("reports the definition for the target of the package", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "@target(erlang)\npub fn twin() -> Int {\n  1\n}\n\n@target(javascript)\npub fn twin() -> fn() -> Int {\n  fn() { 2 }\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ntarget = \"javascript\"\n",
          )

        // Act
        let problems = run_rule(sample, no_function_result())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn twin() -> fn",
            message: "twin returns a function: return a value, and take what the function needs as parameters",
          )
          |> set_path("src/shop.gleam"),
        ])
        |> or_fail_with("Expected the JavaScript definition to be reported")
      }),
      it("reports nothing for a function of the other target", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "@target(javascript)\npub fn twin() -> fn() -> Int {\n  fn() { 2 }\n}\n\npub fn get_total() -> Int {\n  1\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_function_result())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the Erlang types to have no JavaScript twin")
      }),
    ]),
    // The rule Api.NoTextError: a public Result has no String error.
    group("Api.NoTextError", [
      it("reports a String error that nobody wrote", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn charge(cents: Int) {\n  case cents > 0 {\n    True -> Ok(cents)\n    False -> Error(\"no money\")\n  }\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_text_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn charge",
            message: "charge returns a Result with a String error: give the error a type with one constructor for each case",
          ),
        ])
        |> or_fail_with("Expected the inferred String error to be reported")
      }),
      it("reports a String error behind a type alias", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub type Outcome =\n  Result(Int, String)\n\npub fn charge() -> Outcome {\n  Ok(1)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_text_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn charge",
            message: "charge returns a Result with a String error: give the error a type with one constructor for each case",
          ),
        ])
        |> or_fail_with("Expected the alias to be seen through")
      }),
      it(
        "accepts a String value, a generic error, a nested Result and a type of its own named String",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import shop/text\n\npub type ChargeError {\n  Declined\n}\n\npub fn get_label() -> Result(String, ChargeError) {\n  Ok(\"label\")\n}\n\npub fn keep(result: Result(Int, error)) -> Result(Int, error) {\n  result\n}\n\npub fn charge_twice() -> Result(Result(Int, String), ChargeError) {\n  Ok(Ok(1))\n}\n\npub fn read() -> Result(Int, text.String) {\n  Error(text.Text)\n}\n",
            )
            |> add_file(
              path: "src/shop/text.gleam",
              source: "pub type String {\n  Text\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_text_error())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected only the String of the prelude as the error",
          )
        },
      ),
    ]),
    // The rule Api.NoNilError: a public Result has no Nil error.
    group("Api.NoNilError", [
      it("reports a Nil error from the standard library", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/list\n\npub fn get_first(totals: List(Int)) -> Result(Int, Nil) {\n  list.first(totals)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_nil_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_first",
            message: "get_first returns a Result with a Nil error: give an Option when nothing is found, or an error type",
          ),
        ])
        |> or_fail_with("Expected the Nil error to be reported")
      }),
      it("reports Result(Nil, Nil) one time", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn ping() -> Result(Nil, Nil) {\n  Ok(Nil)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_nil_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn ping",
            message: "ping returns a Result with a Nil error: give an Option when nothing is found, or an error type",
          ),
        ])
        |> or_fail_with("Expected one problem for the error place only")
      }),
    ]),
    // The rule Api.NoHiddenType: a public signature names no hidden type.
    group("Api.NoHiddenType", [
      it(
        "reports hidden types in parameters, results, options and function parameters",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import gleam/option.{type Option}\nimport shop/internal/pool.{type Pool}\nimport shop/internal/size.{type Size}\n\npub fn start(pool: Option(Pool), on_size: fn(Size) -> Nil) -> Pool {\n  let _ = on_size\n  let _ = pool\n  pool.Pool(size: 1)\n}\n",
            )
            |> add_file(
              path: "src/shop/internal/pool.gleam",
              source: pool_module,
            )
            |> add_file(
              path: "src/shop/internal/size.gleam",
              source: "pub type Size {\n  Small\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_hidden_type())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn start",
              message: "start shows the hidden type shop/internal/pool.Pool, shop/internal/size.Size: declare the type in a public module, or keep the item out of the public API",
            ),
          ])
          |> or_fail_with("Expected each hidden type one time")
        },
      ),
      it("reports a constructor field, a type alias and a constant", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import shop/internal/pool.{type Pool}\n\npub type Wrapper {\n  Wrapper(pool: Pool)\n}\n\npub type Shared =\n  Pool\n\npub const first_pool = pool.Pool(size: 1)\n",
          )
          |> add_file(path: "src/shop/internal/pool.gleam", source: pool_module)

        // Act
        let problems = run_rule(sample, no_hidden_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Wrapper",
            message: "the field pool of the constructor Wrapper shows the hidden type shop/internal/pool.Pool: declare the type in a public module, or keep the item out of the public API",
          ),
          create_expected_problem(
            at: "pub type Shared",
            message: "the type alias Shared shows the hidden type shop/internal/pool.Pool: declare the type in a public module, or keep the item out of the public API",
          ),
          create_expected_problem(
            at: "pub const first_pool",
            message: "first_pool shows the hidden type shop/internal/pool.Pool: declare the type in a public module, or keep the item out of the public API",
          ),
        ])
        |> or_fail_with("Expected the field, the alias and the constant")
      }),
      it("reports a type with @internal in a public module", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "@internal\npub type Secret {\n  Secret\n}\n\npub fn get_secret() -> Secret {\n  Secret\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_secret",
            message: "get_secret shows the hidden type shop.Secret: declare the type in a public module, or keep the item out of the public API",
          ),
        ])
        |> or_fail_with("Expected the @internal type to be hidden")
      }),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import shop/internal/pool.{type Pool}\nimport shop/private/secret.{type Secret}\n\npub fn get_secret(pool: Pool) -> Secret {\n  let _ = pool\n  secret.Secret\n}\n",
          )
          |> add_file(path: "src/shop/internal/pool.gleam", source: pool_module)
          |> add_file(
            path: "src/shop/private/secret.gleam",
            source: "pub type Secret {\n  Secret\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/private\", \"shop/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_secret",
            message: "get_secret shows the hidden type shop/private/secret.Secret: declare the type in a public module, or keep the item out of the public API",
          )
          |> set_path("src/shop.gleam"),
        ])
        |> or_fail_with("Expected only the folder that gleam.toml hides")
      }),
      it(
        "accepts an opaque type with a hidden field, a public module named internals and a type variable",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "import shop/internal/pool.{type Pool}\nimport shop/internals.{type Visible}\n\npub opaque type Box {\n  Box(pool: Pool)\n}\n\npub fn get_visible(item: a) -> #(a, Visible) {\n  #(item, internals.Visible)\n}\n\npub fn create_box() -> Box {\n  Box(pool.Pool(size: 1))\n}\n",
            )
            |> add_file(
              path: "src/shop/internal/pool.gleam",
              source: pool_module,
            )
            |> add_file(
              path: "src/shop/internals.gleam",
              source: "pub type Visible {\n  Visible\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_hidden_type())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no hidden type that a user sees")
        },
      ),
    ]),
    // The rule Api.SharedError: each error type reaches the shared type.
    group("Api.SharedError", [
      it("reports an error type with no way to the shared type", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub type ShopError {\n  Missing\n}\n\npub fn load_cart() -> Result(Int, ShopError) {\n  Error(Missing)\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: []),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn load_cart",
            message: "load_cart returns the error type shop.ShopError, and no public function of the package gives dream_errors.Error: add a public function that maps the error to it",
          ),
        ])
        |> or_fail_with("Expected the unshared error type")
      }),
      it("accepts a public function that maps the error", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import dream_errors.{type Error, Failed}\n\npub type ShopError {\n  Missing\n}\n\npub fn load_cart() -> Result(Int, ShopError) {\n  Error(Missing)\n}\n\npub fn shop_error_to_error(error: ShopError) -> Error(ShopError) {\n  Failed(\"the cart is missing\", error)\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: []),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the mapping to count")
      }),
      it("accepts a Result whose error is already the shared type", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import dream_errors.{type Error, Failed}\n\npub type ShopError {\n  Missing\n}\n\npub fn load_cart() -> Result(Int, Error(ShopError)) {\n  Error(Failed(\"the cart is missing\", Missing))\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: []),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the shared type in the Result to count")
      }),
      it("reports when the mapping is only in a hidden module", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub type ShopError {\n  Missing\n}\n\npub fn load_cart() -> Result(Int, ShopError) {\n  Error(Missing)\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/map.gleam",
            source: "import dream_errors.{type Error, Failed}\nimport shop.{type ShopError}\n\npub fn map_error(error: ShopError) -> Error(ShopError) {\n  Failed(\"the cart is missing\", error)\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: []),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn load_cart",
            message: "load_cart returns the error type shop.ShopError, and no public function of the package gives dream_errors.Error: add a public function that maps the error to it",
          ),
        ])
        |> or_fail_with("Expected a hidden mapping not to reach an app")
      }),
      it("finds nothing in a package that is not on the list", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub type ShopError {\n  Missing\n}\n\npub fn load_cart() -> Result(Int, ShopError) {\n  Error(Missing)\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: [
              "store",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an app to keep its own errors")
      }),
      it("accepts errors of other packages and generic errors", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/dynamic/decode.{type DecodeError}\n\npub fn keep(result: Result(Int, error)) -> Result(Int, error) {\n  result\n}\n\npub fn decode() -> Result(Int, List(DecodeError)) {\n  Ok(1)\n}\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            shared_error(module: "dream_errors", name: "Error", packages: [
              "shop",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only error types of the package")
      }),
    ]),
    // The test kit with a rule that reads types.
    group("the test kit with a rule that reads types", [
      it("fails a sample that does not compile with the error of Gleam", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn get_total() -> Int {\n  \"text\"\n}\n",
          )

        // Act
        let result =
          run_rule(sample, no_text_error())
          |> map(fn(_run) { "ran" })
          |> map_error(fn(error) { format_mismatch(NotRun(error)) })

        // Assert
        result
        |> should
        |> be_equal(Error(
          "The rule did not run: gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error: Type mismatch at src/shop.gleam:2:3",
        ))
        |> or_fail_with("Expected the type error, never no problems")
      }),
      it("fails a sample with no public module that the rule covers", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "test/shop_test.gleam",
            source: "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/cart.gleam",
            source: "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n",
          )

        // Act
        let result = run_rule(sample, no_text_error()) |> map(fn(_run) { Nil })

        // Assert
        result
        |> should
        |> be_equal(Error(NoPublicFile("Api.NoTextError")))
        |> or_fail_with("Expected the kit to say that the rule saw nothing")
      }),
      it("names the message of a sample with no public module", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "test/shop_test.gleam",
            source: "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n",
          )

        // Act
        let result =
          run_rule(sample, no_text_error())
          |> map(fn(_run) { "ran" })
          |> map_error(fn(error) { format_mismatch(NotRun(error)) })

        // Assert
        result
        |> should
        |> be_equal(Error(
          "The rule did not run: Api.NoTextError reads the types of the public API, and no file of the sample that it covers is a public module under src: put the code in a public module",
        ))
        |> or_fail_with("Expected the message of NoPublicFile")
      }),
      it("compiles a sample whose two packages need the same package", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import gleam/json\nimport gleam/option.{type Option}\n\npub fn encode(count: Option(Int)) -> json.Json {\n  json.nullable(count, json.int)\n}\n\npub fn find() -> Result(Int, Nil) {\n  Error(Nil)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_nil_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn find",
            message: "find returns a Result with a Nil error: give an Option when nothing is found, or an error type",
          ),
        ])
        |> or_fail_with("Expected the problem of find")
      }),
    ]),
    // The places of a hidden type that the other groups do not reach.
    group("more places of a hidden type", [
      it("names a field with no label by its place", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "import shop/internal/money\n\npub type Order {\n  Order(Int, money.Money)\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/money.gleam",
            source: "pub type Money {\n  Money(cents: Int)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Order",
            message: "the field 2 of the constructor Order shows the hidden type shop/internal/money.Money: declare the type in a public module, or keep the item out of the public API",
          ),
        ])
        |> or_fail_with("Expected the field 2 of Order")
      }),
      it(
        "reports a type with @internal in a module that has a type alias",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop.gleam",
              source: "pub type Count =\n  Int\n\n@internal\npub type Secret {\n  Secret(code: Int)\n}\n\npub fn reveal() -> Secret {\n  Secret(1)\n}\n",
            )

          // Act
          let problems = run_rule(sample, no_hidden_type())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn reveal",
              message: "reveal shows the hidden type shop.Secret: declare the type in a public module, or keep the item out of the public API",
            ),
          ])
          |> or_fail_with("Expected the type with @internal")
        },
      ),
      it("reports a function with another attribute than @target", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "@deprecated(\"use read\")\npub fn parse(text: String) -> Result(Int, String) {\n  Ok(1)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_text_error())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn parse",
            message: "parse returns a Result with a String error: give the error a type with one constructor for each case",
          ),
        ])
        |> or_fail_with("Expected the deprecated function")
      }),
    ]),
  ])
}
