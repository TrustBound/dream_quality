//// The command `fix`: it makes the fixes in a copy, proves them, and
//// writes them only when each proof passes. Each test builds a small
//// package with no dependency, so the command can build it.

import dream_quality/internal/cli
import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types, no_needless_qualification,
  order_in_file,
}
import dream_quality/standards.{set_root}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/fix_packages.{
  commit_package, create_fix_package, create_outside_package,
}
import fixtures/fix_rules.{
  first_one_to_two, no_new, no_note, old_to_new, one_to_one, one_to_two,
  one_to_unknown, one_to_unused, rate_to_factor, twice_one, unsafe_one_to_two,
}
import fixtures/packages.{
  get_current_directory, save_file, set_full_permissions, set_no_permissions,
}
import fixtures/rule_sets.{create_standards_with}
import gleam/string
import simplifile

pub fn tests() -> TestSuite {
  describe("fix", [
    it("says that there is no fix to make when no rule has one", fn() {
      // Arrange
      let root =
        create_fix_package(name: "none", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected no fix")
    }),
    it("writes the name without its module, and adds it to the import", fn() {
      // Arrange
      let root =
        create_fix_package(name: "import", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("build/packages/note.txt", "The downloaded packages."),
        ])
      commit_package(root)
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected get_price in the import, with no module name")
    }),
    it("lists each fix and what the copy proved", fn() {
      // Arrange
      let root =
        create_fix_package(name: "listed", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      commit_package(root)
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      Ok(outcome.output <> "\n")
      |> should
      |> be_equal(simplifile.read("test/snippets/output/fix.txt"))
      |> or_fail_with("Expected the fix and the proof of the docs")
    }),
    it("fixes a file where a crash names its place in the source", fn() {
      // Arrange
      let root =
        create_fix_package(name: "crash-place", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n\npub fn get_first(totals: List(Int)) -> Int {\n  let assert [first, ..] = totals as \"no total\"\n  first\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n\npub fn get_first(totals: List(Int)) -> Int {\n  let assert [first, ..] = totals as \"no total\"\n  first\n}\n",
      ))
      |> or_fail_with("Expected the fix, with the places of the crash moved")
    }),
    it("moves each part with its comments, then fixes the moved names", fn() {
      // Arrange
      let root =
        create_fix_package(name: "order", files: [
          #(
            "src/shop.gleam",
            "//// The shop.\n\nimport shop/price\n\n/// Doubles.\nfn double(value: Int) -> Int {\n  value * 2\n}\n\n// The total.\n/// Gives the total.\npub fn get_total() -> Int {\n  double(price.get_price())\n}\n\npub type Cart {\n  Cart(total: Int)\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards =
        create_standards_with([
          order_in_file(order: [
            Imports,
            Types,
            PublicFunctions,
            PrivateFunctions,
          ]),
          no_needless_qualification(),
        ])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "//// The shop.\n\nimport shop/price.{get_price}\n\npub type Cart {\n  Cart(total: Int)\n}\n\n// The total.\n/// Gives the total.\npub fn get_total() -> Int {\n  double(get_price())\n}\n\n/// Doubles.\nfn double(value: Int) -> Int {\n  value * 2\n}\n",
      ))
      |> or_fail_with("Expected the parts in order, each with its comments")
    }),
    it("writes nothing with --show", fn() {
      // Arrange
      let source =
        "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n"
      let root =
        create_fix_package(name: "show", files: [
          #("src/shop.gleam", source),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix", "--show"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(source))
      |> or_fail_with("Expected the file as it was")
    }),
    it("says what --show would fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "show-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--show", "--unsafe"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "The fixes of 1 problem in 1 file pass each proof, and fix --show wrote nothing.",
      )
      |> or_fail_with("Expected the --show heading")
    }),
    it("fixes only the files of the paths", fn() {
      // Arrange
      let other =
        "import shop/price\n\npub fn get_other() -> Int {\n  price.get_price()\n}\n"
      let root =
        create_fix_package(name: "paths", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/other.gleam", other),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix", "src/shop.gleam"], standards)

      // Assert
      simplifile.read(root <> "/src/shop/other.gleam")
      |> should
      |> be_equal(Ok(other))
      |> or_fail_with("Expected the file outside the paths as it was")
    }),
    it("fixes a package that the root names by its absolute path", fn() {
      // Arrange
      let root =
        create_fix_package(name: "absolute", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(get_current_directory() <> "/" <> root)

      // Act
      let _ = cli.run_with(["fix"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected the fix at the absolute root")
    }),
    it("checks the folder of the command when the root is that folder", fn() {
      // Arrange
      let standards =
        create_standards_with([no_new()])
        |> set_root(".")

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected no fix in this repository")
    }),
    it("refuses a file with changes that are not committed", fn() {
      // Arrange
      let root =
        create_fix_package(name: "uncommitted", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      save_file(
        root <> "/src/shop.gleam",
        "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
      )
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: these files have changes that are not committed: src/shop.gleam. Commit them, or add --allow-uncommitted",
      )
      |> or_fail_with("Expected the uncommitted file to stop the write")
    }),
    it("refuses a file that Git ignores", fn() {
      // Arrange
      let root =
        create_fix_package(name: "ignored", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #(".gitignore", "src/shop.gleam\n"),
        ])
      commit_package(root)
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "these files have changes that are not committed: src/shop.gleam",
      )
      |> or_fail_with("Expected the file that Git ignores to stop the write")
    }),
    it("refuses a package outside Git", fn() {
      // Arrange
      let root =
        create_outside_package(files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: Git cannot say if the files have changes that are not committed. Add --allow-uncommitted to write anyway",
      )
      |> or_fail_with("Expected a package outside Git to stop the write")
    }),
    it("writes outside Git with --allow-uncommitted", fn() {
      // Arrange
      let root =
        create_outside_package(files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected the fix outside Git")
    }),
    it("holds a file that is not formatted", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unformatted", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n    price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_needless_qualification()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "No fix was made.\n\nNot fixed:\n  src/shop.gleam  the file is not formatted, so run gleam format first",
      )
      |> or_fail_with("Expected the file that is not formatted to be held")
    }),
    it("holds a file where two fixes change the same place", fn() {
      // Arrange
      let root =
        create_fix_package(name: "overlap", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([twice_one()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop.gleam  two fixes change the same place, so fix it by hand",
      )
      |> or_fail_with("Expected the file with overlapping fixes to be held")
    }),
    it("says that the package does not build before any fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "broken", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1 + \"\"\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_two()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "fix wrote nothing: the package does not build before any fix:",
      )
      |> or_fail_with("Expected the broken package to stop the run")
    }),
    it("writes nothing when the fixes break the build", fn() {
      // Arrange
      let root =
        create_fix_package(name: "breaks", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_unknown()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "fix wrote nothing: the package does not build after the fixes:",
      )
      |> or_fail_with("Expected the broken build to stop the write")
    }),
    it("writes nothing when the fixes add a warning", fn() {
      // Arrange
      let root =
        create_fix_package(name: "warns", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_unused()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes add warnings: 0 before, 1 after",
      )
      |> or_fail_with("Expected the new warning to stop the write")
    }),
    it("writes nothing when a safe fix changes the compiled code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "code", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_two()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes change the compiled code of shop",
      )
      |> or_fail_with("Expected the new code to stop the write")
    }),
    it(
      "writes nothing when a safe fix changes a label of a public function",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "label", files: [
            #(
              "src/shop.gleam",
              "pub fn get_total(rate rate: Int) -> Int {\n  rate * 2\n}\n",
            ),
          ])
        let standards =
          create_standards_with([rate_to_factor()])
          |> set_root(root)

        // Act
        let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

        // Assert
        outcome.output
        |> should
        |> be_equal("fix wrote nothing: the fixes change the public interface")
        |> or_fail_with("Expected the new label to stop the write")
      },
    ),
    it("writes nothing when the tests fail after the fixes", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let _ =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok("pub fn get_total() -> Int {\n  1\n}\n"))
      |> or_fail_with("Expected the source that the tests need")
    }),
    it("says that the tests fail, with the end of their output", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)

      // Assert
      #(
        string.starts_with(
          outcome.output,
          "fix wrote nothing: the tests fail after the fixes.",
        ),
        string.contains(outcome.output, "the total grew"),
        outcome.exit_code,
      )
      |> should
      |> be_equal(#(True, True, 2))
      |> or_fail_with("Expected the failure and the message of the test")
    }),
    it("says that it ran no tests when the package has no test module", fn() {
      // Arrange
      let root =
        create_fix_package(name: "no-tests", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "The tool ran no tests: the package has no test module that gleam test runs.",
      )
      |> or_fail_with("Expected the note that no test ran")
    }),
    it("makes an unsafe fix with --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unsafe", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let _ =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)

      // Assert
      simplifile.read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok("pub fn get_total() -> Int {\n  2\n}\n"))
      |> or_fail_with("Expected the unsafe fix")
    }),
    it("says that an unsafe fix can change the code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unsafe-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "Some fixes are unsafe, so the compiled code and the public interface can be different.",
      )
      |> or_fail_with("Expected the warning about unsafe fixes")
    }),
    it("leaves an unsafe fix without --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "safe-only", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected no safe fix")
    }),
    it("makes only the fixes of the rule of --rule", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_two(), no_needless_qualification()])
        |> set_root(root)

      // Act
      let _ =
        cli.run_with(
          [
            "fix", "--rule=Imports.NoNeedlessQualification",
            "--allow-uncommitted",
          ],
          standards,
        )

      // Assert
      simplifile.read(root <> "/src/shop/price.gleam")
      |> should
      |> be_equal(Ok("pub fn get_price() -> Int {\n  1\n}\n"))
      |> or_fail_with("Expected no fix of the other rule")
    }),
    it("writes nothing when a fix keeps its problem", fn() {
      // Arrange
      let root =
        create_fix_package(name: "kept", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([one_to_one()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: a fix of Fix.OneToOne in src/shop.gleam did not remove its problem",
      )
      |> or_fail_with("Expected the kept problem to stop the write")
    }),
    it("writes nothing when a fix gives another rule a problem", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rose", files: [
          #("src/shop.gleam", "pub fn get_old() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([old_to_new(), no_new()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: after the fixes, src/shop.gleam has more problems of Fix.NoNew",
      )
      |> or_fail_with("Expected the new problem to stop the write")
    }),
    it("writes nothing when a fix removes a comment", fn() {
      // Arrange
      let root =
        create_fix_package(name: "comment", files: [
          #("src/shop.gleam", "// note\npub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        create_standards_with([no_note()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes change the comments of src/shop.gleam",
      )
      |> or_fail_with("Expected the lost comment to stop the write")
    }),
    it("stops after 20 rounds that each find a fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rounds", files: [
          #(
            "src/shop.gleam",
            "pub fn get_ones() -> List(Int) {\n  [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]\n}\n",
          ),
        ])
      let standards =
        create_standards_with([first_one_to_two()])
        |> set_root(root)

      // Act
      let outcome = cli.run_with(["fix", "--allow-uncommitted"], standards)

      // Assert
      outcome.output
      |> should
      |> be_equal("fix wrote nothing: after 20 rounds, a run still finds a fix")
      |> or_fail_with("Expected the rounds to stop")
    }),
    it("writes nothing when it cannot copy the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "locked", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("notes.txt", "locked"),
        ])
      set_no_permissions(root <> "/notes.txt")
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)
      set_full_permissions(root <> "/notes.txt")

      // Assert
      outcome.output
      |> should
      |> contain_string("fix wrote nothing: the tool could not copy")
      |> or_fail_with("Expected the locked folder to stop the copy")
    }),
    it("says that it could not write a file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "read-only", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let assert Ok(Nil) =
        simplifile.set_permissions_octal(root <> "/src", 0o555)
      let standards =
        create_standards_with([unsafe_one_to_two()])
        |> set_root(root)

      // Act
      let outcome =
        cli.run_with(["fix", "--unsafe", "--allow-uncommitted"], standards)
      set_full_permissions(root <> "/src")

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the tool could not read or write src/shop.gleam",
      )
      |> or_fail_with("Expected the read-only file to stop the write")
    }),
    it("refuses --unsafe without the word fix", fn() {
      // Arrange
      let standards = create_standards_with([no_new()])

      // Act
      let outcome = cli.run_with(["--unsafe"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--unsafe, --show, --allow-uncommitted and --rule go only with the word fix",
      )
      |> or_fail_with("Expected --unsafe alone to be refused")
    }),
    it("refuses --rule with no equals sign", fn() {
      // Arrange
      let standards = create_standards_with([no_new()])

      // Act
      let outcome = cli.run_with(["fix", "--rule", "Modules.Order"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--rule needs a rule name after =, such as --rule=Modules.Order",
      )
      |> or_fail_with("Expected --rule with a space to be refused")
    }),
    it("refuses --rule with an empty name", fn() {
      // Arrange
      let standards = create_standards_with([no_new()])

      // Act
      let outcome = cli.run_with(["fix", "--rule="], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--rule needs a rule name after =, such as --rule=Modules.Order",
      )
      |> or_fail_with("Expected an empty rule name to be refused")
    }),
    it("refuses --only with the word fix", fn() {
      // Arrange
      let standards = create_standards_with([no_new()])

      // Act
      let outcome = cli.run_with(["fix", "--only=Modules.Order"], standards)

      // Assert
      outcome.output
      |> should
      |> contain_string("fix takes --rule=<name> in place of --only")
      |> or_fail_with("Expected --only to be refused with fix")
    }),
  ])
}
