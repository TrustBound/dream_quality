//// The fixes that a person decides on: an unsafe fix of a public label,
//// the suggestions that `fix --choose` makes one at a time, the problems
//// that the baseline records, and files that are links.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  OneToTwo, OneToTwoOrThree, RecordedExceptedStandards, RecordedStandards,
  RootedStandards, UnsafeOneToTwo, UnsafeRateToFactor, run_in_vm,
}
import fixtures/fix_packages.{create_fix_package}
import fixtures/init_folders.{save_nested}
import fixtures/packages.{get_current_directory}
import gleam/string.{contains}
import simplifile.{create_directory_all, create_symlink, delete, read}

const label_source = "pub fn get_total(rate rate: Int) -> Int {\n  rate * 2\n}\n"

const one_source = "pub fn get_total() -> Int {\n  1\n}\n"

const six_ones_source =
  "pub fn get_total() -> Int {\n  1\n  |> add(1)\n  |> add(1)\n  |> add(1)\n  |> add(1)\n  |> add(1)\n}\n\nfn add(a: Int, b: Int) -> Int {\n  a + b\n}\n"

const two_ones_source = "pub fn get_total() -> Int {\n  1 + 1\n}\n"

pub fn tests() -> TestSuite {
  describe("fix of what a person decides", [
    it("leaves a fix that changes a public label without --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "label-safe", files: [
          #("src/shop.gleam", label_source),
        ])
      let standards = RootedStandards(rules: [UnsafeRateToFactor], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.output, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#("No fix to make.", Ok(label_source)))
      |> or_fail_with("Expected the new label to stay out without --unsafe")
    }),
    it("makes a fix that changes a public label with --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "label-unsafe", files: [
          #("src/shop.gleam", label_source),
        ])
      let standards = RootedStandards(rules: [UnsafeRateToFactor], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "pub fn get_total(factor rate: Int) -> Int {\n  rate * 2\n}\n",
      ))
      |> or_fail_with("Expected the new label with --unsafe")
    }),
    it("lists each suggestion with the flag that makes it", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-list", files: [
          #("src/shop.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        0,
        "No fix to make.\n\nSuggestions, which a person picks one at a time:\n  Fix.OneToTwoOrThree  Put 2  fix --choose=src/shop.gleam:2:1\n  Fix.OneToTwoOrThree  Put 3  fix --choose=src/shop.gleam:2:2",
      ))
      |> or_fail_with("Expected both suggestions with their places")
    }),
    it("makes no suggestion without --choose", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-none", files: [
          #("src/shop.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(one_source))
      |> or_fail_with("Expected no suggestion, also with --unsafe")
    }),
    it("makes the suggestion at the place of --choose", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-choose", files: [
          #("src/shop.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:2", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      #(read(root <> "/src/shop.gleam"), outcome.output)
      |> should
      |> be_equal(#(
        Ok("pub fn get_total() -> Int {\n  3\n}\n"),
        "Fixed 1 problem in 1 file:\n  src/shop.gleam:2  Fix.OneToTwoOrThree  Put 3\n\nIn a copy, the tool proved: the code compiles with no new warning, the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make.\nThe fix is a suggestion, so the compiled code and the public interface can be different.\nThe tool ran no tests: the package has no test module that gleam test runs.",
      ))
      |> or_fail_with("Expected the second suggestion and what was proved")
    }),
    it("numbers the suggestions again after one choice", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-again", files: [
          #("src/shop.gleam", two_ones_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)
      let first =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:1", "--allow-uncommitted",
          ],
          standards:,
        )

      // Act
      let second =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(first.output, second.output, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(
        "Fixed 1 problem in 1 file:\n  src/shop.gleam:2  Fix.OneToTwoOrThree  Put 2\n\nIn a copy, the tool proved: the code compiles with no new warning, the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make.\nThe fix is a suggestion, so the compiled code and the public interface can be different.\nThe tool ran no tests: the package has no test module that gleam test runs.\n\nSuggestions, which a person picks one at a time:\n  Fix.OneToTwoOrThree  Put 2  fix --choose=src/shop.gleam:2:1\n  Fix.OneToTwoOrThree  Put 3  fix --choose=src/shop.gleam:2:2",
        "No fix to make.\n\nSuggestions, which a person picks one at a time:\n  Fix.OneToTwoOrThree  Put 2  fix --choose=src/shop.gleam:2:1\n  Fix.OneToTwoOrThree  Put 3  fix --choose=src/shop.gleam:2:2",
        Ok("pub fn get_total() -> Int {\n  2 + 1\n}\n"),
      ))
      |> or_fail_with("Expected the second 1 to have the numbers 1 and 2")
    }),
    it("writes nothing when no suggestion has the place", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-wrong", files: [
          #("src/shop.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:3", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      #(outcome.exit_code, outcome.output, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: no suggestion has the place src/shop.gleam:2:3. The places in src/shop.gleam are: src/shop.gleam:2:1, src/shop.gleam:2:2",
        Ok(one_source),
      ))
      |> or_fail_with("Expected the places that exist")
    }),
    it("lists at most ten places of the file of a wrong --choose", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-many", files: [
          #("src/shop.gleam", six_ones_source),
          #("src/shop/other.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:9", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: no suggestion has the place src/shop.gleam:2:9. The places in src/shop.gleam are: src/shop.gleam:2:1, src/shop.gleam:2:2, src/shop.gleam:3:1, src/shop.gleam:3:2, src/shop.gleam:4:1, src/shop.gleam:4:2, src/shop.gleam:5:1, src/shop.gleam:5:2, src/shop.gleam:6:1, src/shop.gleam:6:2, and 2 more: run fix to see all",
      )
      |> or_fail_with(
        "Expected ten places of the file, and the count of the rest",
      )
    }),
    it("says that the file of a wrong --choose has no suggestion", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-other-file", files: [
          #("src/shop.gleam", one_source),
          #("src/shop/other.gleam", "pub fn get_other() -> Int {\n  0\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToTwoOrThree], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop/other.gleam:2:1", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: no suggestion has the place src/shop/other.gleam:2:1. src/shop/other.gleam has no suggestion. Run fix to see all",
      )
      |> or_fail_with("Expected no place of another file")
    }),
    it("says that the package has no suggestion for --choose", fn() {
      // Arrange
      let root =
        create_fix_package(name: "suggest-empty", files: [
          #("src/shop.gleam", one_source),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:1", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: no suggestion has the place src/shop.gleam:2:1. The package has no suggestion",
      ))
      |> or_fail_with("Expected a safe fix not to count as a suggestion")
    }),
    it("refuses --choose with --unsafe", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--choose=src/shop.gleam:2:1", "--unsafe"],
          standards:,
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "--choose makes the one suggestion at its place, so it takes no --unsafe and no --rule",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected --unsafe to be refused with --choose")
    }),
    it("refuses --choose twice", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--choose=src/shop.gleam:2:1", "--choose=src/shop.gleam:2:2",
          ],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--choose names one suggestion, and it is given 2 times",
      )
      |> or_fail_with("Expected a second --choose to be refused")
    }),
    it("refuses a place with no number", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--choose=src/shop.gleam:2"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("--choose needs the place of a suggestion after =")
      |> or_fail_with("Expected a place with no number to be refused")
    }),
    it("refuses --choose with no place and a place with no line", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let bare = run_in_vm(arguments: ["fix", "--choose"], standards:)
      let path_only =
        run_in_vm(arguments: ["fix", "--choose=src/shop.gleam"], standards:)

      // Assert
      #(
        bare.exit_code,
        contains(bare.output, "--choose needs the place"),
        path_only.exit_code,
        contains(path_only.output, "--choose needs the place"),
      )
      |> should
      |> be_equal(#(2, True, 2, True))
      |> or_fail_with("Expected both places to be refused with the same text")
    }),
    it("refuses a place with line 0 or no path", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let zero =
        run_in_vm(arguments: ["fix", "--choose=src/shop.gleam:0:1"], standards:)
      let no_path = run_in_vm(arguments: ["fix", "--choose=:2:1"], standards:)

      // Assert
      #(zero.exit_code, no_path.exit_code)
      |> should
      |> be_equal(#(2, 2))
      |> or_fail_with("Expected line 0 and an empty path to be refused")
    }),
    it("refuses --choose and --recorded without the word fix", fn() {
      // Arrange
      let standards = RootedStandards(rules: [OneToTwoOrThree], root: ".")

      // Act
      let outcome = run_in_vm(arguments: ["--recorded"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--unsafe, --show, --allow-uncommitted, --rule, --choose and --recorded go only with the word fix",
      )
      |> or_fail_with("Expected --recorded to be refused without fix")
    }),
    it("leaves the problems that the baseline records", fn() {
      // Arrange
      let root = create_recorded_package("recorded-left")
      let standards = RecordedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(read(root <> "/src/shop.gleam"), read(root <> "/src/shop/price.gleam"))
      |> should
      |> be_equal(#(Ok(one_source), Ok("pub fn get_price() -> Int {\n  2\n}\n")))
      |> or_fail_with("Expected only the problem with no line to be fixed")
    }),
    it(
      "leaves a file that an exception covers when a baseline records problems",
      fn() {
        // Arrange
        let root = create_recorded_package("recorded-excepted")
        save_nested(
          root <> "/src/shop/tax.gleam",
          "pub fn get_tax() -> Int {\n  1\n}\n",
        )
        let standards =
          RecordedExceptedStandards(rules: [UnsafeOneToTwo], root:, exceptions: [
            #("Fix.UnsafeOneToTwo", "src/shop/tax.gleam"),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )

        // Assert
        #(
          read(root <> "/src/shop/tax.gleam"),
          read(root <> "/src/shop/price.gleam"),
        )
        |> should
        |> be_equal(#(
          Ok("pub fn get_tax() -> Int {\n  1\n}\n"),
          Ok("pub fn get_price() -> Int {\n  2\n}\n"),
        ))
        |> or_fail_with("Expected only the file with no exception to be fixed")
      },
    ),
    it(
      "names a file that does not parse when a baseline records problems",
      fn() {
        // Arrange
        let root = create_recorded_package("recorded-broken")
        save_nested(root <> "/src/shop/broken.gleam", "pub fn (\n")
        let standards = RecordedStandards(rules: [UnsafeOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )

        // Assert
        #(outcome.exit_code, contains(outcome.output, "src/shop/broken.gleam"))
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the file that does not parse to stop the fix")
      },
    ),
    it("fixes the problems that the baseline records with --recorded", fn() {
      // Arrange
      let root = create_recorded_package("recorded-fixed")
      let standards = RecordedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--recorded", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(read(root <> "/src/shop.gleam"), read(root <> "/src/shop/price.gleam"))
      |> should
      |> be_equal(#(
        Ok("pub fn get_total() -> Int {\n  2\n}\n"),
        Ok("pub fn get_price() -> Int {\n  2\n}\n"),
      ))
      |> or_fail_with("Expected both problems to be fixed")
    }),
    it("writes nothing to a file that is a link", fn() {
      // Arrange
      let root = create_fix_package(name: "link-file", files: [])
      let target = get_current_directory() <> "/" <> root <> "/elsewhere.txt"
      save_nested(target, one_source)
      let _ = create_directory_all(root <> "/src")
      let _ = create_symlink(to: target, from: root <> "/src/shop.gleam")
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.output, read(target))
      |> should
      |> be_equal(#(
        "fix wrote nothing: src/shop.gleam is a link, so a write could change a file outside the package. Fix this file by hand",
        Ok(one_source),
      ))
      |> or_fail_with("Expected the link to stop the write")
    }),
    it("writes nothing to a named file in a folder that is a link", fn() {
      // Arrange
      let root = create_fix_package(name: "link-folder", files: [])
      let target = get_current_directory() <> "/" <> root <> "-target/elsewhere"
      save_nested(target <> "/price.gleam", one_source)
      let _ = create_directory_all(root <> "/src")
      let _ = create_symlink(to: target, from: root <> "/src/shop")
      save_nested(
        root <> "/src/shop.gleam",
        "pub fn get_total() -> Int {\n  0\n}\n",
      )
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--allow-uncommitted", "src/shop/price.gleam"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: src/shop is a link, so a write could change a file outside the package. Fix this file by hand",
      )
      |> or_fail_with("Expected the linked folder to stop the write")
    }),
  ])
}

/// A package whose baseline records the `1` of `src/shop.gleam`, and a new
/// module with a `1` that the baseline does not have.
fn create_recorded_package(name: String) -> String {
  let root = create_fix_package(name:, files: [#("src/shop.gleam", one_source)])
  let assert 0 =
    run_in_vm(
      arguments: ["baseline", "record", "Fix.UnsafeOneToTwo"],
      standards: RecordedStandards(rules: [UnsafeOneToTwo], root:),
    ).exit_code
  save_nested(
    root <> "/src/shop/price.gleam",
    "pub fn get_price() -> Int {\n  1\n}\n",
  )
  let _ = delete(root <> "/build")
  root
}
