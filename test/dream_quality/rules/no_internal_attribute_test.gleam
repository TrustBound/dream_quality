//// The tests of the rule Api.NoInternalAttribute: `@internal` is only for
//// an item that must stay in the module of an opaque type.

import dream_quality.{
  type Rule, SettingValueUnknown, create_texts_setting, set_texts,
  validate_rules,
}
import dream_quality/rules/code.{few_parameters}
import dream_quality/rules/modules.{
  AnyPackage, NoInternal, OpaqueTypeAccess, OwnPackageOnly,
  get_internal_allowance, get_internal_callers, no_internal_attribute,
  set_internal_allowance, set_internal_callers,
}
import dream_quality/sample.{
  type Sample, add_file, create_expected_problem, create_sample, format_mismatch,
  run_rule, set_path, validate_problems,
}
import dream_test/matchers.{be_equal, be_error, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/result.{map_error}
import matchers/have_problems.{have_problems}
import snippets/doc/choice_setting.{check_misspelled_callers, team_callers}
import snippets/doc/rules/internal_callers.{get_callers}
import snippets/doc/rules/no_internal.{get_allowance}

const cart_path = "src/shop/cart.gleam"

const decode_source = "@internal\npub fn decode(x: Int) -> Int {\n  x\n}\n"

/// A module that uses `shop/cart.to_text` and `shop/cart.Note`, so that
/// they have a use outside their module.
const order_source =
  "import shop/cart\n\npub fn show(c) {\n  #(cart.to_text(c), cart.Note(text: \"\"))\n}\n"

pub fn tests() -> TestSuite {
  describe("Api.NoInternalAttribute", [
    it("refuses callers that a team set by name with a misspelled text", fn() {
      // Arrange
      let rule = set_callers_by_name(["oen"])

      // Act
      let checked = validate_rules([rule])

      // Assert
      checked
      |> should
      |> be_error
      |> be_equal([
        SettingValueUnknown(
          rule: "Api.NoInternalAttribute",
          setting: "callers",
          value: ["oen"],
          allowed: ["any", "own"],
        ),
      ])
      |> or_fail_with("Expected the misspelled callers to be refused")
    }),
    it("refuses an allowance of two texts and callers of none at once", fn() {
      // Arrange
      let allow =
        create_texts_setting(name: "allow", description: "", default: [])
      let rule =
        set_callers_by_name([])
        |> set_texts(setting: allow, value: ["none", "opaque"])

      // Act
      let checked = validate_rules([rule])

      // Assert
      checked
      |> should
      |> be_error
      |> be_equal([
        SettingValueUnknown(
          rule: "Api.NoInternalAttribute",
          setting: "callers",
          value: [],
          allowed: ["any", "own"],
        ),
        SettingValueUnknown(
          rule: "Api.NoInternalAttribute",
          setting: "allow",
          value: ["none", "opaque"],
          allowed: ["opaque", "none"],
        ),
      ])
      |> or_fail_with("Expected both settings to be refused")
    }),
    it("stops the test kit with the words of the refused callers", fn() {
      // Arrange
      let sample = create_package([#(cart_path, decode_source)])

      // Act
      let outcome =
        run_rule(sample, set_callers_by_name(["Own"]))
        |> validate_problems([])
        |> map_error(format_mismatch)

      // Assert
      outcome
      |> should
      |> be_equal(Error(
        "The rule did not run: Api.NoInternalAttribute: callers is [\"Own\"], it must be one of any, own",
      ))
      |> or_fail_with("Expected the message of the refused callers")
    }),
    it("gives the problem of misspelled callers from the getter", fn() {
      // Act
      let callers = get_internal_callers(set_callers_by_name(["al"]))

      // Assert
      callers
      |> should
      |> be_equal(
        Error(
          SettingValueUnknown(
            rule: "Api.NoInternalAttribute",
            setting: "callers",
            value: ["al"],
            allowed: ["any", "own"],
          ),
        ),
      )
      |> or_fail_with("Expected the problem, not a default")
    }),
    it(
      "gives the problem of a rule without the allowance from the getter",
      fn() {
        // Act
        let allowance =
          get_internal_allowance(few_parameters(max_unlabelled: 2))

        // Assert
        allowance
        |> should
        |> be_equal(
          Error(
            SettingValueUnknown(
              rule: "Functions.FewParameters",
              setting: "allow",
              value: [],
              allowed: ["opaque", "none"],
            ),
          ),
        )
        |> or_fail_with("Expected the problem, not a default")
      },
    ),
    it("gives OpaqueTypeAccess after NoInternal was set back", fn() {
      // Arrange
      let rule =
        no_internal_attribute(allow: NoInternal)
        |> set_internal_allowance(OpaqueTypeAccess)

      // Act
      let allowance = get_internal_allowance(rule)

      // Assert
      allowance
      |> should
      |> be_equal(Ok(OpaqueTypeAccess))
      |> or_fail_with("Expected the last allowance")
    }),
    it("accepts each choice of a setting of choices", fn() {
      // Act
      let checked = validate_rules([team_callers(callers: "own")])

      // Assert
      checked
      |> should
      |> be_ok
      |> or_fail_with("Expected own to be a choice")
    }),
    it("refuses a text that is not a choice of a setting of choices", fn() {
      // Act
      let checked = check_misspelled_callers()

      // Assert
      checked
      |> should
      |> be_error
      |> be_equal([
        SettingValueUnknown(
          rule: "Team.Callers",
          setting: "callers",
          value: ["oen"],
          allowed: ["any", "own"],
        ),
      ])
      |> or_fail_with("Expected oen to be refused")
    }),
    it("reports @internal in a module that Gleam hides", fn() {
      // Arrange
      let sample =
        create_package([
          #(
            "src/shop/internal/codec.gleam",
            "@internal\npub fn decode(x: Int) -> Int {\n  x\n}\n",
          ),
        ])

      // Act
      let problems =
        run_rule(sample, no_internal_attribute(allow: OpaqueTypeAccess))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn decode",
          message: "shop/internal/codec is hidden, so @internal does nothing: remove it",
        )
        |> set_path("src/shop/internal/codec.gleam"),
      ])
      |> or_fail_with("Expected the needless @internal")
    }),
    it("accepts a movable item when another package can call it", fn() {
      // Arrange
      let sample = create_cart_package(movable_cart())

      // Act
      let problems =
        run_rule(sample, no_internal_attribute(allow: OpaqueTypeAccess))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected AnyPackage to leave the item alone")
    }),
    it("reports a function that can move to a hidden module", fn() {
      // Arrange
      let sample = create_cart_package(movable_cart())

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn to_text",
          message: "to_text has @internal, but it builds and reads no opaque type of shop/cart, and no other code of shop/cart uses it: move it to a module under shop/internal/",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the movable function")
    }),
    it("accepts a function that builds an opaque type of its module", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "@internal\npub fn to_text(c: Cart) -> String {\n  let Cart(items:) = c\n  \"\"\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the opaque constructor to need the module")
    }),
    it(
      "accepts a function whose private helper reads a field of an opaque type",
      fn() {
        // Arrange
        let sample =
          create_cart_package(
            opaque_cart()
            <> "@internal\npub fn to_text(c: Cart) -> String {\n  count(c)\n  \"\"\n}\n\nfn count(c: Cart) -> Int {\n  list.length(c.items)\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_own_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected the helper to keep the function in its module",
        )
      },
    ),
    it(
      "accepts a function that other code of its module calls, which a move would turn into an import cycle",
      fn() {
        // Arrange
        let sample =
          create_cart_package(
            movable_cart()
            <> "pub fn describe(c: Cart) -> String {\n  to_text(c)\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_own_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a use in the module to stop the move")
      },
    ),
    it(
      "accepts a function whose private helper other code of the module also calls",
      fn() {
        // Arrange
        let sample =
          create_cart_package(
            opaque_cart()
            <> "@internal\npub fn to_text(c: Cart) -> String {\n  label()\n}\n\nfn label() -> String {\n  \"cart\"\n}\n\npub fn title() -> String {\n  label()\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_own_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the shared helper to stop the move")
      },
    ),
    it("reports a type with @internal that can move", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "@internal\npub type Note {\n  Note(text: String)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type Note",
          message: "Note has @internal, but it builds and reads no opaque type of shop/cart, and no other code of shop/cart uses it: move it to a module under shop/internal/",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the movable type")
    }),
    it("accepts a type with @internal that a public function names", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "@internal\npub type Note {\n  Note(text: String)\n}\n\npub fn get_note() -> Note {\n  Note(text: \"\")\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the public function to keep the type")
    }),
    it("reports a function with @internal that only tests use", fn() {
      // Arrange
      let sample =
        create_package([
          #(
            cart_path,
            opaque_cart()
              <> "@internal\npub fn get_size(c: Cart) -> Int {\n  list.length(c.items)\n}\n",
          ),
          #(
            "test/shop/cart_test.gleam",
            "import shop/cart\n\npub fn size_test(c) {\n  cart.get_size(c)\n}\n",
          ),
        ])

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_size",
          message: "get_size has @internal, and no other module of the package uses it: make it private, and test it through the public API",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the function that only a test uses")
    }),
    it(
      "accepts a function with @internal that an Erlang file of src names",
      fn() {
        // Arrange
        let sample =
          create_package([
            #(
              cart_path,
              opaque_cart()
                <> "@internal\npub fn get_size(c: Cart) -> Int {\n  list.length(c.items)\n}\n",
            ),
            #(
              "src/shop_ffi.erl",
              "-module(shop_ffi).\n-export([size/1]).\nsize(C) -> 'shop@cart':get_size(C).\n",
            ),
          ])

        // Act
        let problems = run_rule(sample, create_own_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the Erlang file to be a use")
      },
    ),
    it(
      "accepts a function that only tests use when another package can call it",
      fn() {
        // Arrange
        let sample =
          create_package([
            #(
              cart_path,
              opaque_cart()
                <> "@internal\npub fn get_size(c: Cart) -> Int {\n  list.length(c.items)\n}\n",
            ),
          ])

        // Act
        let problems =
          run_rule(sample, no_internal_attribute(allow: OpaqueTypeAccess))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected AnyPackage to leave the item alone")
      },
    ),
    it("reports each @internal outside a hidden module with NoInternal", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "@internal\npub fn to_text(c: Cart) -> String {\n  let Cart(items:) = c\n  \"\"\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_internal_attribute(allow: NoInternal))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn to_text",
          message: "to_text has @internal, and the standards allow no @internal: make it private, or move it to a module under shop/internal/",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected NoInternal to report the opaque function too")
    }),
    it("reads the modules that internal_modules hides", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/private/*\"]\n",
        )
        |> add_file(
          path: "src/shop/private/codec.gleam",
          source: "@internal\npub fn decode(x: Int) -> Int {\n  x\n}\n",
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: "@internal\npub fn decode(x: Int) -> Int {\n  x\n}\n",
        )

      // Act
      let problems = run_rule(sample, no_internal_attribute(allow: NoInternal))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn decode",
          message: "decode has @internal, and the standards allow no @internal: make it private, or move it to a module that internal_modules hides",
        )
          |> set_path("src/shop/internal/codec.gleam"),
        create_expected_problem(
          at: "pub fn decode",
          message: "shop/private/codec is hidden, so @internal does nothing: remove it",
        )
          |> set_path("src/shop/private/codec.gleam"),
      ])
      |> or_fail_with("Expected the line to hide shop/private only")
    }),
    it("reports only an item that tests use when a pattern is not read", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"shop/[ip]*\"]\n",
        )
        |> add_file(path: cart_path, source: movable_cart())

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn to_text",
          message: "to_text has @internal, and no other module of the package uses it: make it private, and test it through the public API",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected a module in doubt to get no move")
    }),
    it(
      "reports a constant and a type alias with @internal with NoInternal",
      fn() {
        // Arrange
        let sample =
          create_cart_package(
            opaque_cart()
            <> "@internal\npub const rate = 2\n\n@internal\npub type Price =\n  Int\n",
          )

        // Act
        let problems =
          run_rule(sample, no_internal_attribute(allow: NoInternal))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub const rate",
            message: "rate has @internal, and the standards allow no @internal: make it private, or move it to a module under shop/internal/",
          )
            |> set_path(cart_path),
          create_expected_problem(
            at: "pub type Price",
            message: "Price has @internal, and the standards allow no @internal: make it private, or move it to a module under shop/internal/",
          )
            |> set_path(cart_path),
        ])
        |> or_fail_with("Expected the constant and the type alias")
      },
    ),
    it("accepts a function whose private constant builds an opaque type", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "const empty = Cart(items: [])\n\n@internal\npub fn to_text(c: Cart) -> Cart {{\n  empty\n}}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the constant to need the module")
    }),
    it("accepts a function that updates an opaque record", fn() {
      // Arrange
      let sample =
        create_cart_package(
          opaque_cart()
          <> "@internal\npub fn to_text(c: Cart) -> Cart {{\n  Cart(..c, items: [])\n}}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the record update to need the module")
    }),
    it("reports a movable function beside an opaque type with no labels", fn() {
      // Arrange
      let sample =
        create_cart_package(
          "pub opaque type Box {\n  Box(Int)\n}\n\n@internal\npub fn to_text(pair: #(Int, Int)) -> String {\n  let #(first, _) = pair\n  \"cart\"\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_own_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn to_text",
          message: "to_text has @internal, but it builds and reads no opaque type of shop/cart, and no other code of shop/cart uses it: move it to a module under shop/internal/",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the tuple pattern to touch no opaque type")
    }),
    it("reads patterns with stars in the middle and a deep star", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/*mid*end\", \"$PACKAGE/deep/**\"]\n",
        )
        |> add_file(path: "src/shop/a_mid_b_end.gleam", source: decode_source)
        |> add_file(path: "src/shop/deep/x/y.gleam", source: decode_source)
        |> add_file(path: "src/shop/end_mid.gleam", source: decode_source)

      // Act
      let problems = run_rule(sample, no_internal_attribute(allow: NoInternal))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn decode",
          message: "shop/a_mid_b_end is hidden, so @internal does nothing: remove it",
        )
          |> set_path("src/shop/a_mid_b_end.gleam"),
        create_expected_problem(
          at: "pub fn decode",
          message: "shop/deep/x/y is hidden, so @internal does nothing: remove it",
        )
          |> set_path("src/shop/deep/x/y.gleam"),
        create_expected_problem(
          at: "pub fn decode",
          message: "decode has @internal, and the standards allow no @internal: make it private, or move it to a module that internal_modules hides",
        )
          |> set_path("src/shop/end_mid.gleam"),
      ])
      |> or_fail_with("Expected the parts of each pattern in order")
    }),
    it("reads a pattern with a deep star in the middle", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/**/secret\"]\n",
        )
        |> add_file(path: "src/shop/a/b/secret.gleam", source: decode_source)
        |> add_file(path: "src/shop/a/open.gleam", source: decode_source)

      // Act
      let problems = run_rule(sample, no_internal_attribute(allow: NoInternal))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn decode",
          message: "shop/a/b/secret is hidden, so @internal does nothing: remove it",
        )
          |> set_path("src/shop/a/b/secret.gleam"),
        create_expected_problem(
          at: "pub fn decode",
          message: "decode has @internal, and the standards allow no @internal: make it private, or move it to a module that internal_modules hides",
        )
          |> set_path("src/shop/a/open.gleam"),
      ])
      |> or_fail_with("Expected the deep star to reach the secret module only")
    }),
    it("gives no report when a pattern of internal_modules is no text", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/internal/*\", 1]\n",
        )
        |> add_file(
          path: "src/shop/internal/codec.gleam",
          source: decode_source,
        )

      // Act
      let problems = run_rule(sample, no_internal_attribute(allow: NoInternal))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a doubt for a pattern that is no text")
    }),
    it("gives AnyPackage after a second setting of the callers", fn() {
      // Arrange
      let rule =
        no_internal_attribute(allow: OpaqueTypeAccess)
        |> set_internal_callers(OwnPackageOnly)
        |> set_internal_callers(AnyPackage)

      // Act
      let callers = get_internal_callers(rule)

      // Assert
      callers
      |> should
      |> be_equal(Ok(AnyPackage))
      |> or_fail_with("Expected the last setting")
    }),
    it("gives AnyPackage for a rule that kept the default", fn() {
      // Act
      let callers =
        get_internal_callers(no_internal_attribute(allow: OpaqueTypeAccess))

      // Assert
      callers
      |> should
      |> be_equal(Ok(AnyPackage))
      |> or_fail_with("Expected the default callers")
    }),
    it("gives the callers that the rule was set to", fn() {
      // Act
      let callers = get_callers()

      // Assert
      callers
      |> should
      |> be_equal(Ok(OwnPackageOnly))
      |> or_fail_with("Expected OwnPackageOnly")
    }),
    it("gives the allowance that the rule was set to", fn() {
      // Act
      let allowance = get_allowance()

      // Assert
      allowance
      |> should
      |> be_equal(Ok(NoInternal))
      |> or_fail_with("Expected NoInternal")
    }),
  ])
}

fn create_own_rule() -> Rule {
  no_internal_attribute(allow: OpaqueTypeAccess)
  |> set_internal_callers(OwnPackageOnly)
}

/// A package `shop` with the files.
fn create_package(files: List(#(String, String))) -> Sample {
  list_fold(
    files,
    create_sample(path: "gleam.toml", source: "name = \"shop\"\n"),
  )
}

fn list_fold(files: List(#(String, String)), sample: Sample) -> Sample {
  case files {
    [] -> sample
    [#(path, source), ..rest] ->
      list_fold(rest, add_file(sample, path:, source:))
  }
}

/// A package with the module `shop/cart` and a module that uses its
/// items, so that only the move can be reported.
fn create_cart_package(cart_source: String) -> Sample {
  create_package([
    #(cart_path, cart_source),
    #("src/shop/order.gleam", order_source),
  ])
}

fn opaque_cart() -> String {
  "import gleam/list\n\npub opaque type Cart {\n  Cart(items: List(Int))\n}\n\n"
}

/// An item that touches no opaque type and that no other code of its
/// module uses.
fn movable_cart() -> String {
  opaque_cart()
  <> "@internal\npub fn to_text(c: Cart) -> String {\n  \"cart\"\n}\n\n"
}

/// The rule with its callers set by the name of the setting, as a team
/// that does not use `set_internal_callers` can set them.
fn set_callers_by_name(value: List(String)) -> Rule {
  let callers =
    create_texts_setting(name: "callers", description: "", default: [])
  no_internal_attribute(allow: OpaqueTypeAccess)
  |> set_texts(setting: callers, value:)
}
