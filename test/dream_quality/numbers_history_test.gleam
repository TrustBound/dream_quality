import dream_test/matchers.{
  be_equal, be_ok, contain_string, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BaselineStandards, CommitChecklistStandards, MissingFilesRule, NoNestedCase,
  Printed, RootedStandards, run_in_vm, run_in_vm_with,
}
import fixtures/git_branches.{commit_all, read_commit, run_git}
import fixtures/packages.{create_empty_directory}
import fixtures/projects.{
  create_package_with, save_failing_program, start_repository,
}
import gleam/list.{first, length}
import gleam/result.{map, unwrap}
import gleam/string.{contains, repeat, replace, slice, split, split_once}
import simplifile.{
  create_directory_all, delete, is_file, read, set_permissions_octal, write,
}

pub fn tests() -> TestSuite {
  describe("the word numbers", [
    group("the history of a branch", [
      it("reports why Git could not read the commit", fn() {
        // Arrange
        let root =
          create_package_with("nh-failed-id", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        start_repository(root)
        let environment =
          save_failing_program(
            "build/test-cli-nh-failed-id-bin",
            program: "git",
            failing: "rev-parse HEAD",
            exit_code: 128,
            output: "no commit",
          )
        let expected = Printed(exit_code: 2, output: "no commit", errors: "")

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["numbers", root],
            standards: BaselineStandards(root:),
            environment:,
          )

        // Assert
        outcome
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the exact command response")
      }),
      it("reports why Git could not read the commit date", fn() {
        // Arrange
        let root =
          create_package_with("nh-failed-date", [
            #("src/shop.gleam", "//// The shop.\n\npub const total = 1\n"),
            #("README.md", "# Shop\n"),
          ])
        start_repository(root)
        let environment =
          save_failing_program(
            "build/test-cli-nh-failed-date-bin",
            program: "git",
            failing: "log -1 --format=%cs HEAD",
            exit_code: 128,
            output: "no date",
          )
        let expected = Printed(exit_code: 2, output: "no date", errors: "")

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["numbers", root],
            standards: BaselineStandards(root:),
            environment:,
          )

        // Assert
        outcome
        |> should
        |> be_equal(expected)
        |> or_fail_with("Expected the exact command response")
      }),
      it("names the cause when it cannot read history.jsonl", fn() {
        // Arrange
        let root =
          create_package_with("nh-history-folder", [
            #("README.md", "# Shop\n"),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        let assert Ok(Nil) = create_directory_all(folder <> "/history.jsonl")
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "numbers cannot read " <> folder <> "/history.jsonl: Is a directory",
          ),
          contains(outcome.output, "numbers cannot write"),
        )
        |> should
        |> be_equal(#(2, True, False))
        |> or_fail_with(
          "Expected the cause of the read, not an empty history that is written over",
        )
      }),
      it("names the cause when it cannot look at the folder", fn() {
        // Arrange
        let root =
          create_package_with("nh-locked-parent", [
            #("src/fee.gleam", "pub fn get_fee() -> Int {\n  1\n}\n"),
          ])
        let locked = root <> "-locked"
        create_empty_directory(locked)
        let assert Ok(Nil) = set_permissions_octal(locked, 0o000)
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", locked <> "/numbers"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(locked, 0o755)

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "numbers cannot read the folder "
            <> locked
            <> "/numbers: Permission denied",
        ))
        |> or_fail_with("Expected the cause, not a folder that is not there")
      }),
      it("adds the line of the commit to history.jsonl", fn() {
        // Arrange
        let root =
          create_package_with("nh-line", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let commit = read_commit(root, "HEAD")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/history.jsonl")
        |> should
        |> be_ok
        |> contain_string(
          "{\"report\":1,\"commit\":\"" <> commit <> "\",\"date\":\"",
        )
        |> or_fail_with("Expected the line of the commit")
      }),
      it("writes the numbers of each rule in the line", fn() {
        // Arrange
        let root =
          create_package_with("nh-rules", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/history.jsonl")
        |> should
        |> be_ok
        |> contain_string(
          "\"Lint.NoNestedCase\":{\"problems\":1,\"clean\":1,\"whole\":2,\"of\":\"files\",\"percent\":\"50.0\"}",
        )
        |> or_fail_with("Expected the numbers of Lint.NoNestedCase")
      }),
      it("writes the table of the last commit on the page", fn() {
        // Arrange
        let root =
          create_package_with("nh-page", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string(
          "| Rule | Problems | Before this merge | Files with none | Percentage |\n| --- | ---: | ---: | ---: | ---: |\n",
        )
        |> or_fail_with("Expected the table of today")
      }),
      it("shows no earlier count for the first line", fn() {
        // Arrange
        let root =
          create_package_with("nh-page-first", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("| `Lint.NoNestedCase` | 1 | - | 1 of 2 | 50.0% |\n")
        |> or_fail_with("Expected the row of the first line")
      }),
      it("calls the first line the first line in the last merges", fn() {
        // Arrange
        let root =
          create_package_with("nh-first-change", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("` | The first line |\n")
        |> or_fail_with("Expected: The first line")
      }),
      it("names the branch of --branch in the heading of the page", fn() {
        // Arrange
        let root =
          create_package_with("nh-branch", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder, "--branch=trunk"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("# The standards of `trunk`\n")
        |> or_fail_with("Expected the heading of trunk")
      }),
      it("gives the count before this merge from the line before", fn() {
        // Arrange
        let root =
          create_package_with("nh-before", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          write(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool) -> Int {\n  case open {\n    True -> 1\n    False -> 0\n  }\n}\n",
          )
        commit_all(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("| `Lint.NoNestedCase` | 0 | 1 | 2 of 2 | 100% |\n")
        |> or_fail_with("Expected 0 now and 1 before")
      }),
      it("says what changed since the line before", fn() {
        // Arrange
        let root =
          create_package_with("nh-change", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          write(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool) -> Int {\n  case open {\n    True -> 1\n    False -> 0\n  }\n}\n",
          )
        commit_all(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("` | `Lint.NoNestedCase` 1 to 0 |\n")
        |> or_fail_with("Expected: Lint.NoNestedCase 1 to 0")
      }),
      it("writes the page of the guide", fn() {
        // Arrange
        let root =
          create_package_with("nh-guide", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          write(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool) -> Int {\n  case open {\n    True -> 1\n    False -> 0\n  }\n}\n",
          )
        commit_all(root)
        let first = slice(read_commit(root, "HEAD~1"), 0, 7)
        let second = slice(read_commit(root, "HEAD"), 0, 7)
        let assert Ok(guide) = read("test/snippets/output/numbers_page.md")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> map(format_fixed_page(_, first:, second:))
        |> should
        |> be_ok
        |> be_equal(guide)
        |> or_fail_with("Expected the page of the guide")
      }),
      it("puts the newest merge first in the last merges", fn() {
        // Arrange
        let root =
          create_package_with("nh-order", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          write(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool) -> Int {\n  case open {\n    True -> 1\n    False -> 0\n  }\n}\n",
          )
        commit_all(root)
        let newest = read_commit(root, "HEAD")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> map(get_first_row)
        |> should
        |> be_ok
        |> contain_string(
          "`" <> slice(newest, 0, 7) <> "` | `Lint.NoNestedCase` 1 to 0 |",
        )
        |> or_fail_with("Expected the newest commit first")
      }),
      it("changes nothing for a commit that already has a line", fn() {
        // Arrange
        let root =
          create_package_with("nh-again", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(before) = read(folder <> "/history.jsonl")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/history.jsonl")
        |> should
        |> be_ok
        |> be_equal(before)
        |> or_fail_with("Expected the same history")
      }),
      it("says that a commit that already has a line changes nothing", fn() {
        // Arrange
        let root =
          create_package_with("nh-again-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let commit = read_commit(root, "HEAD")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: folder
            <> "/history.jsonl already has commit "
            <> slice(commit, 0, 7)
            <> ", so numbers changed nothing.",
          errors: "",
        ))
        |> or_fail_with("Expected exit code 0 and no change")
      }),
      it("stops when the folder is not there", fn() {
        // Arrange
        let root =
          create_package_with("nh-no-folder", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = delete(folder)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "numbers cannot find the folder "
            <> folder
            <> ": make the folder first, with the files of the branch standards-reports when it has them",
          errors: "",
        ))
        |> or_fail_with("Expected exit code 2")
      }),
      it("stops when the package is in no Git repository", fn() {
        // Arrange
        let root =
          create_package_with("nh-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("refuses a history with a line of another report version", fn() {
        // Arrange
        let root =
          create_package_with("nh-version", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            "{\"report\":2,\"commit\":\"abc\",\"rules\":{}}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "numbers cannot read "
            <> folder
            <> "/history.jsonl: line 1 of history.jsonl is report 2, and this tool reads only report 1",
          errors: "",
        ))
        |> or_fail_with("Expected exit code 2 for report 2")
      }),
      it("refuses a history with a line of another shape", fn() {
        // Arrange
        let root =
          create_package_with("nh-shape", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            "{\"report\":1,\"commit\":\"abc\",\"rules\":{}}\n\n{\"report\":1,\"rules\":{}}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "numbers cannot read "
          <> folder
          <> "/history.jsonl: line 3 of history.jsonl has another shape",
        )
        |> or_fail_with("Expected line 3 to be refused")
      }),
      it("writes nothing when the history cannot be read", fn() {
        // Arrange
        let root =
          create_package_with("nh-shape-kept", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = write(folder <> "/history.jsonl", "not json\n")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        is_file(folder <> "/README.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no page")
      }),
      it("marks a commit where the run stops as not measured", fn() {
        // Arrange
        let root =
          create_package_with("nh-stop", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = write(root <> "/src/shop.gleam", "pub fn {")
        commit_all(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/history.jsonl")
        |> should
        |> be_ok
        |> contain_string("\",\"rules\":{}}\n")
        |> or_fail_with("Expected a line with no rule")
      }),
      it("says why a commit was not measured", fn() {
        // Arrange
        let root =
          create_package_with("nh-stop-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = write(root <> "/src/shop.gleam", "pub fn {")
        commit_all(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(" as not measured, because the run stopped: ")
        |> or_fail_with("Expected the reason")
      }),
      it(
        "compares the commit after one that was not measured with the last measured one",
        fn() {
          // Arrange
          let root =
            create_package_with("nh-skip", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #(
                "src/fee.gleam",
                "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
              ),
            ])
          let folder = root <> "-numbers"
          create_empty_directory(folder)
          start_repository(root)
          let _first =
            run_in_vm(
              arguments: ["numbers", folder],
              standards: BaselineStandards(root:),
            )
          let assert Ok(Nil) = write(root <> "/src/shop.gleam", "pub fn {")
          commit_all(root)
          let _broken =
            run_in_vm(
              arguments: ["numbers", folder],
              standards: BaselineStandards(root:),
            )
          let assert Ok(Nil) =
            write(
              root <> "/src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool) -> Int {\n  case open {\n    True -> 1\n    False -> 0\n  }\n}\n",
            )
          commit_all(root)

          // Act
          let _outcome =
            run_in_vm(
              arguments: ["numbers", folder],
              standards: BaselineStandards(root:),
            )

          // Assert
          read(folder <> "/README.md")
          |> should
          |> be_ok
          |> contain_string("` | `Lint.NoNestedCase` 1 to 0 |\n")
          |> or_fail_with("Expected the change from the last measured line")
        },
      ),
      it("shows a commit that was not measured in the last merges", fn() {
        // Arrange
        let root =
          create_package_with("nh-skip-row", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = write(root <> "/src/shop.gleam", "pub fn {")
        commit_all(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("` | Not measured |\n")
        |> or_fail_with("Expected: Not measured")
      }),
      it("reads a line of the job with no date", fn() {
        // Arrange
        let root =
          create_package_with("nh-job-line", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            "{\"report\":1,\"commit\":\"0123456789\",\"rules\":{}}",
          )

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("|  | `0123456` | Not measured |")
        |> or_fail_with("Expected the line of the job")
      }),
      it(
        "starts a new line after a history with no line break at its end",
        fn() {
          // Arrange
          let root =
            create_package_with("nh-break", [
              #("README.md", "# Shop\n"),
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #(
                "src/fee.gleam",
                "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
              ),
            ])
          let folder = root <> "-numbers"
          create_empty_directory(folder)
          start_repository(root)
          let assert Ok(Nil) =
            write(
              folder <> "/history.jsonl",
              "{\"report\":1,\"commit\":\"0123456789\",\"rules\":{}}",
            )

          // Act
          let _outcome =
            run_in_vm(
              arguments: ["numbers", folder],
              standards: BaselineStandards(root:),
            )

          // Assert
          read(folder <> "/history.jsonl")
          |> should
          |> be_ok
          |> contain_string("\"rules\":{}}\n{\"report\":1,")
          |> or_fail_with("Expected a line break between the lines")
        },
      ),
      it("refuses more words than a folder and --branch", fn() {
        // Arrange
        let root =
          create_package_with("nh-words", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder, "extra"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "numbers takes the folder of history.jsonl and README.md, and can take --branch=<name> for the heading of its page, such as numbers ../numbers --branch=main",
          errors: "",
        ))
        |> or_fail_with("Expected the usage")
      }),
      it("keeps only the last 20 merges on the page", fn() {
        // Arrange
        let root =
          create_package_with("nh-twenty", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #(
              "src/fee.gleam",
              "//// The fee.\n\npub fn get_fee() -> Int {\n  1\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            repeat(
              "{\"report\":1,\"commit\":\"0000000000\",\"rules\":{}}\n",
              20,
            ),
          )

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        read(folder <> "/README.md")
        |> map(split(_, "| `0000000` |"))
        |> map(length)
        |> should
        |> be_ok
        |> be_equal(20)
        |> or_fail_with("Expected 19 old rows and the new one")
      }),
      it("writes only the problems of a rule that counts no files", fn() {
        // Arrange
        let root =
          create_package_with("nh-unknown", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: RootedStandards(
              rules: [
                NoNestedCase(max_depth: 1),
                MissingFilesRule(wanted: ["README.md"]),
              ],
              root:,
            ),
          )

        // Assert
        let _outcome = outcome
        read(folder <> "/history.jsonl")
        |> should
        |> be_ok
        |> contain_string("\"Test.Missing\":{\"problems\":0}")
        |> or_fail_with("Expected the problems alone")
      }),
      it("shows no count of files for a rule that counts none", fn() {
        // Arrange
        let root =
          create_package_with("nh-unknown-page", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: RootedStandards(
              rules: [
                NoNestedCase(max_depth: 1),
                MissingFilesRule(wanted: ["README.md"]),
              ],
              root:,
            ),
          )

        // Assert
        let _outcome = outcome
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("| `Test.Missing` | 0 | - | - | - |\n")
        |> or_fail_with("Expected dashes")
      }),
      it("says that a rule of the line before is gone", fn() {
        // Arrange
        let root =
          create_package_with("nh-gone", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            "{\"report\":1,\"commit\":\"0123456789\",\"date\":\"2026-12-15\",\"rules\":{\"Old.Rule\":{\"problems\":2}}}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _outcome = outcome
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("`Old.Rule` gone")
        |> or_fail_with("Expected Old.Rule gone")
      }),
      it("says that a rule that the line before did not have is new", fn() {
        // Arrange
        let root =
          create_package_with("nh-new", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) =
          write(
            folder <> "/history.jsonl",
            "{\"report\":1,\"commit\":\"0123456789\",\"date\":\"2026-12-15\",\"rules\":{\"Old.Rule\":{\"problems\":2}}}\n",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _outcome = outcome
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("`Lint.NoNestedCase` new")
        |> or_fail_with("Expected Lint.NoNestedCase new")
      }),
      it("says no change when no rule changed its count", fn() {
        // Arrange
        let root =
          create_package_with("nh-same", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let _first =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )
        run_git(root, [
          "commit",
          "--quiet",
          "--allow-empty",
          "--message",
          "Same",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _outcome = outcome
        read(folder <> "/README.md")
        |> should
        |> be_ok
        |> contain_string("` | No change |\n")
        |> or_fail_with("Expected: No change")
      }),
      it(
        "names the last measured commit with no date when its line has none",
        fn() {
          // Arrange
          let root =
            create_package_with("nh-no-date", [
              #("README.md", "# Shop\n"),
              #("src/shop.gleam", "pub fn {"),
            ])
          let folder = root <> "-numbers"
          create_empty_directory(folder)
          start_repository(root)
          let assert Ok(Nil) =
            write(
              folder <> "/history.jsonl",
              "{\"report\":1,\"commit\":\"0123456789\",\"rules\":{\"Lint.NoNestedCase\":{\"problems\":1,\"clean\":1,\"whole\":2,\"of\":\"files\",\"percent\":\"50.0\"}}}\n",
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["numbers", folder],
              standards: BaselineStandards(root:),
            )

          // Assert
          let _outcome = outcome
          read(folder <> "/README.md")
          |> should
          |> be_ok
          |> contain_string(
            "Commit `0123456`. A job writes this page after each merge.\n",
          )
          |> or_fail_with("Expected the commit with no date")
        },
      ),
      it("stops when it cannot read the history", fn() {
        // Arrange
        let root =
          create_package_with("nh-unreadable", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = write(folder <> "/history.jsonl", "")
        let assert Ok(Nil) =
          set_permissions_octal(folder <> "/history.jsonl", 0o000)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _restored = set_permissions_octal(folder <> "/history.jsonl", 0o644)
        outcome.output
        |> should
        |> contain_string(
          "numbers cannot read " <> folder <> "/history.jsonl: ",
        )
        |> or_fail_with("Expected the history to be unreadable")
      }),
      it("writes no line when it cannot write the page", fn() {
        // Arrange
        let root =
          create_package_with("nh-unwritable", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = create_directory_all(folder <> "/README.md")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _outcome = outcome
        is_file(folder <> "/history.jsonl")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no history")
      }),
      it("says that it cannot write the page", fn() {
        // Arrange
        let root =
          create_package_with("nh-unwritable-text", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)
        let assert Ok(Nil) = create_directory_all(folder <> "/README.md")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("numbers cannot write " <> folder <> "/README.md: ")
        |> or_fail_with("Expected the page to be unwritable")
      }),
      it("leaves out a rule that a reader checks", fn() {
        // Arrange
        let root =
          create_package_with("nh-reader", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        let folder = root <> "-numbers"
        create_empty_directory(folder)
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["numbers", folder],
            standards: CommitChecklistStandards(root:),
          )

        // Assert
        read(folder <> "/history.jsonl")
        |> map(get_counted_rule_names)
        |> should
        |> be_ok
        |> be_equal(#(True, False))
        |> or_fail_with(
          "Expected the counted rules without the rule of the reader",
        )
      }),
    ]),
  ])
}

/// The page with the date and the hashes of the run of the guide, so
/// that it is the same on each run.
fn format_fixed_page(
  page: String,
  first first: String,
  second second: String,
) -> String {
  page
  |> replace(get_commit_date(page, commit: second), "2026-12-16")
  |> replace(first, "1b1bb78")
  |> replace(second, "c96870d")
}

/// The first row of the table of the last merges, or nothing.
fn get_first_row(text: String) -> String {
  case split_once(text, "| --- | --- | --- |\n") {
    Ok(#(_table, rows)) -> split(rows, "\n") |> first |> unwrap("")
    Error(Nil) -> ""
  }
}

/// Whether the history names a counted rule, and the rule of the reader.
fn get_counted_rule_names(text: String) -> #(Bool, Bool) {
  #(
    contains(text, "\"Lint.NoNestedCase\""),
    contains(text, "Docs.CommentsAreTrue"),
  )
}

/// The date after the heading of the commit in the page, or nothing.
fn get_commit_date(page: String, commit commit: String) -> String {
  case split_once(page, "Commit `" <> commit <> "`, ") {
    Ok(#(_heading, rest)) -> slice(rest, 0, 10)
    Error(Nil) -> ""
  }
}
