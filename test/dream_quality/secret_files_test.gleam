//// The rules of secret files, `Git.ForbiddenFiles` and
//// `Git.ForbiddenFilesIgnored`, in real repositories: each test runs the
//// real command on a package in Git.

import dream_quality.{
  type Problem, create_texts_setting, get_ignore_paths, is_repository_check,
  run_rules_on_repository, set_severity, set_texts,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/rules/git.{
  type ForbiddenPaths, ExactCase, create_forbidden_paths,
  forbidden_files_ignored, get_allowed_patterns, get_path_case, get_patterns,
  set_allowed_paths, set_path_case,
}
import dream_quality/severity.{Off, Warn}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  Printed, SecretDocStandards, SecretStandards, run_in_vm, run_in_vm_with,
}
import fixtures/git_branches.{read_commit, run_git}
import fixtures/projects.{
  create_package_toml, create_package_with, save_failing_program,
  start_repository,
}
import fixtures/valid_rules.{create_valid_rules}
import gleam/int.{to_string}
import gleam/list.{drop, filter, map, reverse}
import gleam/string.{contains, join, replace, slice, split}
import simplifile.{create_directory_all, read, write}
import snippets/doc/repository_files.{get_shop_files, no_logs}
import snippets/rules/secret_files.{get_secret_paths}

pub fn tests() {
  describe("the secret files in Git", [
    group("the files that Git tracks", [
      it("reports a tracked .env at the root of the package", fn() {
        // Arrange
        let root = start_secret_package("root-env", [#(".env", "KEY=1\n")])
        // Act
        let #(code, output) = check(root, get_secret_paths())
        // Assert
        #(code, get_tracked_lines(output))
        |> should
        |> be_equal(#(1, [tracked_line(".env", "**/.env")]))
        |> or_fail_with("Expected exit code 1 and the problem of .env")
      }),
      it("reports a key in a folder deep in the package", fn() {
        // Arrange
        let root =
          start_secret_package("deep-key", [
            #("priv/deploy/keys/server.key", "key\n"),
          ])
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_tracked_lines(output)
        |> should
        |> be_equal([tracked_line("priv/deploy/keys/server.key", "**/*.key")])
        |> or_fail_with("Expected the problem of the deep key")
      }),
      it(
        "reports a file whose name is in capitals, in any case by default",
        fn() {
          // Arrange
          let root = start_secret_package("capitals", [#("CERT.PEM", "pem\n")])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([tracked_line("CERT.PEM", "**/*.pem")])
          |> or_fail_with("Expected the problem of CERT.PEM")
        },
      ),
      it("passes a file in capitals when the case of a path matters", fn() {
        // Arrange
        let root = start_secret_package("exact-case", [#("CERT.PEM", "pem\n")])
        // Act
        let #(_code, output) =
          check(root, get_secret_paths() |> set_path_case(ExactCase))
        // Assert
        get_tracked_lines(output)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem of CERT.PEM")
      }),
      it(
        "passes the allowed files and reports a key that is allowed only in the tests",
        fn() {
          // Arrange
          let root =
            start_secret_package("allowed", [
              #(".env.example", "KEY=\n"),
              #("config/.env.example", "KEY=\n"),
              #("test/fixtures/server.pem", "pem\n"),
              #("src/server.pem", "pem\n"),
            ])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([tracked_line("src/server.pem", "**/*.pem")])
          |> or_fail_with("Expected only the problem of src/server.pem")
        },
      ),
      it(
        "reports .env.local, which the pattern of .env files names, and not a file that only starts like it",
        fn() {
          // Arrange
          let root =
            start_secret_package("env-names", [
              #(".env.local", "KEY=1\n"),
              #(".envrc", "use flake\n"),
              #("env", "KEY=1\n"),
              #("my.env", "KEY=1\n"),
            ])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([tracked_line(".env.local", "**/.env.*")])
          |> or_fail_with("Expected only the problem of .env.local")
        },
      ),
      it("reports a staged file that no commit holds yet", fn() {
        // Arrange
        let root = start_secret_package("staged", [])
        save(root, path: "id.p12", text: "p12\n")
        run_git(root, ["add", "id.p12"])
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_tracked_lines(output)
        |> should
        |> be_equal([tracked_line("id.p12", "**/*.p12")])
        |> or_fail_with("Expected the problem of the staged file")
      }),
      it(
        "passes a file that is staged for removal from Git and stays on the disk",
        fn() {
          // Arrange
          let root = start_secret_package("removed", [#(".env", "KEY=1\n")])
          run_git(root, ["rm", "--cached", "--quiet", ".env"])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no problem: Git no longer tracks .env")
        },
      ),
      it("reports a tracked file that the .gitignore also ignores", fn() {
        // Arrange
        let root = start_secret_package("ignored-tracked", [])
        save(root, path: ".gitignore", text: "*.key\n")
        save(root, path: "server.key", text: "key\n")
        run_git(root, ["add", "--force", ".gitignore", "server.key"])
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_tracked_lines(output)
        |> should
        |> be_equal([tracked_line("server.key", "**/*.key")])
        |> or_fail_with("Expected the problem of the ignored, tracked key")
      }),
      it(
        "passes a submodule whose name a pattern names, because it is no file",
        fn() {
          // Arrange
          let root = start_secret_package("submodule", [])
          run_git(root, [
            "update-index",
            "--add",
            "--cacheinfo",
            "160000," <> read_commit(root, "HEAD") <> ",vendor.key",
          ])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no problem of the submodule")
        },
      ),
      it(
        "reports files whose names have spaces and letters of other alphabets",
        fn() {
          // Arrange
          let root =
            start_secret_package("odd-names", [
              #("my keys/the server.key", "key\n"),
              #("ключ.pem", "pem\n"),
            ])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([
            tracked_line("my keys/the server.key", "**/*.key"),
            tracked_line("ключ.pem", "**/*.pem"),
          ])
          |> or_fail_with("Expected both odd names, as Git has them")
        },
      ),
      it(
        "reports only the files of the package that it checks, when two packages share a repository",
        fn() {
          // Arrange
          let root = start_secret_package("two-packages", [])
          create_package_toml(root <> "/one", name: "one")
          save(
            root,
            path: "one/src/one.gleam",
            text: "pub fn one() -> Int {\n  1\n}\n",
          )
          save(root, path: "one/.env", text: "KEY=1\n")
          create_package_toml(root <> "/two", name: "two")
          save(
            root,
            path: "two/src/two.gleam",
            text: "pub fn two() -> Int {\n  2\n}\n",
          )
          save(root, path: "two/server.key", text: "key\n")
          commit_all(root, "fix: two packages")
          // Act
          let #(_code, one) = check(root <> "/one", get_secret_paths())
          let #(_code, two) = check(root <> "/two", get_secret_paths())
          // Assert
          #(get_tracked_lines(one), get_tracked_lines(two))
          |> should
          |> be_equal(
            #([tracked_line(".env", "**/.env")], [
              tracked_line("server.key", "**/*.key"),
            ]),
          )
          |> or_fail_with("Expected each package to report only its own file")
        },
      ),
      it("counts the files that Git tracks in the package", fn() {
        // Arrange
        let root =
          start_secret_package("numbers", [#(".env.example", "KEY=\n")])
        // Act
        let outcome =
          run_in_vm(
            arguments: ["--numbers"],
            standards: SecretStandards(root:, paths: get_secret_paths()),
          )
        // Assert
        outcome.output
        |> split("\n")
        |> filter(contains(_, "Git.ForbiddenFiles "))
        |> should
        |> be_equal([
          "  Git.ForbiddenFiles          0 problems   4 of 4 files have none   100%",
        ])
        |> or_fail_with(
          "Expected 4 files: gleam.toml, README.md, the module and the example",
        )
      }),
      it("runs no rule of secret files and says why, outside Git", fn() {
        // Arrange
        let root =
          create_package_with("secret-no-git", [
            #("README.md", "# Shop\n"),
            #(
              "src/shop.gleam",
              "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
            ),
            #(".env", "KEY=1\n"),
          ])
        // Act
        let #(code, output) = check(root, get_secret_paths())
        // Assert
        #(
          code,
          get_tracked_lines(output),
          contains(output, "The rules of the repository did not read Git: "),
        )
        |> should
        |> be_equal(#(0, [], True))
        |> or_fail_with("Expected exit code 0, no problem and the note")
      }),
    ]),
    group("the ways that the run reads Git", [
      it("reads the commit of --head, not the staged files", fn() {
        // Arrange
        let root = start_secret_package("head", [#(".env", "KEY=1\n")])
        let head = read_commit(root, "HEAD")
        run_git(root, ["rm", "--cached", "--quiet", ".env"])
        // Act
        let #(code, output) =
          check_with(root, get_secret_paths(), arguments: ["--head=" <> head])
        // Assert
        #(code, get_tracked_lines(output))
        |> should
        |> be_equal(#(1, [tracked_line(".env", "**/.env")]))
        |> or_fail_with("Expected the .env of the commit of --head")
      }),
      it(
        "reads a package in a folder of the repository through --git-dir, as a hook does",
        fn() {
          // Arrange
          let repository =
            create_package_with("secret-nested", [
              #(".env", "ROOT=1\n"),
              #(".gitignore", "*.key\n"),
              #("packages/shop/gleam.toml", "name = \"shop\"\n"),
              #("packages/shop/README.md", "# Shop\n"),
              #(
                "packages/shop/src/shop.gleam",
                "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
              ),
              #("packages/shop/.env", "KEY=1\n"),
            ])
          start_repository(repository)
          let root = repository <> "/packages/shop"
          let paths = create_forbidden_paths(patterns: ["**/.env", "*.key"])
          // Act
          let #(_code, output) =
            check_with(root, paths, arguments: [
              "--git-dir=" <> repository <> "/.git",
              "--package-path=packages/shop",
            ])
          // Assert
          #(get_tracked_lines(output), get_ignored_lines(output))
          |> should
          |> be_equal(
            #([tracked_line(".env", "**/.env")], [
              unignored_line(".env", "**/.env"),
            ]),
          )
          |> or_fail_with(
            "Expected the .env of the package only, and *.key ignored by the .gitignore of the repository",
          )
        },
      ),
      it(
        "reads a package at the root of the repository through --git-dir",
        fn() {
          // Arrange
          let root =
            start_secret_package("git-dir-root", [#(".env", "KEY=1\n")])
          // Act
          let #(code, output) =
            check_with(root, get_secret_paths(), arguments: [
              "--git-dir=" <> root <> "/.git",
              "--package-path=",
            ])
          // Assert
          #(code, get_tracked_lines(output))
          |> should
          |> be_equal(#(1, [tracked_line(".env", "**/.env")]))
          |> or_fail_with("Expected the .env at the root of the package")
        },
      ),
      it("reports each pattern when the package has no .gitignore", fn() {
        // Arrange
        let root = start_secret_package("no-gitignore", [])
        let paths = create_forbidden_paths(patterns: ["**/.env", "secrets/**"])
        // Act
        let #(_code, output) = check(root, paths)
        // Assert
        get_ignored_lines(output)
        |> should
        |> be_equal([
          unignored_line(".env", "**/.env"),
          unignored_line("secrets/x", "secrets/**"),
        ])
        |> or_fail_with("Expected a problem for each sample path")
      }),
      it(
        "reports the branch failure when Git cannot list the files to check",
        fn() {
          // Arrange
          let root = start_secret_package("missing-branch", [])
          let environment =
            save_failing_program(
              "build/test-cli-secret-missing-branch-bin",
              program: "git",
              failing: "rev-parse --abbrev-ref HEAD",
              exit_code: 128,
              output: "branch unavailable",
            )
          let expected =
            Printed(
              exit_code: 2,
              output: "The rules of the repository could not read Git: the rules of the repository cannot read the branch from Git: branch unavailable\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
              errors: "",
            )

          // Act
          let outcome =
            run_in_vm_with(
              arguments: [],
              standards: SecretStandards(root:, paths: get_secret_paths()),
              environment:,
            )

          // Assert
          outcome
          |> should
          |> be_equal(expected)
          |> or_fail_with(
            "Expected the repository check to report the branch and cause",
          )
        },
      ),
      it(
        "stops the rules of the repository when Git cannot read its index",
        fn() {
          // Arrange
          let root =
            start_secret_package("broken-index", [#(".env", "KEY=1\n")])
          let assert Ok(Nil) = write(root <> "/.git/index", "not an index")
          // Act
          let #(code, output) = check(root, get_secret_paths())
          // Assert
          #(
            code,
            get_tracked_lines(output),
            contains(output, "The rules of the repository could not read Git: "),
            contains(output, "index"),
          )
          |> should
          |> be_equal(#(2, [], True, True))
          |> or_fail_with("Expected exit code 2 and the words of Git")
        },
      ),
      it(
        "stops the rules of the repository when Git refuses to check a path",
        fn() {
          // Arrange
          let root = start_secret_package("outside-path", [])
          let paths = create_forbidden_paths(patterns: ["../.env"])
          // Act
          let #(code, output) = check(root, paths)
          // Assert
          #(
            code,
            contains(
              output,
              "The rules of the repository could not read Git: fatal: ../.env: '../.env' is outside repository",
            ),
          )
          |> should
          |> be_equal(#(2, True))
          |> or_fail_with("Expected exit code 2 and the words of Git")
        },
      ),
      it("gives back the paths, the allowed paths and the case", fn() {
        // Arrange
        let paths =
          create_forbidden_paths(patterns: ["**/.env"])
          |> set_allowed_paths(patterns: ["**/.env.example"])
          |> set_path_case(ExactCase)
        // Act
        let read = #(
          get_patterns(paths),
          get_allowed_patterns(paths),
          get_path_case(paths),
        )
        // Assert
        read
        |> should
        |> be_equal(#(["**/.env"], ["**/.env.example"], ExactCase))
        |> or_fail_with("Expected the values that the steps set")
      }),
    ]),
    group("the files that the branch added", [
      it(
        "reports a file that a commit of the branch added and a later one deleted, with the commit",
        fn() {
          // Arrange
          let root = start_secret_package("deleted-later", [])
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          save(root, path: ".env.production", text: "KEY=1\n")
          commit_all(root, "fix: the settings")
          let added = read_short_commit(root, "HEAD")
          run_git(root, ["rm", "--quiet", ".env.production"])
          commit_all(root, "fix: no settings")
          // Act
          let #(code, output) = check(root, get_secret_paths())
          // Assert
          #(code, get_tracked_lines(output))
          |> should
          |> be_equal(
            #(1, [
              deleted_line(
                ".env.production",
                pattern: "**/.env.*",
                commit: added,
              ),
            ]),
          )
          |> or_fail_with("Expected the file that stays in the history")
        },
      ),
      it(
        "passes a file that the base branch added and deleted before the branch began",
        fn() {
          // Arrange
          let root = start_secret_package("base-history", [])
          save(root, path: ".env", text: "KEY=1\n")
          commit_all(root, "fix: the settings")
          run_git(root, ["rm", "--quiet", ".env"])
          commit_all(root, "fix: no settings")
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          save(root, path: "NOTES.md", text: "notes\n")
          commit_all(root, "docs: notes")
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no problem: the branch did not add it")
        },
      ),
      it(
        "names the merge as the commit that added a file that a merge brought in",
        fn() {
          // Arrange
          let root = start_secret_package("merged", [])
          run_git(root, ["checkout", "--quiet", "-b", "side"])
          save(root, path: "side.key", text: "key\n")
          commit_all(root, "fix: the key")
          run_git(root, ["checkout", "--quiet", "main"])
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          save(root, path: "NOTES.md", text: "notes\n")
          commit_all(root, "docs: notes")
          run_git(root, ["merge", "--quiet", "--no-edit", "side"])
          let merge = read_short_commit(root, "HEAD")
          run_git(root, ["rm", "--quiet", "side.key"])
          commit_all(root, "fix: no key")
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([
            deleted_line("side.key", pattern: "**/*.key", commit: merge),
          ])
          |> or_fail_with("Expected the merge to be the commit that added it")
        },
      ),
      it(
        "reports a file that a move gave a secret name and a later commit deleted",
        fn() {
          // Arrange
          let root =
            start_secret_package("moved", [#("settings.txt", "KEY=1\n")])
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          run_git(root, ["mv", "settings.txt", ".env"])
          commit_all(root, "fix: the settings")
          let moved = read_short_commit(root, "HEAD")
          run_git(root, ["rm", "--quiet", ".env"])
          commit_all(root, "fix: no settings")
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([deleted_line(".env", pattern: "**/.env", commit: moved)])
          |> or_fail_with("Expected the move to count as an add")
        },
      ),
      it(
        "reports a file added, deleted and added again only as a tracked file",
        fn() {
          // Arrange
          let root = start_secret_package("added-again", [])
          run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
          save(root, path: ".env", text: "KEY=1\n")
          commit_all(root, "fix: the settings")
          run_git(root, ["rm", "--quiet", ".env"])
          commit_all(root, "fix: no settings")
          save(root, path: ".env", text: "KEY=2\n")
          commit_all(root, "fix: the settings again")
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_tracked_lines(output)
          |> should
          |> be_equal([tracked_line(".env", "**/.env")])
          |> or_fail_with("Expected one problem, for the tracked file")
        },
      ),
      it("passes an allowed file that the branch added and deleted", fn() {
        // Arrange
        let root = start_secret_package("allowed-deleted", [])
        run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
        save(root, path: "test/keys/client.key", text: "key\n")
        commit_all(root, "test: the key")
        run_git(root, ["rm", "--quiet", "test/keys/client.key"])
        commit_all(root, "test: no key")
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_tracked_lines(output)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem of the allowed key")
      }),
    ]),
    group("the check of the repository", [
      it("finds nothing with a rule that is off", fn() {
        // Arrange
        let rule = no_logs() |> set_severity(Off)

        // Act
        let problems =
          run_rules_on_repository(get_shop_files(), create_valid_rules([rule]))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem of a rule that is off")
      }),
      it("finds nothing with a rule that reads something else", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let read = #(
          run_rules_on_repository(get_shop_files(), create_valid_rules([rule])),
          is_repository_check(rule),
          get_ignore_paths(rule),
        )

        // Assert
        read
        |> should
        |> be_equal(#([], False, []))
        |> or_fail_with("Expected a rule of modules to read no file of Git")
      }),
      it(
        "makes each problem about a whole file, with the severity of the rule",
        fn() {
          // Arrange
          let rule = no_logs() |> set_severity(Warn)

          // Act
          let problems =
            run_rules_on_repository(
              get_shop_files(),
              create_valid_rules([rule]),
            )

          // Assert
          map(problems, describe_problem)
          |> should
          |> be_equal([
            ".gitignore 0 0 warn Git.NoLogs",
            "debug.log 0 0 warn Git.NoLogs",
          ])
          |> or_fail_with("Expected two problems about whole files")
        },
      ),
      it(
        "asks Git about the paths of the settings that the standards changed",
        fn() {
          // Arrange
          let rule =
            forbidden_files_ignored(create_forbidden_paths(patterns: ["*.key"]))
            |> set_texts(
              setting: create_texts_setting(
                name: "patterns",
                description: "",
                default: [],
              ),
              value: ["**/.env"],
            )

          // Act
          let asked = get_ignore_paths(rule)

          // Assert
          asked
          |> should
          |> be_equal([".env", "x/.env"])
          |> or_fail_with("Expected the samples of the new pattern")
        },
      ),
    ]),
    group("the report in the docs", [
      it("prints the report of the docs for a package with a .env in Git", fn() {
        // Arrange
        let root =
          start_secret_package("docs", [
            #(".env", "KEY=1\n"),
            #(".gitignore", "build\n.env.*\n*.pem\n*.key\n*.p12\n"),
          ])
        let assert Ok(expected) = read("test/snippets/output/secret_files.txt")
        // Act
        let outcome =
          run_in_vm(arguments: [], standards: SecretDocStandards(root:))
        // Assert
        #(outcome.exit_code, replace(outcome.output, root <> "/", "") <> "\n")
        |> should
        |> be_equal(#(1, expected))
        |> or_fail_with("Expected secret_files.txt with exit code 1")
      }),
    ]),
    group("the files that Git ignores", [
      it(
        "reports each pattern that Git does not ignore, with its first sample",
        fn() {
          // Arrange
          let root = start_secret_package("no-ignore", [])
          // Act
          let #(code, output) = check(root, get_secret_paths())
          // Assert
          #(code, get_ignored_lines(output))
          |> should
          |> be_equal(
            #(1, [
              unignored_line(".env", "**/.env"),
              unignored_line(".env.x", "**/.env.*"),
              unignored_line("x.key", "**/*.key"),
              unignored_line("x.p12", "**/*.p12"),
              unignored_line("x.pem", "**/*.pem"),
            ]),
          )
          |> or_fail_with("Expected one problem for each pattern")
        },
      ),
      it("passes a .gitignore that ignores each pattern", fn() {
        // Arrange
        let root =
          start_secret_package("full-ignore", [#(".gitignore", full_ignore)])
        // Act
        let #(code, output) = check(root, get_secret_paths())
        // Assert
        #(code, get_ignored_lines(output))
        |> should
        |> be_equal(#(0, []))
        |> or_fail_with("Expected no problem")
      }),
      it(
        "reports the sample in a folder when the .gitignore ignores the file only at the root",
        fn() {
          // Arrange
          let root =
            start_secret_package("root-only", [
              #(".gitignore", "/.env\n.env.*\n*.pem\n*.key\n*.p12\n"),
            ])
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_ignored_lines(output)
          |> should
          |> be_equal([unignored_line("x/.env", "**/.env")])
          |> or_fail_with("Expected the sample in a folder")
        },
      ),
      it("reports a pattern that a negation in the .gitignore takes back", fn() {
        // Arrange
        let root =
          start_secret_package("negation", [
            #(".gitignore", ".env\n.env.*\n*.pem\n*.key\n!x.key\n*.p12\n"),
          ])
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_ignored_lines(output)
        |> should
        |> be_equal([unignored_line("x.key", "**/*.key")])
        |> or_fail_with("Expected the negated sample")
      }),
      it("counts the patterns of .git/info/exclude", fn() {
        // Arrange
        let root = start_secret_package("exclude", [])
        save(root, path: ".git/info/exclude", text: full_ignore)
        // Act
        let #(_code, output) = check(root, get_secret_paths())
        // Assert
        get_ignored_lines(output)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
      it(
        "counts the .gitignore of the repository above a package in a folder",
        fn() {
          // Arrange
          let root =
            start_secret_package("parent-ignore", [#(".gitignore", full_ignore)])
          create_package_toml(root <> "/one", name: "one")
          save(
            root,
            path: "one/src/one.gleam",
            text: "pub fn one() -> Int {\n  1\n}\n",
          )
          commit_all(root, "fix: the package one")
          // Act
          let #(_code, output) = check(root <> "/one", get_secret_paths())
          // Assert
          get_ignored_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected the .gitignore above to count")
        },
      ),
      it(
        "judges the patterns and not the tracked files, so a tracked .env that the .gitignore names passes",
        fn() {
          // Arrange
          let root =
            start_secret_package("tracked-ignored", [#(".env", "KEY=1\n")])
          save(root, path: ".gitignore", text: full_ignore)
          commit_all(root, "fix: ignore the secrets")
          // Act
          let #(_code, output) = check(root, get_secret_paths())
          // Assert
          get_ignored_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no problem of the .gitignore")
        },
      ),
      it(
        "asks nothing and reports nothing when an allowed pattern names every sample",
        fn() {
          // Arrange
          let root = start_secret_package("all-allowed", [])
          let paths =
            create_forbidden_paths(patterns: ["**/*.key", "keys/*.pem"])
            |> set_allowed_paths(patterns: ["**/*.key", "keys/**"])
          // Act
          let #(code, output) = check(root, paths)
          // Assert
          #(code, get_ignored_lines(output))
          |> should
          |> be_equal(#(0, []))
          |> or_fail_with("Expected no problem")
        },
      ),
      it(
        "skips a sample that an allowed pattern names, and reports the other sample",
        fn() {
          // Arrange
          let root =
            start_secret_package("one-allowed", [#(".gitignore", "/x.key\n")])
          let paths =
            create_forbidden_paths(patterns: ["**/*.key"])
            |> set_allowed_paths(patterns: ["x/**"])
          // Act
          let #(_code, output) = check(root, paths)
          // Assert
          get_ignored_lines(output)
          |> should
          |> be_equal([])
          |> or_fail_with(
            "Expected no problem: x/x.key is allowed and x.key ignored",
          )
        },
      ),
    ]),
  ])
}

const full_ignore = ".env\n.env.*\n*.pem\n*.key\n*.p12\n!.env.example\n"

/// The lines of the problems of `Git.ForbiddenFiles`.
fn get_tracked_lines(output: String) -> List(String) {
  split(output, "\n") |> filter(contains(_, "[Git.ForbiddenFiles]"))
}

/// The lines of the problems of `Git.ForbiddenFilesIgnored`.
fn get_ignored_lines(output: String) -> List(String) {
  split(output, "\n") |> filter(contains(_, "[Git.ForbiddenFilesIgnored]"))
}

fn tracked_line(path: String, pattern: String) -> String {
  path
  <> ": [Git.ForbiddenFiles] "
  <> path
  <> " is in Git, and "
  <> pattern
  <> " names files that are never in Git: run git rm --cached "
  <> path
  <> ", which keeps the file on the disk"
}

fn deleted_line(
  path: String,
  pattern pattern: String,
  commit commit: String,
) -> String {
  path
  <> ": [Git.ForbiddenFiles] "
  <> path
  <> ", which "
  <> pattern
  <> " names, was added in "
  <> commit
  <> " and deleted in a later commit: the file stays in the history, so take it out of the commits of the branch"
}

fn unignored_line(sample: String, pattern: String) -> String {
  ".gitignore: [Git.ForbiddenFilesIgnored] Git does not ignore "
  <> sample
  <> ", a path that "
  <> pattern
  <> " names: add "
  <> pattern
  <> " to .gitignore"
}

fn save(root: String, path path: String, text text: String) -> Nil {
  let full = root <> "/" <> path
  let folder = split(full, "/") |> reverse |> drop(1) |> reverse
  let assert Ok(Nil) = create_directory_all(join(folder, "/"))
  let assert Ok(Nil) = write(full, text)
  Nil
}

fn commit_all(root: String, message: String) -> Nil {
  run_git(root, ["add", "--all"])
  run_git(root, ["commit", "--quiet", "--message", message])
}

/// The short id of a commit, as `git log --format=%h` gives it in a small
/// repository.
fn read_short_commit(root: String, reference: String) -> String {
  slice(read_commit(root, reference), 0, 7)
}

/// A package in a new repository on `main`, with the files committed.
fn start_secret_package(
  name: String,
  files: List(#(String, String)),
) -> String {
  let root =
    create_package_with("secret-" <> name, [
      #("README.md", "# Shop\n"),
      #(
        "src/shop.gleam",
        "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
      ),
      ..files
    ])
  start_repository(root)
  root
}

/// Runs `check` with the two rules of secret files, and gives the exit
/// code and the output, with the root taken out of the paths.
fn check(root: String, paths: ForbiddenPaths) -> #(Int, String) {
  check_with(root, paths, arguments: [])
}

/// Runs `check` with the two rules of secret files and these arguments.
fn check_with(
  root: String,
  paths: ForbiddenPaths,
  arguments arguments: List(String),
) -> #(Int, String) {
  let outcome = run_in_vm(arguments:, standards: SecretStandards(root:, paths:))
  #(outcome.exit_code, replace(outcome.output, root <> "/", ""))
}

fn describe_problem(problem: Problem) -> String {
  join(
    [
      problem.path,
      to_string(problem.line),
      to_string(problem.column),
      case problem.severity {
        Warn -> "warn"
        _ -> "other"
      },
      problem.rule,
    ],
    " ",
  )
}
