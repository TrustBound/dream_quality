//// `hook install`, `hook remove` and `--hook-lines`, through the command
//// line, in new repositories.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{BaselineStandards, run_in_vm, run_in_vm_with}
import fixtures/git_branches.{add_worktree, run_git}
import fixtures/init_folders.{
  get_command_arguments, read_output, read_text, save_nested,
}

import fixtures/projects.{
  create_package_with, create_project_folder, save_failing_program,
  start_repository,
}
import gleam/int.{to_string}
import gleam/list.{length}
import gleam/string.{contains, split}
import simplifile.{
  append, create_directory_all, delete, is_directory, is_file, read,
  set_permissions_octal,
}

pub fn tests() -> TestSuite {
  describe("the hook command", [
    group("hook", [
      it("deletes the private build of the package", fn() {
        // Arrange
        let root =
          create_package_with("hk-room", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/dream_quality/%2F/tree/build")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("\nDeleted .git/dream_quality/%2F")
        |> or_fail_with("Expected the private build to be deleted")
      }),
      it(
        "deletes the folder of the private builds when no other package has one",
        fn() {
          // Arrange
          let root =
            create_package_with("hk-room-empty", [
              #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
              #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
            ])
          start_repository(root)
          let _ =
            run_in_vm(
              arguments: ["hook", "install"],
              standards: BaselineStandards(root:),
            )
          let assert Ok(Nil) =
            create_directory_all(root <> "/.git/dream_quality/%2F/tree/build")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["hook", "remove"],
              standards: BaselineStandards(root:),
            )

          // Assert
          let _outcome = outcome
          is_directory(root <> "/.git/dream_quality")
          |> should
          |> be_equal(Ok(False))
          |> or_fail_with("Expected no folder of private builds")
        },
      ),
      it("keeps the private build of another package", fn() {
        // Arrange
        let root =
          create_package_with("hk-room-other", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/dream_quality/%2F/tree/build")
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/dream_quality/%2Fother/tree")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        let _outcome = outcome
        is_directory(root <> "/.git/dream_quality/%2Fother/tree")
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the build of the other package to stay")
      }),
      it("deletes the private build of the package in a linked worktree", fn() {
        // Arrange
        let root =
          create_package_with("hk-room-tree", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/dream_quality/%2F/tree/build")
        add_worktree(root, folder: root <> "-linked", branch: "linked")
        let assert Ok(Nil) =
          create_directory_all(
            root
            <> "/.git/worktrees/test-cli-hk-room-tree-linked/dream_quality/%2F/tree",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "Deleted .git/worktrees/test-cli-hk-room-tree-linked/dream_quality/%2F",
        )
        |> or_fail_with(
          "Expected the build of the linked worktree to be deleted",
        )
      }),
      it("writes the four hooks and names the module", fn() {
        // Arrange
        let root =
          create_package_with("hk-install", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("hook_install"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(read_output("hook_install"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_install.txt",
        )
      }),
      it("writes the script of the pre-commit hook with the module", fn() {
        // Arrange
        let root =
          create_package_with("hk-script", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/.git/dream_quality-hooks/%2F/pre-commit")
        |> should
        |> contain_string(
          "module=our_standards
package=''
",
        )
        |> or_fail_with(
          "Expected: writes the script of the pre-commit hook with the module",
        )
      }),
      it("writes a pre-commit hook that runs its script", fn() {
        // Arrange
        let root =
          create_package_with("hk-stub", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/.git/hooks/pre-commit")
        |> should
        |> be_equal(
          "#!/bin/sh
# Made by dream_quality with \"hook install\". \"hook remove\" deletes it.
dream_quality_hook=\"$(git rev-parse --path-format=absolute --git-common-dir)/dream_quality-hooks/pre-commit\"; [ ! -x \"$dream_quality_hook\" ] || \"$dream_quality_hook\" \"$@\" || exit 1
",
        )
        |> or_fail_with(
          "Expected: writes a pre-commit hook that runs its script",
        )
      }),
      it("does not change a hook that is there already", fn() {
        // Arrange
        let root =
          create_package_with("hk-other", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        save_nested(root <> "/.git/hooks/pre-push", "#!/bin/sh\necho mine\n")

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/.git/hooks/pre-push")
        |> should
        |> be_equal(
          "#!/bin/sh
echo mine
",
        )
        |> or_fail_with(
          "Expected: does not change a hook that is there already",
        )
      }),
      it("shows the line to add to a hook that is there already", fn() {
        // Arrange
        let root =
          create_package_with("hk-other-line", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        save_nested(root <> "/.git/hooks/pre-push", "#!/bin/sh\necho mine\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("hook_install"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(read_output("hook_install_kept"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_install_kept.txt",
        )
      }),
      it("says that a hook runs the script already on a second install", fn() {
        // Arrange
        let root =
          create_package_with("hk-twice", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "hook install wrote the hooks of the module our_standards, for the package at the root of the repository.
.git/hooks/pre-commit runs the script already.
.git/hooks/post-commit runs the script already.
.git/hooks/commit-msg runs the script already.
.git/hooks/pre-push runs the script already.
The scripts are in .git/dream_quality-hooks/%2F. hook remove deletes them.",
        )
        |> or_fail_with(
          "Expected: says that a hook runs the script already on a second install",
        )
      }),
      it("writes nothing in the folder of core.hooksPath", fn() {
        // Arrange
        let root =
          create_package_with("hk-shared", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        run_git(root, ["config", "core.hooksPath", "shared"])

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("hook_install"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(read_output("hook_install_shared"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_install_shared.txt",
        )
      }),
      it("takes a module in a folder", fn() {
        // Arrange
        let root =
          create_package_with("hk-folder", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/dev/tools/standards.gleam",
          "pub fn main() -> Nil {\n  Nil\n}\n",
        )

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=tools/standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/.git/dream_quality-hooks/%2F/pre-commit")
        |> should
        |> contain_string(
          "module=tools/standards
",
        )
        |> or_fail_with("Expected: takes a module in a folder")
      }),
      it("refuses a module name with a space", fn() {
        // Arrange
        let root =
          create_package_with("hk-space", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=our standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=our standards is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses a module name with a space")
      }),
      it("refuses a module name with a quote", fn() {
        // Arrange
        let root =
          create_package_with("hk-quote", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=our'standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=our'standards is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses a module name with a quote")
      }),
      it("refuses a module name with a semicolon", fn() {
        // Arrange
        let root =
          create_package_with("hk-semicolon", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=our_standards;ls"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=our_standards;ls is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses a module name with a semicolon")
      }),
      it("refuses a module name with a command in it", fn() {
        // Arrange
        let root =
          create_package_with("hk-command", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=$(ls)"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=$(ls) is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses a module name with a command in it")
      }),
      it("refuses a module name with a capital letter", fn() {
        // Arrange
        let root =
          create_package_with("hk-capital", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=Our_standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=Our_standards is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses a module name with a capital letter")
      }),
      it("refuses an empty part of a module name", fn() {
        // Arrange
        let root =
          create_package_with("hk-empty-part", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=tools//standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--module=tools//standards is not the name of a Gleam module, such as our_standards or tools/standards",
        )
        |> or_fail_with("Expected: refuses an empty part of a module name")
      }),
      it("writes nothing for a refused module name", fn() {
        // Arrange
        let root =
          create_package_with("hk-refused-nothing", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=$(ls)"],
            standards: BaselineStandards(root:),
          )

        // Assert
        is_directory(root <> "/.git/dream_quality-hooks")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected: writes nothing for a refused module name")
      }),
      it("stops when the module has no file", fn() {
        // Arrange
        let root =
          create_package_with("hk-no-file", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install", "--module=tools/standards"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "hook install found no dev/tools/standards.gleam and no src/tools/standards.gleam, so it wrote nothing. For a module with another name, run: gleam run -m <module> -- hook install --module=<module>",
        )
        |> or_fail_with("Expected: stops when the module has no file")
      }),
      it("stops outside a Git repository", fn() {
        // Arrange
        let root =
          create_package_with("hk-no-git", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected: stops outside a Git repository")
      }),
      it("names the words that hook takes", fn() {
        // Arrange
        let root =
          create_package_with("hk-words", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "add"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "hook takes install or remove. install takes --module=<name> when the module of the standards is not our_standards, such as --module=tools/standards",
        )
        |> or_fail_with("Expected: names the words that hook takes")
      }),
      it("writes the folder of the package into the script", fn() {
        // Arrange
        let repository = "build/test-cli-hk-package"
        create_project_folder(repository)
        let root =
          create_package_with("hk-package/pkg it's ü", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(repository)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(
          repository
          <> "/.git/dream_quality-hooks/%2Fpkg%20it%27s%20%C3%BC/pre-commit",
        )
        |> should
        |> contain_string(
          "package='pkg it'\\''s ü/'
",
        )
        |> or_fail_with(
          "Expected: writes the folder of the package into the script",
        )
      }),
      it("deletes each script of a package in a folder", fn() {
        // Arrange
        let repository = "build/test-cli-hk-remove-sub"
        create_project_folder(repository)
        let root =
          create_package_with("hk-remove-sub/one", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(repository)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Deleted .git/dream_quality-hooks/%2Fone/pre-commit\nDeleted .git/dream_quality-hooks/%2Fone/post-commit\nDeleted .git/dream_quality-hooks/%2Fone/commit-msg\nDeleted .git/dream_quality-hooks/%2Fone/pre-push\nDeleted .git/hooks/pre-commit\nDeleted .git/hooks/post-commit\nDeleted .git/hooks/commit-msg\nDeleted .git/hooks/pre-push\nDeleted .git/dream_quality-hooks/pre-commit\nDeleted .git/dream_quality-hooks/post-commit\nDeleted .git/dream_quality-hooks/commit-msg\nDeleted .git/dream_quality-hooks/pre-push",
        )
        |> or_fail_with(
          "Expected: deletes each script of a package in a folder",
        )
      }),
      it(
        "deletes each script of a package in a folder with a quote and a space",
        fn() {
          // Arrange
          let repository = "build/test-cli-hk-remove-quote"
          create_project_folder(repository)
          let root =
            create_package_with("hk-remove-quote/pkg it's ü", [
              #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
              #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
            ])
          start_repository(repository)
          let _ =
            run_in_vm(
              arguments: ["hook", "install"],
              standards: BaselineStandards(root:),
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["hook", "remove"],
              standards: BaselineStandards(root:),
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(
            "Deleted .git/dream_quality-hooks/%2Fpkg%20it%27s%20%C3%BC/pre-commit\nDeleted .git/dream_quality-hooks/%2Fpkg%20it%27s%20%C3%BC/post-commit\nDeleted .git/dream_quality-hooks/%2Fpkg%20it%27s%20%C3%BC/commit-msg\nDeleted .git/dream_quality-hooks/%2Fpkg%20it%27s%20%C3%BC/pre-push\nDeleted .git/hooks/pre-commit\nDeleted .git/hooks/post-commit\nDeleted .git/hooks/commit-msg\nDeleted .git/hooks/pre-push\nDeleted .git/dream_quality-hooks/pre-commit\nDeleted .git/dream_quality-hooks/post-commit\nDeleted .git/dream_quality-hooks/commit-msg\nDeleted .git/dream_quality-hooks/pre-push",
          )
          |> or_fail_with(
            "Expected: deletes each script of a package in a folder with a quote and a space",
          )
        },
      ),
      it("deletes the hooks that hook install wrote", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: get_command_arguments("hook_remove"),
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(read_output("hook_remove"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_remove.txt",
        )
      }),
      it("deletes the folder of the scripts", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-folder", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        is_directory(root <> "/.git/dream_quality-hooks")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected: deletes the folder of the scripts")
      }),
      it("keeps a hook that somebody changed", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-changed", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(hook) = read(root <> "/.git/hooks/pre-commit")
        save_nested(root <> "/.git/hooks/pre-commit", hook <> "echo mine\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Deleted .git/dream_quality-hooks/%2F/pre-commit
Deleted .git/dream_quality-hooks/%2F/post-commit
Deleted .git/dream_quality-hooks/%2F/commit-msg
Deleted .git/dream_quality-hooks/%2F/pre-push
Kept .git/hooks/pre-commit, because it is not the file that hook install writes.
Deleted .git/hooks/post-commit
Deleted .git/hooks/commit-msg
Deleted .git/hooks/pre-push
Deleted .git/dream_quality-hooks/pre-commit
Deleted .git/dream_quality-hooks/post-commit
Deleted .git/dream_quality-hooks/commit-msg
Deleted .git/dream_quality-hooks/pre-push",
        )
        |> or_fail_with("Expected: keeps a hook that somebody changed")
      }),
      it("keeps a script that somebody changed", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-script", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(script) =
          read(root <> "/.git/dream_quality-hooks/%2F/pre-commit")
        save_nested(
          root <> "/.git/dream_quality-hooks/%2F/pre-commit",
          script <> "echo mine\n",
        )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Kept .git/dream_quality-hooks/%2F/pre-commit, because it is not the file that hook install writes.
Deleted .git/dream_quality-hooks/%2F/post-commit
Deleted .git/dream_quality-hooks/%2F/commit-msg
Deleted .git/dream_quality-hooks/%2F/pre-push",
        )
        |> or_fail_with("Expected: keeps a script that somebody changed")
      }),
      it("deletes the scripts of another module", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-module", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        save_nested(
          root <> "/dev/tools/standards.gleam",
          "pub fn main() -> Nil {\n  Nil\n}\n",
        )
        let _ =
          run_in_vm(
            arguments: ["hook", "install", "--module=tools/standards"],
            standards: BaselineStandards(root:),
          )

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        is_directory(root <> "/.git/dream_quality-hooks")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected: deletes the scripts of another module")
      }),
      it("says when there is nothing to remove", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-none", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal("hook remove found no file of hook install.")
        |> or_fail_with("Expected: says when there is nothing to remove")
      }),
      it("shows the full path of scripts outside the linked worktree", fn() {
        // Arrange
        let root =
          create_package_with("hk-linked", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ = delete(root <> "-tree")
        run_git(root, [
          "worktree",
          "add",
          "--quiet",
          "../test-cli-hk-linked-tree",
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root: root <> "-tree"),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "/test-cli-hk-linked/.git/dream_quality-hooks/%2F. hook remove deletes them.",
        )
        |> or_fail_with("Expected the full path of the scripts")
      }),
      it("stops when it cannot write the scripts", fn() {
        // Arrange
        let root =
          create_package_with("hk-no-scripts", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        save_nested(root <> "/.git/dream_quality-hooks", "a file\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("tells a hook that it cannot read", fn() {
        // Arrange
        let root =
          create_package_with("hk-unreadable", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let assert Ok(Nil) =
          create_directory_all(root <> "/.git/hooks/pre-commit")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("hook install cannot write .git/hooks/pre-commit: ")
        |> or_fail_with("Expected the hook that it cannot read")
      }),
      it("tells a hook that it cannot write", fn() {
        // Arrange
        let root =
          create_package_with("hk-no-hooks", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let assert Ok(Nil) = set_permissions_octal(root <> "/.git/hooks", 0o555)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(root <> "/.git/hooks", 0o755)

        // Assert
        outcome.output
        |> should
        |> contain_string("/test-cli-hk-no-hooks/.git/hooks/pre-commit: ")
        |> or_fail_with("Expected the folder that it cannot write")
      }),
      it("stops hook remove outside a Git repository", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-no-git", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("tells a hook that it cannot delete", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-locked", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(root <> "/.git/hooks", 0o555)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(root <> "/.git/hooks", 0o755)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "hook remove cannot delete .git/hooks/pre-commit: ",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected the hook that it cannot delete, and the exit code 2",
        )
      }),
      it("names the cause when it cannot read a hook", fn() {
        // Arrange
        let root =
          create_package_with("hk-remove-unreadable", [
            #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)
        let _ =
          run_in_vm(
            arguments: ["hook", "install"],
            standards: BaselineStandards(root:),
          )
        let hook = root <> "/.git/hooks/pre-commit"
        let assert Ok(Nil) = set_permissions_octal(hook, 0o000)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(hook, 0o755)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "hook remove cannot read .git/hooks/pre-commit: Permission denied",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with(
          "Expected the hook that it cannot read, not a hook that is not there",
        )
      }),
      it("names the cause when it cannot read the folder of the scripts", fn() {
        // Arrange
        let root = install_hooks("hk-remove-scripts")
        let locked = root <> "/.git/dream_quality-hooks"
        let assert Ok(Nil) = set_permissions_octal(locked, 0o000)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(locked, 0o755)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "hook remove cannot delete %2F: Permission denied\nhook remove cannot read .git/dream_quality-hooks: Permission denied",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the folder that it cannot read")
      }),
      it(
        "names the cause when it cannot read the folder of the worktrees",
        fn() {
          // Arrange
          let root = install_hooks("hk-remove-worktrees")
          let locked = root <> "/.git/worktrees"
          let assert Ok(Nil) = create_directory_all(locked)
          let assert Ok(Nil) = set_permissions_octal(locked, 0o000)

          // Act
          let outcome =
            run_in_vm(
              arguments: ["hook", "remove"],
              standards: BaselineStandards(root:),
            )
          let assert Ok(Nil) = set_permissions_octal(locked, 0o755)

          // Assert
          #(
            outcome.exit_code,
            contains(
              outcome.output,
              "hook remove cannot read .git/worktrees: Permission denied",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected the folder that it cannot read")
        },
      ),
      it("names the cause when it cannot read the folder of the rooms", fn() {
        // Arrange
        let root = install_hooks("hk-remove-rooms")
        let locked = root <> "/.git/dream_quality"
        let assert Ok(Nil) = create_directory_all(locked <> "/%2F")
        let assert Ok(Nil) = set_permissions_octal(locked, 0o000)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )
        let assert Ok(Nil) = set_permissions_octal(locked, 0o755)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "hook remove cannot read .git/dream_quality/%2F: Permission denied",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the folder that it cannot read")
      }),
      it("shows the words of Git when config ends with an unknown code", fn() {
        // Arrange
        let root = install_hooks("hk-remove-config-code")
        let environment =
          save_failing_program(
            "build/test-cli-hk-remove-config-code-bin",
            program: "git",
            failing: "config --get core.hooksPath",
            exit_code: 3,
            output: "the settings are busy",
          )

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
            environment:,
          )

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "hook remove works in a Git repository. Git says: the settings are busy",
        ))
        |> or_fail_with(
          "Expected the words of Git, not a setting that is unset",
        )
      }),
      it("shows the words of Git when it cannot read core.hooksPath", fn() {
        // Arrange
        let root = install_hooks("hk-remove-config")
        let assert Ok(config) = read(root <> "/.git/config")
        let broken_line = length(split(config, "\n"))
        let assert Ok(Nil) = append(root <> "/.git/config", "[broken\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["hook", "remove"],
            standards: BaselineStandards(root:),
          )

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "hook remove works in a Git repository. Git says: fatal: bad config line "
            <> to_string(broken_line)
            <> " in file .git/config\n",
        ))
        |> or_fail_with("Expected the words of Git")
      }),
    ]),
    group("--hook-lines", [
      it("saves the files of the standards for a hook", fn() {
        // Arrange
        let root =
          create_package_with("sr-files", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: ["--hook-lines=" <> root <> "/result.txt"],
            standards: BaselineStandards(root:),
          )

        // Assert
        read_text(root <> "/result.txt")
        |> should
        |> be_equal(
          "dream_quality result
file build/test-cli-sr-files/standards_baseline
",
        )
        |> or_fail_with("Expected: saves the files of the standards for a hook")
      }),
      it("saves no result for a run that stopped", fn() {
        // Arrange
        let root =
          create_package_with("sr-stopped", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let _outcome =
          run_in_vm(
            arguments: [
              "--reporter=nope",
              "--hook-lines=" <> root <> "/result.txt",
            ],
            standards: BaselineStandards(root:),
          )

        // Assert
        is_file(root <> "/result.txt")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected: saves no result for a run that stopped")
      }),
      it("stops when the result cannot be written", fn() {
        // Arrange
        let root =
          create_package_with("sr-unwritable", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--hook-lines=" <> root <> "/no/folder/result.txt"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Off: Lint.NoPanic
No problems. standards_baseline was written.
--hook-lines cannot write build/test-cli-sr-unwritable/no/folder/result.txt: No such file or directory",
        )
        |> or_fail_with("Expected: stops when the result cannot be written")
      }),
      it("refuses --hook-lines with fix", fn() {
        // Arrange
        let root =
          create_package_with("sr-fix", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--hook-lines=result.txt"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--hook-lines goes only with a full run, check or message of the whole package, with no word such as fix, explain or baseline, no path and no --only. Add --help to see the options",
        )
        |> or_fail_with("Expected: refuses --hook-lines with fix")
      }),
      it("refuses an empty --hook-lines", fn() {
        // Arrange
        let root =
          create_package_with("sr-empty", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--hook-lines="],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--hook-lines needs a file after =, such as --hook-lines=build/lines.txt. Add --help to see the options",
        )
        |> or_fail_with("Expected: refuses an empty --hook-lines")
      }),
      it("refuses --hook-lines twice", fn() {
        // Arrange
        let root =
          create_package_with("sr-twice", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--hook-lines=a.txt", "--hook-lines=b.txt"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--hook-lines can name one file, and it is given 2 times. Add --help to see the options",
        )
        |> or_fail_with("Expected: refuses --hook-lines twice")
      }),
      it("refuses --hook-lines with no file", fn() {
        // Arrange
        let root =
          create_package_with("sr-none", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn price() -> Int {\n  1\n}\n",
            ),
            #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        start_repository(root)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--hook-lines"],
            standards: BaselineStandards(root:),
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "--hook-lines needs a file after =, such as --hook-lines=build/lines.txt. Add --help to see the options",
        )
        |> or_fail_with("Expected: refuses --hook-lines with no file")
      }),
    ]),
  ])
}

/// A package with scripts and a repository where `hook install` ran.
fn install_hooks(name: String) -> String {
  let root =
    create_package_with(name, [
      #("src/shop.gleam", "pub fn price() -> Int {\n  1\n}\n"),
      #("dev/our_standards.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
    ])
  start_repository(root)
  let _installed =
    run_in_vm(
      arguments: ["hook", "install"],
      standards: BaselineStandards(root:),
    )
  root
}
