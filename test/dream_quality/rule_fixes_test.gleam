//// The fixes of Imports.NoNeedlessQualification and Modules.Order, as the
//// test kit makes them in one round, and the errors of the kit.

import dream_quality/rules/modules.{
  Constants, Imports, PrivateFunctions, PublicFunctions, Types,
  no_needless_qualification, order_in_file,
}
import dream_quality/sample.{
  EditOutsideText, EditsOverlap, NoSuchFile, NotRun, create_sample,
  format_mismatch, get_fixed_source, get_fixes, run_rule,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/fix_rules.{
  edit_past_end, no_float, one_to_zero_two, twice_insert, twice_one,
}
import gleam/list.{length}
import gleam/result.{map_error, try}
import snippets/doc/sample_fix_titles.{list_fix_titles}
import snippets/doc/sample_fixes.{show_fixed_import}

pub fn tests() -> TestSuite {
  describe("the fixes of the rules", [
    it("adds a function to an import with no names", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length}\n\npub fn get_count(items: List(Int)) -> Int {\n  length(items)\n}\n",
      ))
      |> or_fail_with("Expected length in the import")
    }),
    it("adds each name once, a type with the word type", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/option\n\npub fn wrap(item: Int) -> option.Option(Int) {\n  option.Some(option.Some(item)) |> option.flatten\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/option.{type Option, Some, flatten}\n\npub fn wrap(item: Int) -> Option(Int) {\n  Some(Some(item)) |> flatten\n}\n",
      ))
      |> or_fail_with("Expected each name once, and the type as a type")
    }),
    it("finds a type in each place that can hold one", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/option\n\npub type Pair =\n  #(option.Option(Int), fn(option.Option(Int)) -> Int)\n\nconst none: option.Option(Int) = option.None\n\npub type Box {\n  Box(item: option.Option(Int))\n}\n\npub fn get_box(item: option.Option(Int)) -> Box {\n  let value: option.Option(Int) = item\n  use other: option.Option(Int) <- apply(value)\n  let read = fn(found: option.Option(Int)) -> option.Option(Int) { found }\n  Box(read(other))\n}\n\nfn apply(value: a, next: fn(a) -> b) -> b {\n  next(value)\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/option.{type Option, None}\n\npub type Pair =\n  #(Option(Int), fn(Option(Int)) -> Int)\n\nconst none: Option(Int) = None\n\npub type Box {\n  Box(item: Option(Int))\n}\n\npub fn get_box(item: Option(Int)) -> Box {\n  let value: Option(Int) = item\n  use other: Option(Int) <- apply(value)\n  let read = fn(found: Option(Int)) -> Option(Int) { found }\n  Box(read(other))\n}\n\nfn apply(value: a, next: fn(a) -> b) -> b {\n  next(value)\n}\n",
      ))
      |> or_fail_with(
        "Expected each place to hold the type, and None as a value",
      )
    }),
    it("adds a name before the names that an import has", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list.{map}\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(map(items, double))\n}\n\nfn double(item: Int) -> Int {\n  item * 2\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length, map}\n\npub fn get_count(items: List(Int)) -> Int {\n  length(map(items, double))\n}\n\nfn double(item: Int) -> Int {\n  item * 2\n}\n",
      ))
      |> or_fail_with("Expected length before map")
    }),
    it("removes the alias of an import when no use of it stays", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list as items\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(values)\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length}\n\npub fn get_count(values: List(Int)) -> Int {\n  length(values)\n}\n",
      ))
      |> or_fail_with("Expected the import with no alias")
    }),
    it("removes the alias after the names that an import has", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list.{reverse} as items\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(reverse(values))\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length, reverse}\n\npub fn get_count(values: List(Int)) -> Int {\n  length(reverse(values))\n}\n",
      ))
      |> or_fail_with("Expected the names and no alias")
    }),
    it("keeps the alias when a use of it clashes", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list as items\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(items.filter(values, filter))\n}\n\nfn filter(value: Int) -> Bool {\n  value > 0\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length} as items\n\npub fn get_count(values: List(Int)) -> Int {\n  length(items.filter(values, filter))\n}\n\nfn filter(value: Int) -> Bool {\n  value > 0\n}\n",
      ))
      |> or_fail_with("Expected the alias that a clash still uses")
    }),
    it(
      "writes as _ when the module would take the name of another import",
      fn() {
        // Arrange
        let source =
          "import gleam/list as items\nimport shop/list\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(values)\n}\n"
        let sample = create_sample(path: "src/shop.gleam", source:)

        // Act
        let fixed =
          run_rule(sample, no_needless_qualification())
          |> try(get_fixed_source(_, path: "src/shop.gleam"))

        // Assert
        fixed
        |> should
        |> be_equal(Ok(
          "import gleam/list.{length} as _\nimport shop/list\n\npub fn get_count(values: List(Int)) -> Int {\n  length(values)\n}\n",
        ))
        |> or_fail_with("Expected as _, where two imports would be list")
      },
    ),
    it("writes as _ in both imports that would take one name", fn() {
      // Arrange
      let source =
        "import gleam/list as items\nimport shop/list as shop_list\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(values) + shop_list.size()\n}\n"
      let sample = create_sample(path: "src/shop.gleam", source:)

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{length} as _\nimport shop/list.{size} as _\n\npub fn get_count(values: List(Int)) -> Int {\n  length(values) + size()\n}\n",
      ))
      |> or_fail_with("Expected as _ in both imports")
    }),
    it(
      "gives no fix when the as part of the import is not in its plain form",
      fn() {
        // Arrange
        let source =
          "import gleam/list as  items\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(values)\n}\n"
        let sample = create_sample(path: "src/shop.gleam", source:)

        // Act
        let fixed =
          run_rule(sample, no_needless_qualification())
          |> try(get_fixed_source(_, path: "src/shop.gleam"))

        // Assert
        fixed
        |> should
        |> be_equal(Ok(source))
        |> or_fail_with("Expected no fix where the fix cannot find as items")
      },
    ),
    it("writes each use without the alias in one fix that removes it", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list as items\n\npub fn get_count(values: List(Int)) -> Int {\n  items.length(items.reverse(values))\n}\n",
        )

      // Act
      let edit_count =
        run_rule(sample, no_needless_qualification())
        |> result.map(get_fixes)
        |> result.map(list.map(_, fn(found) { length(found.fix.edits) }))

      // Assert
      edit_count
      |> should
      |> be_equal(Ok([4, 4]))
      |> or_fail_with(
        "Expected two names, the import and the alias in each fix",
      )
    }),
    it("leaves a name that the import has under another name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list.{length as count}\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items) + count(list.reverse(items))\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "import gleam/list.{reverse, length as count}\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items) + count(reverse(items))\n}\n",
      ))
      |> or_fail_with("Expected list.length to stay, and reverse to be fixed")
    }),
    it("gives no fix when the import holds a comment", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "import gleam/list.{\n  // The order of the items.\n  reverse,\n}\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(reverse(items))\n}\n",
        )

      // Act
      let fixes =
        run_rule(sample, no_needless_qualification())
        |> result.map(get_fixes)

      // Assert
      fixes
      |> should
      |> be_equal(Ok([]))
      |> or_fail_with("Expected no fix, because a fix could move the comment")
    }),
    it("moves each part, with its comments and attributes, to its place", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "//// The shop.\n\nimport gleam/int\n\n/// Doubles.\n@deprecated(\"Use triple\")\nfn double(value: Int) -> Int {\n  value * 2\n}\n\n// The limit.\nconst limit = 3\n\npub type Cart {\n  Cart(total: Int)\n}\n\nimport gleam/list\n\npub fn get_total(cart: Cart) -> Int {\n  double(cart.total) + limit\n}\n",
        )

      // Act
      let fixed =
        run_rule(
          sample,
          order_in_file(order: [
            Imports,
            Types,
            Constants,
            PublicFunctions,
            PrivateFunctions,
          ]),
        )
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "//// The shop.\n\nimport gleam/int\nimport gleam/list\n\npub type Cart {\n  Cart(total: Int)\n}\n\n// The limit.\nconst limit = 3\n\npub fn get_total(cart: Cart) -> Int {\n  double(cart.total) + limit\n}\n\n/// Doubles.\n@deprecated(\"Use triple\")\nfn double(value: Int) -> Int {\n  value * 2\n}\n",
      ))
      |> or_fail_with("Expected each part in its place, with what is above it")
    }),
    it("moves a part that starts the file", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "fn double(value: Int) -> Int {\n  value * 2\n}\n\npub fn get_total(value: Int) -> Int {\n  double(value)\n}\n",
        )

      // Act
      let fixed =
        run_rule(
          sample,
          order_in_file(order: [Imports, PublicFunctions, PrivateFunctions]),
        )
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "pub fn get_total(value: Int) -> Int {\n  double(value)\n}\n\nfn double(value: Int) -> Int {\n  value * 2\n}\n",
      ))
      |> or_fail_with("Expected the public function first")
    }),
    it("keeps an internal function with the part after it", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "fn double(value: Int) -> Int {\n  value * 2\n}\n\n@internal\npub fn triple(value: Int) -> Int {\n  value * 3\n}\n\npub fn get_total(value: Int) -> Int {\n  double(value)\n}\n",
        )

      // Act
      let fixed =
        run_rule(
          sample,
          order_in_file(order: [Imports, PublicFunctions, PrivateFunctions]),
        )
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "@internal\npub fn triple(value: Int) -> Int {\n  value * 3\n}\n\npub fn get_total(value: Int) -> Int {\n  double(value)\n}\n\nfn double(value: Int) -> Int {\n  value * 2\n}\n",
      ))
      |> or_fail_with("Expected the internal function to go with get_total")
    }),
    it("gives no order fix when a free comment is between two parts", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "fn double(value: Int) -> Int {\n  value * 2\n}\n\n// --- Public ---\n\npub fn get_total(value: Int) -> Int {\n  double(value)\n}\n",
        )

      // Act
      let fixes =
        run_rule(
          sample,
          order_in_file(order: [Imports, PublicFunctions, PrivateFunctions]),
        )
        |> result.map(get_fixes)

      // Assert
      fixes
      |> should
      |> be_equal(Ok([]))
      |> or_fail_with("Expected no fix, because the section line has no part")
    }),
    it("gives no order fix when two parts share a line", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop.gleam",
          source: "fn double(value: Int) -> Int { value * 2 } pub fn get_total(value: Int) -> Int { double(value) }\n",
        )

      // Act
      let fixes =
        run_rule(
          sample,
          order_in_file(order: [Imports, PublicFunctions, PrivateFunctions]),
        )
        |> result.map(get_fixes)

      // Assert
      fixes
      |> should
      |> be_equal(Ok([]))
      |> or_fail_with("Expected no fix, because the parts share a line")
    }),
    it("names a path that is not in the sample", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let fixed =
        run_rule(sample, no_needless_qualification())
        |> try(get_fixed_source(_, path: "src/cart.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Error(NoSuchFile("src/cart.gleam")))
      |> or_fail_with("Expected the missing path")
    }),
    it("names a file where two fixes change the same place", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let fixed =
        run_rule(sample, twice_one())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Error(EditsOverlap("src/shop.gleam")))
      |> or_fail_with("Expected the overlap")
    }),
    it("names a file where a fix changes a place past its text", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let fixed =
        run_rule(sample, edit_past_end())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      #(fixed, map_error(map_error(fixed, NotRun), format_mismatch))
      |> should
      |> be_equal(#(
        Error(EditOutsideText("src/shop.gleam")),
        Error(
          "The rule did not run: a fix changes a place that is not in the text of src/shop.gleam: make each edit of the fix name a place in the text",
        ),
      ))
      |> or_fail_with("Expected the edit outside the text, not a crash")
    }),
    it("puts an insert before a change that starts at the same place", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let fixed =
        run_rule(sample, one_to_zero_two())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get() { 02 }\n"))
      |> or_fail_with("Expected 0 before the 2")
    }),
    it("names a file where two fixes insert at the same place", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let fixed =
        run_rule(sample, twice_insert())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Error(EditsOverlap("src/shop.gleam")))
      |> or_fail_with("Expected two inserts at one place to overlap")
    }),
    it("says which file has edits that overlap", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let message =
        run_rule(sample, twice_one())
        |> try(get_fixed_source(_, path: "src/shop.gleam"))
        |> map_error(NotRun)
        |> map_error(format_mismatch)

      // Assert
      message
      |> should
      |> be_equal(Error(
        "The rule did not run: two fixes change the same place in src/shop.gleam: make each fix change its own place, or make one fix that does both",
      ))
      |> or_fail_with("Expected the message of the overlap")
    }),
    it("says which path is not in the sample", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let message =
        run_rule(sample, twice_one())
        |> try(get_fixed_source(_, path: "src/cart.gleam"))
        |> map_error(NotRun)
        |> map_error(format_mismatch)

      // Assert
      message
      |> should
      |> be_equal(Error(
        "The rule did not run: the sample has no file at src/cart.gleam: give the path of one of its files",
      ))
      |> or_fail_with("Expected the message of the missing path")
    }),
    it("gives a fix for each problem that has one", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub fn get() { 1 }\n")

      // Act
      let count =
        run_rule(sample, twice_one())
        |> result.map(get_fixes)
        |> result.map(length)

      // Assert
      count
      |> should
      |> be_equal(Ok(2))
      |> or_fail_with("Expected both fixes")
    }),
    it("makes the fix of the example of add_fix", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/cart.gleam",
          source: "pub type Cart {\n  Cart(total: Float)\n}\n",
        )

      // Act
      let fixed =
        run_rule(sample, no_float())
        |> try(get_fixed_source(_, path: "src/shop/cart.gleam"))

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub type Cart {\n  Cart(total: Int)\n}\n"))
      |> or_fail_with("Expected the Float to be an Int")
    }),
    it("gives the title of each fix of the example of get_fixes", fn() {
      // Act
      let titles = list_fix_titles()

      // Assert
      titles
      |> should
      |> be_equal(Ok(["Import length"]))
      |> or_fail_with("Expected the one fix of list.length")
    }),
    it("gives the fixed source of the example of get_fixed_source", fn() {
      // Arrange
      let expected =
        "import gleam/list.{length}\n\npub fn get_count(items: List(Int)) -> Int {\n  length(items)\n}\n"

      // Act
      let fixed = show_fixed_import()

      // Assert
      fixed
      |> should
      |> be_equal(Ok(expected))
      |> or_fail_with("Expected the example to give the fixed source")
    }),
  ])
}
