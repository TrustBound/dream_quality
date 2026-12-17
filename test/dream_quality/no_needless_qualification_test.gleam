//// The rule Imports.NoNeedlessQualification: a name is qualified only when it clashes.

import dream_quality
import dream_quality/rules/modules.{no_needless_qualification}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Imports.NoNeedlessQualification", [
    it("reports a qualified function that clashes with nothing", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map(items, twice)",
            "}",
            "",
            "fn twice(item: Int) -> Int {",
            "  item * 2",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "list.map",
          message: "list.map clashes with no other name: add map to the import of gleam/list, and write map",
        ),
      ])
      |> or_fail_with("Expected list.map to be reported")
    }),
    it("reports a qualified type and constructor", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/option",
            "",
            "pub fn wrap(item: Int) -> option.Option(Int) {",
            "  option.Some(item)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "option.Option",
          message: "option.Option clashes with no other name: add Option to the import of gleam/option, and write Option",
        ),
        create_expected_problem(
          at: "option.Some",
          message: "option.Some clashes with no other name: add Some to the import of gleam/option, and write Some",
        ),
      ])
      |> or_fail_with("Expected the type and the constructor to be reported")
    }),
    it("reports a name through an alias", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/string as text",
            "",
            "pub fn shout(word: String) -> String {",
            "  text.uppercase(word)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "text.uppercase",
          message: "text.uppercase clashes with no other name: add uppercase to the import of gleam/string, and write uppercase",
        ),
      ])
      |> or_fail_with("Expected a name through an alias to be reported")
    }),
    it("accepts a name that two modules give", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/dict",
            "import gleam/list",
            "",
            "pub fn double(items: List(Int), table: Dict(Int, Int)) -> Int {",
            "  list.map(items, twice)",
            "  dict.map(table, twice)",
            "  0",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a clash between two modules to pass")
    }),
    it("accepts a name that a local function has", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map(items, twice)",
            "}",
            "",
            "fn map(item: Int) -> Int {",
            "  item",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a local function to clash")
    }),
    it("accepts a name that a variable has", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  let map = 1",
            "  list.map(items, twice)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a variable to clash")
    }),
    it("accepts a constructor that a local type has", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import my_errors",
            "",
            "pub type SearchError {",
            "  NotFound(term: String)",
            "}",
            "",
            "pub fn fail() -> Int {",
            "  my_errors.NotFound(\"x\")",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the local constructor to clash")
    }),
    it("accepts a name that the prelude has", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import my_result",
            "",
            "pub fn wrap(item: Int) -> Int {",
            "  my_result.Ok(item)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected Ok to clash with the prelude")
    }),
    it("accepts a field of a record", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_total(cart: Cart) -> Int {", "  cart.total", "}"],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a field access to pass")
    }),
    it("reports a qualified name next to an import of names", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list.{filter}",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  items |> filter(is_big) |> list.map(twice)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "list.map",
          message: "list.map clashes with no other name: add map to the import of gleam/list, and write map",
        ),
      ])
      |> or_fail_with("Expected the import of names not to be a qualified name")
    }),
    it("accepts a name that an import gives under an alias", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list",
            "import gleam/dict.{map as map_values}",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map_values(items)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the alias of an imported name to clash")
    }),
    it("accepts the field of a field", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/list",
            "",
            "pub fn get_size(order: Order) -> Int {",
            "  order.list.size",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a name after a field not to be a module")
    }),
    it("accepts a field of a variable that hides a module name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import shop/files",
            "",
            "pub fn count(order: Order) -> Int {",
            "  files.count(order)",
            "}",
            "",
            "pub fn get_size(files: Order) -> Int {",
            "  files.size",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a variable with the name of the module to make the rule skip that module",
      )
    }),
    it("accepts a module name that a constant hides", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import shop/limits",
            "",
            "const limits = Limits(size: 1)",
            "",
            "pub fn get_size() -> Int {",
            "  limits.size",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_needless_qualification())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected a constant with the name of the module to make the rule skip that module",
      )
    }),
  ])
}
