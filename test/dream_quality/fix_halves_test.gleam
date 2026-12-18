//// When a proof fails, `fix` tries the groups of files in halves, so one
//// wrong fix does not stop the others. Each test builds a small package
//// with no dependency, so the command can build it.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  NoNeedlessQualification, OneToTwo, OneToUnknown, RootedStandards,
  UnsafeOneToTwo, run_in_vm, run_in_vm_with,
}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{
  create_fix_package, create_linked_package, save_acting_program,
}
import gleam/list.{all, filter, map, reverse}
import gleam/string.{contains, ends_with, join, split}
import simplifile.{delete, is_file, read}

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
    it("gives a short line with no words of a compiler that printed none", fn() {
      // Arrange
      let root =
        create_fix_package(name: "halves-silent", files: [
          #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
          #("src/shop/b.gleam", "pub fn get_b() -> Int {\n  1\n}\n"),
        ])
      let environment =
        save_acting_program(
          "build/test-fix/halves-silent-bin",
          program: "gleam",
          acting: "build",
          script: "if grep -q 2 src/shop/a.gleam src/shop/b.gleam; then echo stopped; exit 1; fi",
        )
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: each group of fixes fails a proof:\n  src/shop/a.gleam  the package does not build after its fixes\n    Fix.OneToTwo at src/shop/a.gleam:2  Put 2\n  src/shop/b.gleam  the package does not build after its fixes\n    Fix.OneToTwo at src/shop/b.gleam:2  Put 2\n  A fix that fails its proof is a fault of its rule, not of your code. Tell the author of the rule what the line above says.\nA proof failed, so the tool tried the fixes in 3 sets to keep each fix that passes.",
      ))
      |> or_fail_with("Expected the short line with no words of the compiler")
    }),
    it("stops and writes nothing when a dependency stops building", fn() {
      // Arrange
      let money =
        get_current_directory() <> "/build/test-fix/halves-outside/money"
      let root =
        create_linked_package(
          name: "halves-outside",
          shop_links: "[dependencies]\nmoney = { path = \"" <> money <> "\" }\n",
          money_links: "",
          files: [
            #("src/shop/price.gleam", price_source),
            #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              create_writing_test("pub fn get_amount( {"),
            ),
            ..map(["b", "c", "d", "e", "f", "g", "h"], create_qualified_module)
          ],
        )
      let standards =
        RootedStandards(rules: [NoNeedlessQualification, OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("SHOP_PATH", money <> "/src/money.gleam")],
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "fix wrote nothing: the package does not build now even with no fix, though it built when the run began. Something outside the fixes changed during the run, such as a path dependency or a file of the package. Make the package build, then run fix again:\n",
        ),
        contains(outcome.output, "money.gleam"),
        contains(outcome.output, "Not fixed"),
        get_try_lines(outcome.errors),
        read(root <> "/src/shop/a.gleam"),
        read(root <> "/src/shop/b.gleam"),
      )
      |> should
      |> be_equal(#(
        2,
        True,
        True,
        False,
        [
          "fix: try 1, 8 files", "fix: try 2, 4 files", "fix: try 3, 2 files",
          "fix: try 4, 1 file", "fix: try 5, 1 file", "fix: try 6, 3 files",
        ],
        Ok("pub fn get_a() -> Int {\n  1\n}\n"),
        Ok(
          "import shop/price\n\npub fn get_b() -> Int {\n  price.get_price()\n}\n",
        ),
      ))
      |> or_fail_with("Expected a stop at the sixth try, and no write")
    }),
    it("prints one line for each try, with its number and its files", fn() {
      // Arrange
      let root =
        create_fix_package(name: "halves-lines", files: [
          #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
          #("src/shop/b.gleam", "pub fn get_b() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToUnknown], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(get_try_lines(outcome.errors), has_times(outcome.errors))
      |> should
      |> be_equal(#(
        ["fix: try 1, 2 files", "fix: try 2, 1 file", "fix: try 3, 1 file"],
        True,
      ))
      |> or_fail_with("Expected three lines, each with a time")
    }),
    it("prints one line when the first try passes", fn() {
      // Arrange
      let root =
        create_fix_package(name: "halves-one-line", files: [
          #("src/shop/price.gleam", price_source),
          create_qualified_module("a"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, get_try_lines(outcome.errors))
      |> should
      |> be_equal(#(0, ["fix: try 1, 1 file"]))
      |> or_fail_with("Expected one line for the one try")
    }),
    it("runs no test for a set of fixes that does not build", fn() {
      // Arrange
      let marker =
        get_current_directory() <> "/build/test-fix/halves-no-test-marker"
      let _ = delete(marker)
      let _ =
        create_fix_package(name: "halves-no-test", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("test/shop_test.gleam", create_writing_test("ran")),
        ])
      let standards =
        RootedStandards(
          rules: [OneToUnknown],
          root: "build/test-fix/halves-no-test",
        )

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("SHOP_PATH", marker)],
        )

      // Assert
      #(outcome.exit_code, is_file(marker))
      |> should
      |> be_equal(#(2, Ok(False)))
      |> or_fail_with("Expected no run of the tests")
    }),
    it("runs the tests for a set of fixes that builds", fn() {
      // Arrange
      let marker =
        get_current_directory() <> "/build/test-fix/halves-test-marker"
      let _ = delete(marker)
      let _ =
        create_fix_package(name: "halves-test", files: [
          #("src/shop/price.gleam", price_source),
          create_qualified_module("a"),
          #("test/shop_test.gleam", create_writing_test("ran")),
        ])
      let standards =
        RootedStandards(
          rules: [NoNeedlessQualification],
          root: "build/test-fix/halves-test",
        )

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("SHOP_PATH", marker)],
        )

      // Assert
      #(outcome.exit_code, is_file(marker))
      |> should
      |> be_equal(#(0, Ok(True)))
      |> or_fail_with("Expected the tests to run")
    }),
  ])
}

/// The lines of the tries that `fix` printed to stderr, each without its
/// time.
fn get_try_lines(errors: String) -> List(String) {
  split(errors, "\n")
  |> filter(contains(_, "fix: try "))
  |> map(drop_time)
}

fn drop_time(line: String) -> String {
  case reverse(split(line, ", ")) {
    [_time, ..rest] -> join(reverse(rest), ", ")
    [] -> line
  }
}

/// Each line of a try ends with its time in seconds, as 0.4 s.
fn has_times(errors: String) -> Bool {
  split(errors, "\n")
  |> filter(contains(_, "fix: try "))
  |> all(ends_with(_, " s"))
}

/// The test module of a package: its main writes `text` to the file that
/// the variable SHOP_PATH names. The text of a fix rule of these tests
/// finds the character 1, which a path can hold, so the module names no
/// path.
fn create_writing_test(text: String) -> String {
  "pub fn main() -> Nil {\n  write_file(getenv(to_list(\"SHOP_PATH\")), \""
  <> text
  <> "\")\n}\n\npub type Chars\n\n@external(erlang, \"unicode\", \"characters_to_list\")\nfn to_list(text: String) -> Chars\n\n@external(erlang, \"os\", \"getenv\")\nfn getenv(name: Chars) -> Chars\n\n@external(erlang, \"file\", \"write_file\")\nfn write_file(path: Chars, text: String) -> Nil\n"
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
