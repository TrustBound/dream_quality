//// When a proof fails, `fix` tries the groups of files in halves, so one
//// wrong fix does not stop the others. Each test builds a small package
//// with no dependency, so the command can build it.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  NoNeedlessQualification, OneToTwo, OneToUnknown, RootedStandards,
  UnsafeOneToTwo, run_in_vm,
}
import fixtures/fix_packages.{create_fix_package}
import gleam/list.{map}
import gleam/string.{contains}
import simplifile.{read}

const price_source = "pub fn get_price() -> Int {\n  0\n}\n"

pub fn tests() -> TestSuite {
  describe("fix after a failed proof", [
    it("writes the seven fixes that pass, and names the one that fails", fn() {
      // Arrange
      let good = ["a", "b", "c", "d", "e", "f", "g"]
      let root =
        create_fix_package(name: "halves-one", files: [
          #("src/shop/price.gleam", price_source),
          #("src/shop/h.gleam", "pub fn get_h() -> Int {\n  1\n}\n"),
          ..map(good, create_qualified_module)
        ])
      let standards =
        RootedStandards(rules: [NoNeedlessQualification, OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "Fixed 7 problems in 7 files:"),
        contains(
          outcome.output,
          "Not fixed:\n  src/shop/h.gleam  the fixes change the compiled code of shop@h\n    Fix.OneToTwo at src/shop/h.gleam:2  Put 2\n  A fix that fails its proof is a fault of its rule, not of your code. Tell the author of the rule what the line above says.\n",
        ),
        contains(
          outcome.output,
          "A proof failed, so the tool tried the fixes in 7 sets to keep each fix that passes.",
        ),
        read(root <> "/src/shop/a.gleam"),
        read(root <> "/src/shop/h.gleam"),
      )
      |> should
      |> be_equal(#(
        1,
        True,
        True,
        True,
        Ok(
          "import shop/price.{get_price}\n\npub fn get_a() -> Int {\n  get_price()\n}\n",
        ),
        Ok("pub fn get_h() -> Int {\n  1\n}\n"),
      ))
      |> or_fail_with("Expected 7 fixes in 7 tries, and the wrong one named")
    }),
    it("keeps the first of two fixes that fail only together", fn() {
      // Arrange
      let root =
        create_fix_package(name: "halves-together", files: [
          #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
          #("src/shop/b.gleam", "pub fn get_b() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop/a\nimport shop/b\n\npub fn main() -> Nil {\n  case a.get_a() + b.get_b() < 4 {\n    True -> Nil\n    False -> panic as \"both changed\"\n  }\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        contains(
          outcome.output,
          "Not fixed:\n  src/shop/b.gleam  the tests fail with its fixes\n    Fix.UnsafeOneToTwo at src/shop/b.gleam:2  ",
        ),
        contains(
          outcome.output,
          "\n    The tests pass without these fixes and fail with them, and the files of these fixes are as they were. A fix that changes what the code does is a fault of its rule. A test that reads the source of a file fails for any change of that file: to keep such a file as it is, leave it out of the rule with set_exclude.\n    The output of gleam test with the fixes:\n",
        ),
        contains(outcome.output, "both changed"),
        contains(outcome.output, "not of your code"),
        read(root <> "/src/shop/a.gleam"),
        read(root <> "/src/shop/b.gleam"),
      )
      |> should
      |> be_equal(#(
        True,
        True,
        True,
        False,
        Ok("pub fn get_a() -> Int {\n  2\n}\n"),
        Ok("pub fn get_b() -> Int {\n  1\n}\n"),
      ))
      |> or_fail_with("Expected the fix of a, and b named")
    }),
    it("writes nothing when each group fails, and names each one", fn() {
      // Arrange
      let root =
        create_fix_package(name: "halves-all", files: [
          #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
          #("src/shop/b.gleam", "pub fn get_b() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToUnknown], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output, read(root <> "/src/shop/a.gleam"))
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: each group of fixes fails a proof:\n  src/shop/a.gleam  the package does not build after its fixes. The compiler says: error: Unknown variable\n    Fix.OneToUnknown at src/shop/a.gleam:2  Put unknown\n  src/shop/b.gleam  the package does not build after its fixes. The compiler says: error: Unknown variable\n    Fix.OneToUnknown at src/shop/b.gleam:2  Put unknown\n  A fix that fails its proof is a fault of its rule, not of your code. Tell the author of the rule what the line above says.\nA proof failed, so the tool tried the fixes in 3 sets to keep each fix that passes.",
        Ok("pub fn get_a() -> Int {\n  1\n}\n"),
      ))
      |> or_fail_with("Expected both groups named, and no write")
    }),
  ])
}

/// A module `shop/<name>` that writes `price.get_price()`, which the rule
/// of needless qualification fixes.
fn create_qualified_module(name: String) -> #(String, String) {
  #(
    "src/shop/" <> name <> ".gleam",
    "import shop/price\n\npub fn get_"
      <> name
      <> "() -> Int {\n  price.get_price()\n}\n",
  )
}
