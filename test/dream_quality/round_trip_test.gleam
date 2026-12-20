//// The round trip of a run through `--save-result` and `report`: each
//// state of the baseline and of the document comes back the same.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  BaselineStandards, ChangedPackageStandards, CommitChecklistStandards,
  DocumentedStandards, EveryModuleAllFiles, ExceptedStandards, MessageStandards,
  MissingFilesRule, NoNestedCase, RootedStandards, SecretStandards, WarnLineRule,
  run_in_vm, run_in_vm_with,
}
import fixtures/git_branches.{commit_all, start_branch}
import fixtures/init_folders.{save_nested}
import fixtures/package_cases.{create_shop_package}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{create_package_with, start_repository}
import gleam/string.{contains, replace, starts_with}
import simplifile.{delete, write}
import snippets/rules/secret_files.{get_secret_paths}

pub fn tests() -> TestSuite {
  describe("the round trip of a saved run", [
    it("keeps an old line of the baseline", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-main-old", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      save_nested(
        root <> "/src/shop.gleam",
        "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
      )
      start_repository(root)
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a gone item and the old lines that this branch caused", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-renamed", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      start_branch(root, "feature")
      save_nested(
        root <> "/src/shop.gleam",
        "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 5\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
      )
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a gone file", fn() {
      // Arrange
      let root =
        create_package_with("rt-bl-gone-file", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = delete(root <> "/src/shop.gleam")
      save_nested(
        root <> "/src/cart.gleam",
        "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
      )
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps conflict signs that this branch caused", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-conflict", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      start_branch(root, "feature")
      save_nested(
        root <> "/standards_baseline/src/shop.gleam.jsonl",
        "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n>>>>>>> theirs\n",
      )
      commit_all(root)
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps conflict signs from the start of the branch", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-conflict-before", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      save_nested(
        root <> "/standards_baseline/src/shop.gleam.jsonl",
        "<<<<<<< ours\n{\"in\":\"fn get_price\",\"rule\":\"Lint.NoNestedCase\",\"code\":\"case member {\"}\n=======\n>>>>>>> theirs\n",
      )
      start_repository(root)
      start_branch(root, "feature")
      save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")
      commit_all(root)
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a baseline that the run did not change", fn() {
      // Arrange
      let root =
        create_package_with("rt-mv-changed", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      save_nested(
        root <> "/src/shop.gleam",
        "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 5\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
      )
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a baseline that is out of date", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-rules-file", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      start_branch(root, "feature")
      save_nested(root <> "/standards_baseline/rules.jsonl", "")
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a baseline that it did not compare", fn() {
      // Arrange
      let root =
        create_package_with("rt-mv-no-git", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      save_nested(
        root <> "/src/shop.gleam",
        "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
      )
      let saved =
        run_in_vm_with(
          arguments: ["--reporter=sarif"],
          standards: BaselineStandards(root:),
          environment: [
            #("GIT_CEILING_DIRECTORIES", get_current_directory() <> "/build"),
          ],
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a baseline that it could not read", fn() {
      // Arrange
      let root =
        create_package_with("rt-bl-broken", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      save_nested(
        root <> "/standards_baseline/src/shop.gleam.jsonl",
        "{\"in\":\"fn get_price\"}\n",
      )
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a baseline that the run wrote", fn() {
      // Arrange
      let root =
        create_package_with("rt-mv-name", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
        ])
      let _ =
        run_in_vm(
          arguments: ["baseline", "record", "Lint.NoNestedCase"],
          standards: BaselineStandards(root:),
        )
      let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
      start_repository(root)
      save_nested(
        root <> "/src/shop.gleam",
        "//// The prices of the shop.\n\npub fn get_cost(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
      )
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: BaselineStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: BaselineStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a document that is out of date", fn() {
      // Arrange
      let root =
        create_package_with("rt-ck-document-told", [
          #(
            "src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n",
          ),
          #("README.md", "# Shop\n"),
          #(
            "test/shop_test.gleam",
            "//// The tests of the shop.\n\npub fn main() -> Nil {\n  Nil\n}\n",
          ),
        ])
      start_repository(root)
      start_branch(root, "feature")
      save_nested(root <> "/README.md", "# Shops\n")
      let saved =
        run_in_vm(
          arguments: ["check", "--reporter=sarif"],
          standards: DocumentedStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: DocumentedStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it(
      "keeps the paths that a rule of the repository asks Git about, and a rule that asks about none",
      fn() {
        // Arrange
        let root =
          create_package_with("rt-repository", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
            ),
            #(".env", "KEY=1\n"),
          ])
        start_repository(root)
        let standards = SecretStandards(root:, paths: get_secret_paths())
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let assert True = contains(saved.output, "\"repositoryPaths\"")
        let assert True = contains(saved.output, "\"repository\"")
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(saved.output)
        |> or_fail_with("Expected the SARIF log of the run that saved it")
      },
    ),
    it("keeps the kinds of message that each rule reads", fn() {
      // Arrange
      let root =
        create_package_with("rt-kinds", [
          #("README.md", "# Shop\n"),
          #(
            "src/shop.gleam",
            "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
          ),
        ])
      start_repository(root)
      start_branch(root, "feature")
      commit_all(root)
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: MessageStandards(root:),
        )
      let assert True = contains(saved.output, "\"merge_commit\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: MessageStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps the steps of a rule that a reader checks", fn() {
      // Arrange
      let root =
        create_package_with("rt-reader", [
          #("README.md", "# Shop\n"),
          #(
            "src/shop.gleam",
            "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
          ),
        ])
      start_repository(root)
      let saved =
        run_in_vm(
          arguments: ["--reporter=sarif"],
          standards: CommitChecklistStandards(root:),
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["report", file, "--reporter=sarif"],
          standards: CommitChecklistStandards(root:),
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps an exception and its reason", fn() {
      // Arrange
      let root =
        create_package_with("rt-exception", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
          #("src/clean.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let standards =
        ExceptedStandards(
          rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
          root:,
          exceptions: [
            #(NoNestedCase(max_depth: 1), "src/shop.gleam"),
            #(WarnLineRule(line: 1), "src/shop.gleam"),
          ],
        )
      let saved =
        run_in_vm(arguments: ["--exceptions", "--reporter=sarif"], standards:)
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps the rules that --only turned off", fn() {
      // Arrange
      let root =
        create_package_with("rt-only", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
          #("src/clean.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(
          rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
          root:,
        )
      let saved =
        run_in_vm(
          arguments: ["--only=Lint.NoNestedCase", "--reporter=sarif"],
          standards:,
        )
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps a rule that reads all files at once", fn() {
      // Arrange
      let root =
        create_package_with("rt-all-files", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
          #("src/clean.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [EveryModuleAllFiles], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("keeps the changes that the team made to the rules of a package", fn() {
      // Arrange
      let root = create_shop_package("rt-changed")
      let standards = ChangedPackageStandards(root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("refuses a log with a kind of message that it does not know", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-kind", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
        ])
      start_repository(root)
      start_branch(root, "feature")
      commit_all(root)
      let standards = MessageStandards(root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"merge_commit\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(
          file,
          replace(saved.output, "\"merge_commit\"", "\"octopus_commit\""),
        )

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it("refuses a log with a span of three numbers", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-span", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
        ])
      let standards =
        ExceptedStandards(
          rules: [NoNestedCase(max_depth: 1)],
          root:,
          exceptions: [#(NoNestedCase(max_depth: 1), "src/shop.gleam")],
        )
      let saved =
        run_in_vm(arguments: ["--exceptions", "--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"span\":[")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(file, replace(saved.output, "\"span\":[", "\"span\":[0,"))

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it("refuses a log with a severity that it does not know", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-severity", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
        ])
      let standards =
        ExceptedStandards(
          rules: [NoNestedCase(max_depth: 1)],
          root:,
          exceptions: [#(NoNestedCase(max_depth: 1), "src/shop.gleam")],
        )
      let saved =
        run_in_vm(arguments: ["--exceptions", "--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"severity\":\"error\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(
          file,
          replace(
            saved.output,
            "\"severity\":\"error\"",
            "\"severity\":\"fatal\"",
          ),
        )

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it("refuses a log with a state of a file that it does not know", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-state", [
          #("README.md", "# Shop\n"),
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
        ])
      start_repository(root)
      let standards = BaselineStandards(root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"state\":\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(file, replace(saved.output, "\"state\":\"", "\"state\":\"lost_"))

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it("keeps a problem about a whole file", fn() {
      // Arrange
      let root =
        create_package_with("rt-whole-file", [
          #("src/shop.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [MissingFilesRule(wanted: ["NOTES.md"])], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("refuses a log with a path that has a broken escape", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-escape", [
          #(
            "src/a b.gleam",
            "pub fn get(a: Int) -> Int {\n  case a {\n    1 -> case a {\n      _ -> 1\n    }\n    _ -> 2\n  }\n}\n",
          ),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "a%20b.gleam")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(file, replace(saved.output, "a%20b.gleam", "a%2xb.gleam"))

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it("keeps a stop that names no file", fn() {
      // Arrange
      let root =
        create_package_with("rt-no-rule", [
          #("src/shop.gleam", "pub fn get_one() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "No rule that checks the code")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) = write(file, saved.output)

      // Act
      let outcome =
        run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(saved.output)
      |> or_fail_with("Expected the SARIF log of the run that saved it")
    }),
    it("refuses a log with a path outside its package folder", fn() {
      // Arrange
      let root =
        create_package_with("rt-outside-folder", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> Int {\n  case a {\n    1 -> case a {\n      _ -> 1\n    }\n    _ -> 2\n  }\n}\n",
          ),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"packageFolder\":\"\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(
          file,
          replace(
            saved.output,
            "\"packageFolder\":\"\"",
            "\"packageFolder\":\"elsewhere/\"",
          ),
        )

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
    it(
      "keeps the numbers of the start of a branch for a rule that counts no files",
      fn() {
        // Arrange
        let root =
          create_package_with("rt-start-unknown", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
          ])
        start_repository(root)
        start_branch(root, "feature")
        let assert Ok(Nil) = write(root <> "/NOTES.md", "Notes\n")
        let standards =
          RootedStandards(
            rules: [
              NoNestedCase(max_depth: 1),
              MissingFilesRule(wanted: ["NOTES.md", "TODO.md"]),
            ],
            root:,
          )
        let saved =
          run_in_vm(arguments: ["check", "--reporter=sarif"], standards:)
        let assert True = contains(saved.output, "\"start\":{\"numbers\"")
        let assert True = starts_with(saved.output, "{")
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(saved.output)
        |> or_fail_with("Expected the SARIF log of the run that saved it")
      },
    ),
    it("refuses a log with an input that it does not know", fn() {
      // Arrange
      let root =
        create_package_with("rt-bad-input", [
          #(
            "src/shop.gleam",
            "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"x\"\n    }\n    _ -> \"e\"\n  }\n}\n",
          ),
        ])
      let standards =
        RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
      let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
      let assert True = contains(saved.output, "\"input\":\"each_file\"")
      let assert True = starts_with(saved.output, "{")
      let file = root <> "-run.sarif"
      let assert Ok(Nil) =
        write(
          file,
          replace(
            saved.output,
            "\"input\":\"each_file\"",
            "\"input\":\"some_files\"",
          ),
        )

      // Act
      let outcome = run_in_vm(arguments: ["report", file], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("a part of it has another shape")
      |> or_fail_with("Expected the changed log to be refused")
    }),
  ])
}
