//// The word `changed`: a run on the files of the package that differ from
//// the commit where the branch began on the base branch. Each test makes
//// a Git repository, changes it as a person does, and names the files
//// that the run checks. The rule reports line 1 of each file it reads, so
//// the output names each checked file.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  type Printed, type TestRule, BaselineStandards, ExcludedLineRule,
  InitStandards, LineOneTextRule, LineRule, NoTextError,
  PlainDocumentedStandards, Printed, RootedStandards, ScopedStandards,
  TestedModule, run_in_vm, run_in_vm_at, run_in_vm_with,
}
import fixtures/git_branches.{commit_all, run_git, start_branch}
import fixtures/init_folders.{get_command_arguments, save_nested}

import fixtures/projects.{
  create_package_toml, create_package_with, create_program_folder,
  create_project_folder, start_empty_repository, start_repository,
}
import gleam/list.{append, filter, map, unique}
import gleam/string.{contains, replace, split, trim}
import simplifile.{delete, is_directory, is_file, write}

const cart_source = "pub fn get_count() -> Int {\n  1\n}\n"

const price_source = "pub fn get_price() -> Int {\n  2\n}\n"

const tax_source = "pub fn get_tax() -> Int {\n  3\n}\n"

const text_error_source =
  "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n"

pub fn tests() -> TestSuite {
  describe("changed", [
    it("checks a file with a change that is not staged", fn() {
      // Arrange
      let root = create_branch_package("ch-unstaged")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected only the unstaged file")
    }),
    it(
      "checks a changed file when the run starts in the folder of the package",
      fn() {
        // Arrange
        let root = create_branch_package("ch-here")
        save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")

        // Act
        let outcome = run_changed_here(root, paths: [])

        // Assert
        get_checked_files(outcome.output, root)
        |> should
        |> be_equal(["src/shop/cart.gleam"])
        |> or_fail_with("Expected the changed file from the root .")
      },
    ),
    it("checks a changed module with the file that init writes", fn() {
      // Arrange
      let root = create_branch_package("ch-init")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: get_command_arguments("changed"),
          standards: InitStandards(rules: [LineRule(line: 1)]),
        )

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected the changed file with the file of init")
    }),
    it(
      "checks a change on the base branch when the run starts in the folder of the package",
      fn() {
        // Arrange
        let root = create_main_package("ch-here-main")
        save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")

        // Act
        let outcome = run_changed_here(root, paths: [])

        // Assert
        get_checked_files(outcome.output, root)
        |> should
        |> be_equal(["src/shop/price.gleam"])
        |> or_fail_with("Expected the uncommitted file of main from the root .")
      },
    ),
    it(
      "leaves out a changed file outside the paths when the run starts in the folder of the package",
      fn() {
        // Arrange
        let root = create_branch_package("ch-here-scope")
        save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
        save_nested(root <> "/fixtures/old.gleam", tax_source)

        // Act
        let outcome = run_changed_here(root, paths: ["src"])

        // Assert
        get_checked_files(outcome.output, root)
        |> should
        |> be_equal(["src/shop/cart.gleam"])
        |> or_fail_with("Expected only the file under src from the root .")
      },
    ),
    it(
      "checks each changed file when the path of the standards is the folder of the package",
      fn() {
        // Arrange
        let root = create_branch_package("ch-here-dot")
        save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
        save_nested(root <> "/fixtures/old.gleam", tax_source)

        // Act
        let outcome = run_changed_here(root, paths: ["."])

        // Assert
        get_checked_files(outcome.output, root)
        |> should
        |> be_equal(["fixtures/old.gleam", "src/shop/cart.gleam"])
        |> or_fail_with("Expected both changed files with the path .")
      },
    ),
    it("leaves out a changed file outside the paths of the standards", fn() {
      // Arrange
      let root = create_branch_package("ch-scope")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(root <> "/fixtures/old.gleam", tax_source)

      // Act
      let outcome =
        run_in_vm(
          arguments: get_command_arguments("changed"),
          standards: ScopedStandards(
            rules: [LineRule(line: 1)],
            root:,
            paths: ["src"],
            exclude: [],
          ),
        )

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected only the file under src")
    }),
    it("leaves out a changed file that the run excludes", fn() {
      // Arrange
      let root = create_branch_package("ch-excluded")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")

      // Act
      let outcome =
        run_in_vm(
          arguments: get_command_arguments("changed"),
          standards: ScopedStandards(
            rules: [LineRule(line: 1)],
            root:,
            paths: [],
            exclude: ["src/shop/price.gleam"],
          ),
        )

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected the excluded file to stay out")
    }),
    it("leaves out a changed file that the rule excludes", fn() {
      // Arrange
      let root = create_branch_package("ch-rule-excluded")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")

      // Act
      let outcome =
        run_in_vm(
          arguments: get_command_arguments("changed"),
          standards: RootedStandards(
            rules: [ExcludedLineRule(exclude: ["src/shop/price.gleam"])],
            root:,
          ),
        )

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected no problem in the file that the rule excludes")
    }),
    it("leaves out a changed file of a path that leaves the package", fn() {
      // Arrange
      let repository = "build/test-cli-ch-shared"
      create_project_folder(repository)
      let root = repository <> "/packages/shop"
      save_package(root)
      save_nested(repository <> "/packages/shared/src/rate.gleam", tax_source)
      start_repository(repository)
      start_branch(repository, "feature")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(
        repository <> "/packages/shared/src/rate.gleam",
        tax_source <> "\n",
      )

      // Act
      let outcome =
        run_in_vm(
          arguments: get_command_arguments("changed"),
          standards: ScopedStandards(
            rules: [LineRule(line: 1)],
            root:,
            paths: ["src", "../shared/src"],
            exclude: [],
          ),
        )

      // Assert
      #(outcome.exit_code, get_checked_files(outcome.output, root))
      |> should
      |> be_equal(#(1, ["src/shop/cart.gleam"]))
      |> or_fail_with("Expected only the file of this package")
    }),
    it("checks a file with a staged change", fn() {
      // Arrange
      let root = create_branch_package("ch-staged")
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")
      run_git(root, ["add", "src/shop/price.gleam"])

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/price.gleam"])
      |> or_fail_with("Expected only the staged file")
    }),
    it("checks the files that the branch committed", fn() {
      // Arrange
      let root = create_branch_package("ch-committed")
      save_nested(root <> "/src/shop/tax.gleam", tax_source <> "\n")
      commit_all(root)

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/tax.gleam"])
      |> or_fail_with("Expected the committed file of the branch")
    }),
    it("checks a new file that Git does not track yet", fn() {
      // Arrange
      let root = create_branch_package("ch-new")
      save_nested(root <> "/src/shop/fee.gleam", tax_source)

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/fee.gleam"])
      |> or_fail_with("Expected the new file")
    }),
    it("leaves out a new file that Git ignores", fn() {
      // Arrange
      let root = create_branch_package("ch-ignored")
      save_nested(root <> "/.gitignore", "src/shop/local.gleam\n")
      save_nested(root <> "/src/shop/local.gleam", tax_source)
      commit_all(root)

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal([])
      |> or_fail_with("Expected no file, because Git ignores the new one")
    }),
    it("leaves out a deleted file", fn() {
      // Arrange
      let root = create_branch_package("ch-deleted")
      let _ = delete(root <> "/src/shop/tax.gleam")
      run_git(root, ["rm", "--quiet", "--cached", "src/shop/price.gleam"])
      let _ = delete(root <> "/src/shop/price.gleam")

      // Act
      let outcome = run_changed(root)

      // Assert
      #(outcome.exit_code, get_checked_files(outcome.output, root))
      |> should
      |> be_equal(#(0, []))
      |> or_fail_with("Expected no file and no error for deleted files")
    }),
    it("checks a moved file at its new path", fn() {
      // Arrange
      let root = create_branch_package("ch-moved")
      run_git(root, ["mv", "src/shop/tax.gleam", "src/shop/duty.gleam"])

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/duty.gleam"])
      |> or_fail_with("Expected the new path of the moved file")
    }),
    it("checks a path with a space and a bracket", fn() {
      // Arrange
      let root = create_branch_package("ch-space")
      save_nested(root <> "/src/shop/[old] cart.gleam", cart_source)
      commit_all(root)

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/[old] cart.gleam"])
      |> or_fail_with("Expected the path with a space and a bracket")
    }),
    it("checks a package in a folder of the repository", fn() {
      // Arrange
      let repository = "build/test-cli-ch-folder"
      create_project_folder(repository)
      save_nested(repository <> "/README.md", "# Shops\n")
      let root = repository <> "/packages/shop"
      save_package(root)
      let other = repository <> "/packages/other"
      save_package(other)
      start_repository(repository)
      start_branch(repository, "feature")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(other <> "/src/shop/cart.gleam", cart_source <> "\n")
      save_nested(repository <> "/README.md", "# All shops\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected only the file of this package")
    }),
    it("leaves out a change that the base branch made after the start", fn() {
      // Arrange
      let root = create_branch_package("ch-base-later")
      run_git(root, ["checkout", "--quiet", "main"])
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "feature"])
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected only the change of this branch")
    }),
    it("leaves out the changes of the base branch after a merge of it", fn() {
      // Arrange
      let root = create_branch_package("ch-merged")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "main"])
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "feature"])
      run_git(root, ["merge", "--quiet", "--no-edit", "main"])

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam"])
      |> or_fail_with("Expected the merge to leave out the files of main")
    }),
    it("compares with the start of the branch on a detached HEAD", fn() {
      // Arrange
      let root = create_branch_package("ch-detached")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      commit_all(root)
      run_git(root, ["checkout", "--quiet", "--detach"])
      save_nested(root <> "/src/shop/tax.gleam", tax_source <> "\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/cart.gleam", "src/shop/tax.gleam"])
      |> or_fail_with("Expected the commit and the change after the detach")
    }),
    it("checks the uncommitted changes on the base branch", fn() {
      // Arrange
      let root = create_main_package("ch-on-main")
      save_nested(root <> "/src/shop/price.gleam", price_source <> "\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["src/shop/price.gleam"])
      |> or_fail_with("Expected the uncommitted change on main")
    }),
    it("checks each file of a repository with no commit", fn() {
      // Arrange
      let root = create_files("ch-no-commit")
      start_empty_repository(root, branch: "main")
      run_git(root, ["add", "src/shop/cart.gleam"])
      save_nested(root <> "/src/shop/fee.gleam", tax_source)

      // Act
      let outcome = run_changed(root)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal([
        "src/shop/cart.gleam", "src/shop/fee.gleam", "src/shop/price.gleam",
        "src/shop/tax.gleam",
      ])
      |> or_fail_with("Expected each file that Git knows or would add")
    }),
    it("passes with no problem when no file changed", fn() {
      // Arrange
      let root = create_branch_package("ch-nothing")

      // Act
      let outcome = run_changed(root)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(exit_code: 0, output: "No problems.", errors: ""))
      |> or_fail_with("Expected a clean run")
    }),
    it("gives the same output as a run with the path", fn() {
      // Arrange
      let root = create_branch_package("ch-same")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")
      let standards = RootedStandards(rules: [LineRule(line: 1)], root:)
      let given = run_in_vm(arguments: ["src/shop/cart.gleam"], standards:)

      // Act
      let outcome = run_changed(root)

      // Assert
      outcome
      |> should
      |> be_equal(given)
      |> or_fail_with("Expected the output of a run with the changed path")
    }),
    it("checks a changed text that a rule reads", fn() {
      // Arrange
      let root = create_branch_package("ch-text")
      save_nested(root <> "/gleam.toml", "name = \"shop\"\n\n")
      let standards =
        RootedStandards(
          rules: [LineRule(line: 1), LineOneTextRule(paths: ["gleam.toml"])],
          root:,
        )

      // Act
      let outcome = run_in_vm(arguments: ["changed"], standards:)

      // Assert
      get_checked_files(outcome.output, root)
      |> should
      |> be_equal(["gleam.toml"])
      |> or_fail_with("Expected the changed gleam.toml that the rule reads")
    }),
    it("leaves out a changed text that no rule reads", fn() {
      // Arrange
      let root = create_branch_package("ch-other-text")
      save_nested(root <> "/README.md", "# Shop\n\nMore.\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(exit_code: 0, output: "No problems.", errors: ""))
      |> or_fail_with("Expected no diagnostic for a text that no rule reads")
    }),
    it(
      "reports a problem of a rule that reads types only in a changed file",
      fn() {
        // Arrange
        let root = create_files("ch-types")
        save_nested(root <> "/src/shop/tax.gleam", text_error_source)
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/src/shop/cart.gleam", text_error_source)

        // Act
        let outcome = run_changed_with(root, [NoTextError])

        // Assert
        #(outcome.exit_code, get_checked_files(outcome.output, root))
        |> should
        |> be_equal(#(1, ["src/shop/cart.gleam"]))
        |> or_fail_with("Expected the problem of the changed file only")
      },
    ),
    it("reads the types of the files that did not change", fn() {
      // Arrange
      let root = create_files("ch-types-alias")
      save_nested(
        root <> "/src/shop/tax.gleam",
        "pub type Message =\n  String\n",
      )
      start_repository(root)
      start_branch(root, "feature")
      save_nested(
        root <> "/src/shop/cart.gleam",
        "import shop/tax\n\npub fn charge() -> Result(Int, tax.Message) {\n  Ok(1)\n}\n",
      )

      // Act
      let outcome = run_changed_with(root, [NoTextError])

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          root
            <> "/src/shop/cart.gleam:3:1: [Api.NoTextError] charge returns a Result with a String error",
        ),
      )
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with("Expected the alias of the unchanged file to count")
    }),
    it("stops with exit code 2 outside Git", fn() {
      // Arrange
      let root = create_files("ch-no-git")

      // Act
      let outcome = run_changed(root)

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "and Git ended with the exit code 128"),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("shows the words of Git when Git refuses the repository", fn() {
      // Arrange
      let root = create_files("ch-broken-head")
      start_repository(root)
      let assert Ok(Nil) = write(root <> "/.git/HEAD", "not a reference\n")

      // Act
      let outcome = run_changed(root)

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "needs the Git repository of "
            <> root
            <> ", and Git ended with the exit code 128: fatal:",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected exit code 2 and the words of Git")
    }),
    it("says that git is not on the PATH", fn() {
      // Arrange
      let root = create_files("ch-no-git-program")
      let programs = create_program_folder(root)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: get_command_arguments("changed"),
          standards: RootedStandards(rules: [LineRule(line: 1)], root:),
          environment: [#("PATH", programs)],
        )

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "needs Git, and git is not on the PATH: "),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected exit code 2 and the missing program")
    }),
    it("stops with exit code 2 when there is no base branch", fn() {
      // Arrange
      let root = create_branch_package("ch-no-base")
      run_git(root, ["branch", "--quiet", "--delete", "--force", "main"])

      // Act
      let outcome = run_changed(root)

      // Assert
      #(outcome.exit_code, contains(outcome.output, "finds no branch main"))
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected exit code 2 and the missing branch")
    }),
    it("compares with the branch of --base in a repository with no main", fn() {
      // Arrange
      let root = create_main_package("ch-base")
      run_git(root, ["branch", "--quiet", "-m", "release/1.0"])
      start_branch(root, "feature")
      save_nested(root <> "/src/shop/cart.gleam", cart_source <> "\n")

      // Act
      let outcome =
        run_in_vm(
          arguments: append(get_command_arguments("changed"), [
            "--base=release/1.0",
          ]),
          standards: RootedStandards(rules: [LineRule(line: 1)], root:),
        )

      // Assert
      #(outcome.exit_code, get_checked_files(outcome.output, root))
      |> should
      |> be_equal(#(1, ["src/shop/cart.gleam"]))
      |> or_fail_with(
        "Expected only the changed file, compared with release/1.0",
      )
    }),
    it("stops with exit code 2 when Git cannot read its index", fn() {
      // Arrange
      let root = create_branch_package("ch-broken-index")
      let _ = write(to: root <> "/.git/index", contents: "broken")

      // Act
      let outcome = run_changed(root)

      // Assert
      #(
        outcome.exit_code,
        contains(outcome.output, "changed cannot read the changed files"),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected exit code 2 and what Git said")
    }),
    it(
      "gives a rule of all files each file, and reports only in a changed file",
      fn() {
        // Arrange
        let root = create_files("ch-all-files")
        save_nested(root <> "/test/shop/cart_test.gleam", cart_source)
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/src/shop/cart.gleam", price_source)
        save_nested(root <> "/src/shop/fee.gleam", tax_source)

        // Act
        let outcome = run_changed_with(root, [TestedModule])

        // Assert
        get_rule_files(outcome.output, rule: "Team.TestedModule", root:)
        |> should
        |> be_equal(["src/shop/fee.gleam"])
        |> or_fail_with(
          "Expected the unchanged test of cart to count, and only the changed module with no test to be reported",
        )
      },
    ),
    it("runs only the rule of --only", fn() {
      // Arrange
      let root = create_branch_package("ch-only")
      save_nested(root <> "/src/shop/cart.gleam", price_source)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["changed", "--only=Test.Line"],
          standards: RootedStandards(
            rules: [LineRule(line: 1), TestedModule],
            root:,
          ),
        )

      // Assert
      #(
        get_rule_files(outcome.output, rule: "Test.Line", root:),
        get_rule_files(outcome.output, rule: "Team.TestedModule", root:),
        contains(outcome.output, "Not run: Team.TestedModule."),
      )
      |> should
      |> be_equal(#(["src/shop/cart.gleam"], [], True))
      |> or_fail_with(
        "Expected only Test.Line, in the changed file, and Team.TestedModule named as not run",
      )
    }),
    it("writes no STANDARDS.md and no AGENTS.md, which a full run writes", fn() {
      // Arrange
      let root = create_branch_package("ch-no-documents")
      save_nested(root <> "/src/shop/cart.gleam", price_source)

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["changed"],
          standards: PlainDocumentedStandards(root:),
        )

      // Assert
      #(is_file(root <> "/STANDARDS.md"), is_file(root <> "/AGENTS.md"))
      |> should
      |> be_equal(#(Ok(False), Ok(False)))
      |> or_fail_with("Expected changed to write no file of the standards")
    }),
    it("writes no baseline, which a full run writes", fn() {
      // Arrange: each module has its doc, so the standards find no problem,
      // and a full run would write standards_baseline/rules.jsonl
      let root = create_files("ch-no-baseline")
      save_nested(
        root <> "/src/shop/cart.gleam",
        "//// The count.\n\n" <> cart_source,
      )
      save_nested(
        root <> "/src/shop/price.gleam",
        "//// The price.\n\n" <> price_source,
      )
      save_nested(
        root <> "/src/shop/tax.gleam",
        "//// The tax.\n\n" <> tax_source,
      )
      start_repository(root)
      start_branch(root, "feature")
      save_nested(
        root <> "/src/shop/cart.gleam",
        "//// The count.\n\n" <> price_source,
      )

      // Act
      let _outcome =
        run_in_vm(arguments: ["changed"], standards: BaselineStandards(root:))

      // Assert
      is_directory(root <> "/standards_baseline")
      |> should
      |> be_equal(Ok(False))
      |> or_fail_with("Expected changed to write no baseline")
    }),
    it("refuses a path, and says what to run in its place", fn() {
      // Arrange
      let root = create_branch_package("ch-path")

      // Act
      let outcome =
        run_in_vm(
          arguments: ["changed", "src/shop/cart.gleam"],
          standards: RootedStandards(rules: [LineRule(line: 1)], root:),
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "changed asks Git which files differ from the base branch, so it takes no path",
      )
      |> or_fail_with("Expected the refusal of a path")
    }),
    it("refuses a flag of the Git hooks", fn() {
      // Arrange
      let root = create_branch_package("ch-hook-flag")

      // Act
      let outcome =
        run_in_vm(
          arguments: ["changed", "--save-result=build/result.txt"],
          standards: RootedStandards(rules: [LineRule(line: 1)], root:),
        )

      // Assert
      #(outcome.exit_code, contains(outcome.output, "changed takes no"))
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the refusal of --save-result")
    }),
  ])
}

/// The package `shop` with three modules, outside Git.
fn create_files(name: String) -> String {
  let root = create_package_with(name, [])
  save_package(root)
  root
}

fn save_package(root: String) -> Nil {
  create_package_toml(root, name: "shop")
  save_nested(root <> "/src/shop/cart.gleam", cart_source)
  save_nested(root <> "/src/shop/price.gleam", price_source)
  save_nested(root <> "/src/shop/tax.gleam", tax_source)
}

/// The package with one commit on main.
fn create_main_package(name: String) -> String {
  let root = create_files(name)
  start_repository(root)
  root
}

/// The package on the branch `feature`, which starts at the commit of main.
fn create_branch_package(name: String) -> String {
  let root = create_main_package(name)
  start_branch(root, "feature")
  root
}

/// Runs `changed` in the folder of the package with the root `.`, as the
/// file that `init` writes does.
fn run_changed_here(root: String, paths paths: List(String)) -> Printed {
  run_in_vm_at(
    folder: root,
    arguments: get_command_arguments("changed"),
    standards: ScopedStandards(
      rules: [LineRule(line: 1)],
      root: ".",
      paths:,
      exclude: [],
    ),
  )
}

/// Runs the command of test/snippets/commands/changed.sh, which the guide
/// shows.
fn run_changed_with(root: String, rules: List(TestRule)) -> Printed {
  run_in_vm(
    arguments: get_command_arguments("changed"),
    standards: RootedStandards(rules:, root:),
  )
}

fn run_changed(root: String) -> Printed {
  run_in_vm(
    arguments: get_command_arguments("changed"),
    standards: RootedStandards(rules: [LineRule(line: 1)], root:),
  )
}

/// The paths of the lines of the output that name a place, as
/// `src/shop/cart.gleam:1:1`, each once, from the root of the package.
fn get_checked_files(output: String, root: String) -> List(String) {
  split(output, "\n")
  |> filter(contains(_, ":1:"))
  |> map(get_path(_, root))
  |> unique
}

/// The paths of the places of one rule in the output, each once, from the
/// root of the package.
fn get_rule_files(
  output: String,
  rule rule: String,
  root root: String,
) -> List(String) {
  split(output, "\n")
  |> filter(contains(_, "[" <> rule <> "]"))
  |> map(fn(line) {
    let assert [path, ..] = split(trim(line), ":")
    replace(path, root <> "/", "")
  })
  |> unique
}

/// The path of the place from the root of the package: the output names
/// it from the folder of the command.
fn get_path(line: String, root: String) -> String {
  let assert [path, ..] = split(trim(line), ":1:")
  replace(path, root <> "/", "")
}
