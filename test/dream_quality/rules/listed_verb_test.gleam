//// The tests of the rule Naming.ListedVerb: a function starts with a verb
//// of the table, or is named as the value that it gives.

import dream_quality.{type Rule}
import dream_quality/rules/names.{listed_verb}
import dream_quality/sample.{
  type Sample, add_file, create_expected_problem, create_sample, run_rule,
  set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

const cart_path = "src/shop/cart.gleam"

pub fn tests() -> TestSuite {
  describe("Naming.ListedVerb", [
    it("reports a name with no verb that gives a Result", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn user_decoder(json: String) -> Result(Int, Nil) {\n  Ok(1)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn user_decoder",
          message: "user_decoder has no verb of your table, and it gives a Result, not one value: start the name with the verb of its job",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the Result to need a verb")
    }),
    it("reports a name with no verb that gives a List", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn open_items(cart: Int) -> List(Int) {\n  [cart]\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn open_items",
          message: "open_items has no verb of your table, and it gives a List, not one value: start the name with the verb of its job",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the List to need a verb")
    }),
    it("reports an Option, imported by name or through its module", fn() {
      // Arrange
      let sample =
        create_cart(
          "import gleam/option.{type Option, None}\n\npub fn first_item(cart: Int) -> Option(Int) {\n  None\n}\n\npub fn last_item(cart: Int) -> option.Option(Int) {\n  None\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn first_item",
          message: "first_item has no verb of your table, and it gives a Option, not one value: start the name with the verb of its job",
        )
          |> set_path(cart_path),
        create_expected_problem(
          at: "pub fn last_item",
          message: "last_item has no verb of your table, and it gives a Option, not one value: start the name with the verb of its job",
        )
          |> set_path(cart_path),
      ])
      |> or_fail_with("Expected each Option to need a verb")
    }),
    it("reports a name that does not end with the last word of its type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type IntSetting {\n  IntSetting(value: Int)\n}\n\npub fn strict_depth(value: Int) -> IntSetting {\n  IntSetting(value:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn strict_depth",
          message: "strict_depth has no verb of your table, and does not end with the last word of its type IntSetting: start the name with the verb of its job, or end it with that word",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the name to miss the word setting")
    }),
    it("accepts a name that ends with the last word of its type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type IntSetting {\n  IntSetting(value: Int)\n}\n\npub fn max_depth_setting(value: Int) -> IntSetting {\n  IntSetting(value:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected max_depth_setting to be a named value")
    }),
    it("reports a name that ends with the type word in the plural", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type IntSetting {\n  IntSetting(value: Int)\n}\n\npub fn depth_settings(value: Int) -> IntSetting {\n  IntSetting(value:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn depth_settings",
          message: "depth_settings has no verb of your table, and does not end with the last word of its type IntSetting: start the name with the verb of its job, or end it with that word",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the whole word to count")
    }),
    it("accepts a type whose values hold their own names", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String)\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  Rule(name: \"NoNestedCase\")\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the type on named_types to pass")
    }),
    it("reports a self-named type that named_types leaves out", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String)\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  Rule(name: \"NoNestedCase\")\n}\n",
        )

      // Act
      let problems =
        run_rule(sample, listed_verb(verbs: ["create_*"], named_types: []))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn no_nested_case",
          message: "no_nested_case has no verb of your table, and does not end with the last word of its type Rule: start the name with the verb of its job, or end it with that word",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected Rule to need named_types")
    }),
    it(
      "reports a named value when another function gives the type with a verb",
      fn() {
        // Arrange
        let sample =
          create_package([
            #(
              "src/shop/response.gleam",
              "pub type Response {\n  Response(body: String)\n}\n\npub fn load_page(body: String) -> Result(Int, Nil) {\n  Ok(1)\n}\n\npub fn get_page(body: String) {\n  body\n}\n\npub fn create_html_response(body: String) -> Response {\n  Response(body:)\n}\n",
            ),
            #(
              cart_path,
              "import shop/response.{type Response, Response}\n\npub fn json_response(body: String) -> Response {\n  Response(body:)\n}\n",
            ),
          ])

        // Act
        let problems = run_rule(sample, create_rule())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn json_response",
            message: "json_response is named as its value, but create_html_response in shop/response gives the same type with a verb: give each function of the type the same form",
          )
          |> set_path(cart_path),
        ])
        |> or_fail_with("Expected the two forms of Response")
      },
    ),
    it(
      "accepts the general maker beside the functions named as their value",
      fn() {
        // Arrange
        let sample =
          create_cart(
            "pub type Rule {\n  Rule(name: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:)\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected create_rule to be the general maker")
      },
    ),
    it(
      "reports a maker of one value beside the functions named as their value",
      fn() {
        // Arrange
        let sample =
          create_cart(
            "pub type Rule {\n  Rule(name: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:)\n}\n\npub fn create_no_todo(level: Int) -> Rule {\n  create_rule(\"NoTodo\")\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_rule())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn no_nested_case",
            message: "no_nested_case is named as its value, but create_no_todo in shop/cart gives the same type with a verb: give each function of the type the same form",
          )
          |> set_path(cart_path),
        ])
        |> or_fail_with("Expected create_no_todo to break the group")
      },
    ),
    it("accepts a setter that takes the value and gives it back changed", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String, why: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:, why: \"\")\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n\npub fn set_why(rule: Rule, why: String) -> Rule {\n  Rule(..rule, why:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected set_why to change a rule, not make one")
    }),
    it(
      "accepts a reader with a verb that takes the value as its first argument",
      fn() {
        // Arrange
        let sample =
          create_cart(
            "pub type Rule {\n  Rule(name: String, why: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:, why: \"\")\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n\npub fn get_checked_rule(rule: Rule, path: String) -> Rule {\n  Rule(..rule, why: path)\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_rule())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected get_checked_rule to change a rule, not make one",
        )
      },
    ),
    it("reports a maker whose first argument is a list of the type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String, why: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:, why: \"\")\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n\npub fn get_first_rule(rules: List(Rule), name: String) -> Rule {\n  create_rule(name)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn no_nested_case",
          message: "no_nested_case is named as its value, but get_first_rule in shop/cart gives the same type with a verb: give each function of the type the same form",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected a list of rules to be no value to change")
    }),
    it("reports a maker whose first argument has no written type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String, why: String)\n}\n\npub fn create_rule(name: String) -> Rule {\n  Rule(name:, why: \"\")\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  create_rule(\"NoNestedCase\")\n}\n\npub fn get_named_rule(name, why: String) -> Rule {\n  Rule(name:, why:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn no_nested_case",
          message: "no_nested_case is named as its value, but get_named_rule in shop/cart gives the same type with a verb: give each function of the type the same form",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with(
        "Expected a parameter with no type to be no value to change",
      )
    }),
    it("takes a maker only from a verb that ends with a star", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Rule {\n  Rule(name: String)\n}\n\npub fn name_to_rule(name: String) -> Rule {\n  Rule(name:)\n}\n\npub fn no_nested_case(depth: Int) -> Rule {\n  Rule(name: \"NoNestedCase\")\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn no_nested_case",
          message: "no_nested_case is named as its value, but name_to_rule in shop/cart gives the same type with a verb: give each function of the type the same form",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected *_to_* to make no general maker")
    }),
    it("counts a private function of the package for the same form", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Response {\n  Response(body: String)\n}\n\npub fn json_response(body: String) -> Response {\n  create_text_response(body)\n}\n\nfn create_text_response(body: String) -> Response {\n  Response(body:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn json_response",
          message: "json_response is named as its value, but create_text_response in shop/cart gives the same type with a verb: give each function of the type the same form",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the private create_text_response to count")
    }),
    it("accepts two forms for two parameters of one type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Decoder(a) {\n  Decoder(value: a)\n}\n\npub fn count_decoder(value: Int) -> Decoder(Int) {\n  Decoder(value:)\n}\n\npub fn create_name_decoder(value: String) -> Decoder(String) {\n  Decoder(value:)\n}\n\npub fn get_items(value: Int) -> List(Int) {\n  [value]\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected Decoder(Int) and Decoder(String) to differ")
    }),
    it("reports the same form for the same parameter of one type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Decoder(a) {\n  Decoder(value: a)\n}\n\npub fn count_decoder(value: Int) -> Decoder(Int) {\n  Decoder(value:)\n}\n\npub fn create_age_decoder(value: Int) -> Decoder(Int) {\n  Decoder(value:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn count_decoder",
          message: "count_decoder is named as its value, but create_age_decoder in shop/cart gives the same type with a verb: give each function of the type the same form",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected Decoder(Int) twice")
    }),
    it("leaves the form alone when a parameter of the type is a doubt", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Decoder(a) {\n  Decoder(value: a)\n}\n\npub fn items_decoder(value: List(Int)) -> Decoder(List(Int)) {\n  Decoder(value:)\n}\n\npub fn create_items_decoder(value: List(Int)) -> Decoder(List(Int)) {\n  Decoder(value:)\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report for a type with no key")
    }),
    it("reports a tuple and a function as types with no name", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn cart_pair(cart: Int) -> #(Int, Int) {\n  #(cart, cart)\n}\n\npub fn cart_handler(cart: Int) -> fn(Int) -> Int {\n  get_cart\n}\n\nfn get_cart(cart: Int) -> Int {\n  cart\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn cart_pair",
          message: "cart_pair has no verb of your table, and it gives a tuple, a type with no name: start the name with the verb of its job",
        )
          |> set_path(cart_path),
        create_expected_problem(
          at: "pub fn cart_handler",
          message: "cart_handler has no verb of your table, and it gives a function, a type with no name: start the name with the verb of its job",
        )
          |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the tuple and the function")
    }),
    it("accepts each name that a verb pattern matches", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn status_to_code(status: Int) -> Result(Int, Nil) {\n  Ok(status)\n}\n\npub fn load_items(cart: Int) -> List(Int) {\n  [cart]\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the listed verbs to pass")
    }),
    it("leaves to a reader each name that it cannot prove", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Order {\n  Order(id: Int)\n}\n\npub type Lookup =\n  Result(Int, Nil)\n\npub fn main() -> Result(Int, Nil) {\n  Ok(1)\n}\n\npub fn router(cart: Int) -> List(Int) {\n  [cart]\n}\n\npub fn not_found() -> List(Int) {\n  []\n}\n\npub fn open_orders(cart: Int) {\n  [cart]\n}\n\npub fn user_lookup(id: Int) -> Lookup {\n  Ok(id)\n}\n\npub fn any_value(value: a) -> a {\n  value\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each doubt to be left to a reader")
    }),
    it("leaves a type of another package to a reader", fn() {
      // Arrange
      let sample =
        create_cart(
          "import gleam/dynamic/decode.{type Decoder}\nimport gleam/dict\nimport gleam/io as _io\n\npub fn user_record(value: Int) -> Decoder(Int) {\n  decode.success(value)\n}\n\npub fn item_table(value: Int) -> dict.Dict(Int, Int) {\n  dict.new()\n}\n\npub fn item_shape(value: Int) -> missing.Shape {\n  value\n}\n\npub fn item_box(value: Int) -> Box {\n  value\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the types of other packages to be doubts")
    }),
    it("reads a type of the package through its module or its alias", fn() {
      // Arrange
      let sample =
        create_package([
          #(
            "src/shop/money.gleam",
            "pub type Price {\n  Price(cents: Int)\n}\n\npub type Cents =\n  Int\n",
          ),
          #(
            cart_path,
            "import gleam/io as _io\nimport shop/money\nimport shop/money as cash\n\npub fn base_cost(cents: Int) -> money.Price {\n  money.Price(cents:)\n}\n\npub fn sale_cost(cents: Int) -> cash.Price {\n  cash.Price(cents:)\n}\n\npub fn tax_amount(cents: Int) -> money.Cents {\n  cents\n}\n\npub fn fee_amount(cents: Int) -> money.Fee {\n  cents\n}\n",
          ),
        ])

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn base_cost",
          message: "base_cost has no verb of your table, and does not end with the last word of its type Price: start the name with the verb of its job, or end it with that word",
        )
          |> set_path(cart_path),
        create_expected_problem(
          at: "pub fn sale_cost",
          message: "sale_cost has no verb of your table, and does not end with the last word of its type Price: start the name with the verb of its job, or end it with that word",
        )
          |> set_path(cart_path),
      ])
      |> or_fail_with("Expected Price through both names, and no alias report")
    }),
    it("leaves a type imported under another name to a reader", fn() {
      // Arrange
      let sample =
        create_package([
          #(
            "src/shop/money.gleam",
            "pub type Price {\n  Price(cents: Int)\n}\n",
          ),
          #(
            cart_path,
            "import shop/money.{type Price as Cost, Price}\n\npub fn base_amount(cents: Int) -> Cost {\n  Price(cents:)\n}\n",
          ),
        ])

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the renamed type to be a doubt")
    }),
    it("reads a local type named Result as that type", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub type Result {\n  Passed\n  Failed\n}\n\npub fn last_result(cart: Int) -> Result {\n  Passed\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the local Result to be a named type")
    }),
    it("reads a type of Gleam by its last word", fn() {
      // Arrange
      let sample =
        create_cart(
          "import gleam/io as _io\n\npub fn title_string(cart: Int) -> String {\n  \"\"\n}\n\npub fn title_text(cart: Int) -> String {\n  \"\"\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn title_text",
          message: "title_text has no verb of your table, and does not end with the last word of its type String: start the name with the verb of its job, or end it with that word",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected String to need the word string")
    }),
    it("reads no test module", fn() {
      // Arrange
      let sample =
        create_package([
          #(
            "test/shop/cart_test.gleam",
            "pub fn cart_items(cart: Int) -> List(Int) {\n  [cart]\n}\n",
          ),
        ])

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no test function to count")
    }),
    it(
      "reports a private named value when another function gives its type with a verb",
      fn() {
        // Arrange
        let sample =
          create_cart(
            "pub type Response {\n  Response(body: String)\n}\n\npub fn create_page_response(body: String) -> Response {\n  json_response(body)\n}\n\nfn json_response(body: String) -> Response {\n  Response(body:)\n}\n",
          )

        // Act
        let problems = run_rule(sample, create_rule())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn json_response",
            message: "json_response is named as its value, but create_page_response in shop/cart gives the same type with a verb: give each function of the type the same form",
          )
          |> set_path(cart_path),
        ])
        |> or_fail_with(
          "Expected the private json_response to need the same form",
        )
      },
    ),
    it("leaves a private function with no parameter to a reader", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn get_items(cart: Int) -> List(Int) {\n  [cart, ..default_items()]\n}\n\nfn default_items() -> List(Int) {\n  []\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the factory with no parameter to be a doubt")
    }),
    it("reports a private function with no verb", fn() {
      // Arrange
      let sample =
        create_cart(
          "pub fn get_items(cart: Int) -> List(Int) {\n  open_items(cart)\n}\n\nfn open_items(cart: Int) -> List(Int) {\n  [cart]\n}\n",
        )

      // Act
      let problems = run_rule(sample, create_rule())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn open_items",
          message: "open_items has no verb of your table, and it gives a List, not one value: start the name with the verb of its job",
        )
        |> set_path(cart_path),
      ])
      |> or_fail_with("Expected the private function to need a verb")
    }),
  ])
}

fn create_rule() -> Rule {
  listed_verb(
    verbs: ["create_*", "get_*", "load_*", "set_*", "*_to_*"],
    named_types: [
      "Rule",
    ],
  )
}

/// A package `shop` with the files.
fn create_package(files: List(#(String, String))) -> Sample {
  add_files(
    files,
    create_sample(path: "gleam.toml", source: "name = \"shop\"\n"),
  )
}

fn add_files(files: List(#(String, String)), sample: Sample) -> Sample {
  case files {
    [] -> sample
    [#(path, source), ..rest] ->
      add_files(rest, add_file(sample, path:, source:))
  }
}

fn create_cart(source: String) -> Sample {
  create_package([#(cart_path, source)])
}
