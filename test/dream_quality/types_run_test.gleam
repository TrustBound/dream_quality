//// The tests of a run of the command with a rule that reads the types of
//// the public API: the compiler is asked only when such a rule is on, a
//// package that does not compile stops the run, and a rule that sees no
//// public module says so.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  type Printed, type TestRule, BlankStandards, BuiltStandards, NoNestedCase,
  NoTextError, NoTextErrorIn, run_in_vm_at,
}
import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, save_file,
}
import gleam/string.{contains}
import simplifile.{is_file}

const text_error_source =
  "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n"

const broken_source =
  "pub fn charge() -> Int {\n  case 1 {\n    _ -> case 2 {\n      _ -> \"text\"\n    }\n  }\n}\n"

const text_error_message =
  "src/shop.gleam:1:1: [Api.NoTextError] charge returns a Result with a String error: give the error a type with one constructor for each case"

/// A package under build/ with one module, `src/shop.gleam`, and no
/// `manifest.toml`.
fn create_shop(folder: String, source: String) -> String {
  let root = "build/test-types-" <> folder
  create_empty_directory(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\n")
  create_directory_if_missing(root <> "/src")
  save_file(root <> "/src/shop.gleam", source)
  root
}

fn run_rules(
  root: String,
  rules: List(TestRule),
  arguments arguments: List(String),
) -> Printed {
  run_in_vm_at(
    folder: root,
    arguments:,
    standards: BuiltStandards(base: BlankStandards, rules:, reporters: []),
  )
}

pub fn tests() -> TestSuite {
  describe("a run with a rule that reads types", [
    it("reports a problem at its path in the package", fn() {
      // Arrange
      let root = create_shop("found", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, text_error_message))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with("Expected exit code 1 and the problem")
    }),
    it(
      "checks a package with a warning and a test module that does not compile",
      fn() {
        // Arrange
        let root =
          create_shop(
            "test-broken",
            "pub fn charge() -> Result(Int, String) {\n  let unused = 1\n  Ok(1)\n}\n",
          )
        create_directory_if_missing(root <> "/test")
        save_file(
          root <> "/test/shop_test.gleam",
          "pub fn main() -> Int {\n  \"text\"\n}\n",
        )

        // Act
        let printed = run_rules(root, [NoTextError], arguments: [])

        // Assert
        #(printed.exit_code, contains(printed.output, text_error_message))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the source")
      },
    ),
    it("leaves no manifest.toml in a package that had none", fn() {
      // Arrange
      let root = create_shop("manifest", text_error_source)

      // Act
      let _printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      is_file(root <> "/manifest.toml")
      |> should
      |> be_equal(Ok(False))
      |> or_fail_with("Expected no new file that Git sees")
    }),
    it(
      "stops with exit code 2 when the code does not compile, and still runs the other rules",
      fn() {
        // Arrange
        let root = create_shop("broken", broken_source)

        // Act
        let printed =
          run_rules(
            root,
            [NoTextError, NoNestedCase(max_depth: 1)],
            arguments: [],
          )

        // Assert
        #(
          printed.exit_code,
          contains(
            printed.output,
            "gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error: Type mismatch at src/shop.gleam:",
          ),
          contains(printed.output, "[Lint.NoNestedCase]"),
        )
        |> should
        |> be_equal(#(2, True, True))
        |> or_fail_with("Expected the error of Gleam and the nested case")
      },
    ),
    it("does not ask the compiler when no rule that reads types is on", fn() {
      // Arrange
      let root = create_shop("untyped", broken_source)

      // Act
      let printed = run_rules(root, [NoNestedCase(max_depth: 1)], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, "gleam export"))
      |> should
      |> be_equal(#(1, False))
      |> or_fail_with("Expected the broken code to pass the export by")
    }),
    it("does not ask the compiler when --only leaves the rule out", fn() {
      // Arrange
      let root = create_shop("only", broken_source)

      // Act
      let printed =
        run_rules(root, [NoTextError, NoNestedCase(max_depth: 1)], arguments: [
          "--only=Lint.NoNestedCase",
        ])

      // Assert
      #(printed.exit_code, contains(printed.output, "gleam export"))
      |> should
      |> be_equal(#(1, False))
      |> or_fail_with("Expected --only to turn the rule off")
    }),
    it("says that a rule that covers only tests checked nothing", fn() {
      // Arrange
      let root = create_shop("tests-only", text_error_source)
      create_directory_if_missing(root <> "/test")
      save_file(root <> "/test/shop_test.gleam", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextErrorIn(include: ["test/**"])], [])

      // Assert
      #(
        printed.exit_code,
        contains(
          printed.output,
          "Api.NoTextError reads the types of the public API, and covers no public module under src, so it checked nothing: change its include or exclude",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the rule that saw nothing to stop the run")
    }),
    it("stops with the text of Gleam when a dependency cannot be found", fn() {
      // Arrange
      let root = create_shop("missing-dependency", text_error_source)
      save_file(
        root <> "/gleam.toml",
        "name = \"shop\"\n\n[dependencies]\nno_such_package_of_the_tests = { path = \"../no-such-folder\" }\n",
      )

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(
        printed.exit_code,
        contains(
          printed.output,
          "gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error:",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the error of Gleam")
    }),
    it("works in a folder whose path has a space", fn() {
      // Arrange
      let root = create_shop("with space", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, text_error_message))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with("Expected the run to work in a folder with a space")
    }),
  ])
}
