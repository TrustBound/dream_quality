//// The tests of the rule Tests.NoHiddenCode: a test uses only the public
//// API.

import dream_quality/rules/tests.{no_hidden_code}
import dream_quality/sample.{
  type Sample, add_file, create_expected_problem, create_sample, run_rule,
  set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

const cart_source =
  "pub type Cart {
  Cart(items: List(Int))
}

@internal
pub type Secret {
  Hidden(code: Int)
  Shown
}

@internal
pub const limit = 10

@internal
pub fn to_hidden(cart: Cart) -> Int {
  0
}

pub fn get_total(cart: Cart) -> Int {
  0
}
"

const test_path = "test/shop/cart_test.gleam"

pub fn tests() -> TestSuite {
  describe("Tests.NoHiddenCode", [
    it("reports a call of a function with @internal by its module", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn hides_test() {\n  cart.to_hidden(cart.Cart(items: []))\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.to_hidden",
          message: "this test uses shop/cart.to_hidden, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the call of the hidden function")
    }),
    it("reports a function with @internal that a test imports by name", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart.{Cart, to_hidden}\n\npub fn hides_test() {\n  to_hidden(Cart(items: []))\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "import shop/cart",
          message: "this test uses shop/cart.to_hidden, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the import of the hidden function")
    }),
    it("reports a constant with @internal by its module", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn limit_test() {\n  cart.limit\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.limit",
          message: "this test uses shop/cart.limit, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the hidden constant")
    }),
    it("reports a constructor of a type with @internal in an expression", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn secret_test() {\n  cart.Hidden(code: 1)\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.Hidden",
          message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the hidden constructor")
    }),
    it("reports a constructor of a type with @internal in a pattern", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn secret_test(secret) {\n  case secret {\n    cart.Shown -> 0\n    _ -> 1\n  }\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.Shown",
          message: "this test uses shop/cart.Shown, a constructor of Secret, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the hidden constructor in the pattern")
    }),
    it(
      "reports a constructor with @internal deep in each kind of pattern",
      fn() {
        // Arrange
        let sample =
          create_shop_sample(
            "import shop/cart\n\npub type Wrap {\n  Wrap(inner: cart.Secret)\n}\n\npub fn deep_test(items, wrap, bits) {\n  let [cart.Hidden(a), ..tail] = items\n  let cart.Hidden(b) as whole = wrap\n  let <<_:8, rest:bits>> = bits\n  let Wrap(inner: cart.Hidden(c)) = wrap\n  let Wrap(inner:) = wrap\n  use cart.Hidden(d) <- apply(whole)\n  #(a, b, c, d, tail, rest, inner)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_code())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "cart.Hidden(a)",
            message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
          create_expected_problem(
            at: "cart.Hidden(b)",
            message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
          create_expected_problem(
            at: "cart.Hidden(c)",
            message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
          create_expected_problem(
            at: "cart.Hidden(d)",
            message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
        ])
        |> or_fail_with("Expected each hidden constructor in the patterns")
      },
    ),
    it("accepts a test that imports modules with no hidden item", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import gleam/list\nimport shop/cart.{get_total}\n\n@external(javascript, \"./cart.mjs\", \"to_hidden\")\nfn to_hidden(x: Int) -> Int\n\npub fn total_test() {\n  list.map([], get_total)\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report for public names and JavaScript")
    }),
    it(
      "gives no report for an Erlang module when internal_modules is no list",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = \"shop/internal\"\n",
          )
          |> add_file(
            path: "src/shop/internal.gleam",
            source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
          )
          |> add_file(path: test_path, source: external_test("shop@internal"))

        // Act
        let problems = run_rule(sample, no_hidden_code())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a doubt for internal_modules that is no list")
      },
    ),
    it("gives no report for an Erlang module when a pattern is no text", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/internal\", 1]\n",
        )
        |> add_file(
          path: "src/shop/internal.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )
        |> add_file(path: test_path, source: external_test("shop@internal"))

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a doubt for a pattern that is no text")
    }),
    it("reports a constructor with @internal inside a let pattern", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn secret_test(pair) {\n  let #(_, cart.Hidden(code:)) = pair\n  code\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.Hidden",
          message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the constructor inside the tuple pattern")
    }),
    it("reports a record update of a constructor with @internal", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart\n\npub fn secret_test(secret) {\n  cart.Hidden(..secret, code: 2)\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.Hidden(..",
          message: "this test uses shop/cart.Hidden, a constructor of Secret, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the record update")
    }),
    it(
      "reports a type with @internal and a constructor that a test imports by name",
      fn() {
        // Arrange
        let sample =
          create_shop_sample(
            "import shop/cart.{type Secret, Shown as Open}\n\npub fn secret_test() -> Secret {\n  Open\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_code())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import shop/cart",
            message: "this test uses shop/cart.Shown, a constructor of Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
          create_expected_problem(
            at: "import shop/cart",
            message: "this test uses shop/cart.Secret, which has @internal: test it through the public API",
          )
            |> set_path(test_path),
        ])
        |> or_fail_with("Expected the imported constructor and type")
      },
    ),
    it("accepts the public API of the same module", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart.{type Cart, Cart, get_total}\n\npub fn total_test() {\n  get_total(cart.Cart(items: []))\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report for the public API")
    }),
    it(
      "accepts a field of a value that has the name of the alias of the module",
      fn() {
        // Arrange
        let sample =
          create_shop_sample(
            "import shop/cart\n\npub type Box {\n  Box(to_hidden: Int)\n}\n\npub fn box_test() {\n  let cart = Box(to_hidden: 1)\n  cart.to_hidden\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_code())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a field of the local value to pass")
      },
    ),
    it(
      "reports a constructor by an alias that a name of the test also has",
      fn() {
        // Arrange
        let sample =
          create_shop_sample(
            "import shop/cart\n\npub fn secret_test() {\n  let cart = 1\n  #(cart, cart.Shown)\n}\n",
          )

        // Act
        let problems = run_rule(sample, no_hidden_code())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "cart.Shown",
            message: "this test uses shop/cart.Shown, a constructor of Secret, which has @internal: test it through the public API",
          )
          |> set_path(test_path),
        ])
        |> or_fail_with(
          "Expected a capital name after the dot to be the constructor",
        )
      },
    ),
    it("reports a hidden item of a module that the test renames", fn() {
      // Arrange
      let sample =
        create_shop_sample(
          "import shop/cart as basket\n\npub fn hides_test(cart) {\n  basket.to_hidden(cart)\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "basket.to_hidden",
          message: "this test uses shop/cart.to_hidden, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the alias to name the module")
    }),
    it("accepts a module of src that uses an item with @internal", fn() {
      // Arrange
      let sample =
        create_shop_sample("pub fn nothing_test() {\n  Nil\n}\n")
        |> add_file(
          path: "src/shop/order.gleam",
          source: "import shop/cart\n\npub fn get_order(c) -> Int {\n  cart.to_hidden(c)\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the code of src to use its hidden items")
    }),
    it("reports a test that calls a hidden module of src in Erlang", fn() {
      // Arrange
      let sample =
        create_shop_sample(external_test("shop@internal@codec"))
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn decode(x",
          message: "this test calls the Erlang module shop@internal@codec, the hidden module shop/internal/codec: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the compiled hidden module")
    }),
    it("accepts an Erlang name of no module of src", fn() {
      // Arrange
      let sample = create_shop_sample(external_test("shop@internal@codec"))

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a name of no module to pass")
    }),
    it("accepts an Erlang name of a public module of src", fn() {
      // Arrange
      let sample = create_shop_sample(external_test("shop@cart"))

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a public module to pass")
    }),
    it("reports a test that calls an Erlang file in a hidden folder", fn() {
      // Arrange
      let sample =
        create_shop_sample(external_test("shop_codec_ffi"))
        |> add_file(
          path: "src/shop/internal/shop_codec_ffi.erl",
          source: "-module(shop_codec_ffi).\n-export([decode/1]).\ndecode(X) -> X.\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn decode(x",
          message: "this test calls the Erlang module shop_codec_ffi, the file src/shop/internal/shop_codec_ffi.erl, in a hidden place: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected the Erlang file of the hidden folder")
    }),
    it("accepts a test that calls an Erlang file of a public folder", fn() {
      // Arrange
      let sample =
        create_shop_sample(external_test("shop_codec_ffi"))
        |> add_file(
          path: "src/shop_codec_ffi.erl",
          source: "-module(shop_codec_ffi).\n-export([decode/1]).\ndecode(X) -> X.\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected an Erlang file outside the hidden folders to pass",
      )
    }),
    it("reads the modules that internal_modules hides", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/private/*\"]\n",
        )
        |> add_file(
          path: test_path,
          source: external_test("shop@private@codec")
            <> external_two("shop@internal@codec"),
        )
        |> add_file(
          path: "src/shop/private/codec.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn decode(x",
          message: "this test calls the Erlang module shop@private@codec, the hidden module shop/private/codec: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with(
        "Expected the line to hide shop/private and not shop/internal",
      )
    }),
    it("reads a deep module under a pattern that ends in a star", fn() {
      // Arrange
      let sample =
        create_shop_sample(external_test("shop@internal@codec@array"))
        |> add_file(
          path: "src/shop/internal/codec/array.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn decode(x",
          message: "this test calls the Erlang module shop@internal@codec@array, the hidden module shop/internal/codec/array: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected a star of Gleam to match a folder too")
    }),
    it("gives no report for an Erlang module when a pattern is not read", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/[ip]*\"]\n",
        )
        |> add_file(
          path: test_path,
          source: external_test("shop@internal@codec"),
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a pattern with [ to leave the module in doubt")
    }),
    it("gives no report for an Erlang module with no gleam.toml", fn() {
      // Arrange
      let sample =
        create_sample(
          path: test_path,
          source: external_test("shop@internal@codec"),
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "pub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no package name to leave the module in doubt")
    }),
    it("reports a hidden item with no gleam.toml", fn() {
      // Arrange
      let sample =
        create_sample(
          path: test_path,
          source: "import shop/cart\n\npub fn limit_test() {\n  cart.limit\n}\n",
        )
        |> add_file(path: "src/shop/cart.gleam", source: cart_source)

      // Act
      let problems = run_rule(sample, no_hidden_code())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "cart.limit",
          message: "this test uses shop/cart.limit, which has @internal: test it through the public API",
        )
        |> set_path(test_path),
      ])
      |> or_fail_with("Expected @internal to need no gleam.toml")
    }),
  ])
}

/// A package `shop` with the module `shop/cart` and one test file.
fn create_shop_sample(test_source: String) -> Sample {
  create_sample(path: "gleam.toml", source: "name = \"shop\"\n")
  |> add_file(path: "src/shop/cart.gleam", source: cart_source)
  |> add_file(path: test_path, source: test_source)
}

/// A test file that calls `decode` of an Erlang module.
fn external_test(module: String) -> String {
  "@external(erlang, \""
  <> module
  <> "\", \"decode\")\nfn decode(x: Int) -> Int\n\npub fn decode_test() {\n  decode(1)\n}\n"
}

/// A second Erlang function, `decode_two`, of another module.
fn external_two(module: String) -> String {
  "\n@external(erlang, \""
  <> module
  <> "\", \"decode\")\nfn decode_two(x: Int) -> Int\n"
}
